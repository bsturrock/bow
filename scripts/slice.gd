class_name Slice
extends Node3D
## The Hallowmere slice exported from the web game, rendered like it: environment, moon, merged
## meshes with BhMat materials, sprites, lamps, breathing emissives. Buildings and indoor zones lower
## (roof off, walls sliced) when they hide the hunter or he's inside, with the rooms he can't see into
## black, and trees in front of him thin out (Occlusion). Also owns the static collision (WorldGrid).

const DIR := "res://assets/slice/"
const DARK_TEXEL := 0.25
const PATH_HALF := 1.1          # half the dirt paths' width (MapBuilder._paths)

var meta: Dictionary            # the export: materials, rig, zombie, bow, globals (and its world)
var world: Dictionary           # box, colliders, occluders, roofs, trees, spawns, lights: the export's or a built map's
var built: MapBuilder           # a map built in Godot (use_map), else the exported slice
var raining := false            # dirt is mud underfoot (weather will set it; the debug panel does for now)
var map_meshes: MapMeshes
var textures: Array = []
var grid: WorldGrid
var mats := {}                 # "mat|vc|uv|recv" -> ShaderMaterial
var roofs := {}                # id -> { kind, h, rects, nodes, mats, opacity }
var occlusion: Occlusion
var occ_nodes := {}            # occluder id -> [MeshInstance3D] that slice down
var occ_cut := {}              # occluder id -> cut height last set
var occ_tops := {}             # occluder id -> highest point of its meshes
var dark_img: Image
var dark_tex: ImageTexture
var to_cam := IsoCamera.view_dir()
var anim_mats: Array = []      # [ShaderMaterial, kind]
var lake: LakeGlow              # the light from under the lake (null: no lake)
var moon: DirectionalLight3D
var env: Environment
var lamps: Array = []            # [OmniLight3D, its own energy, its area]: lanterns, fires, room lights (Daylight turns them)
var hidden := {}                # building key -> true: it isn't drawn at all, nor its lamps (`show_area`)
var _area_nodes := {}
var area_dim := {}               # area -> x its lamps' energy (the Undercroft's torches, out while the lift's switching)
var t := 0.0


## Play on a map built in Godot (MapBuilder) instead of the exported slice. Call before adding.
func use_map(b: MapBuilder) -> void:
	built = b


func _ready() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "meta.json"))
	for url in meta.textures:
		var raw := Marshalls.base64_to_raw(String(url).split(",")[1])
		var img := Image.new()
		img.load_png_from_buffer(raw)
		img.generate_mipmaps()
		textures.append(ImageTexture.create_from_image(img))
	world = built.world() if built else meta
	grid = WorldGrid.new(world.colliders)
	var b: Dictionary = world.box
	grid.bounds = Rect2(b.x0, b.z0, float(b.x1) - float(b.x0), float(b.z1) - float(b.z0))
	_build_environment()
	if built:
		_build_map()
	else:
		_build_meshes()
	_build_occlusion()
	if not built:
		_build_sprites()
	_build_lights()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("bh_dark_box", Vector4.ZERO)


static func lin(hex: String) -> Vector3:
	var c := Color.html(hex).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


func _build_environment() -> void:
	var g: Dictionary = meta.globals
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.html(g.background)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	RenderingServer.global_shader_parameter_set("bh_fog_color", lin(g.fog.color))
	RenderingServer.global_shader_parameter_set("bh_fog_density", float(g.fog.density))
	RenderingServer.global_shader_parameter_set("bh_hemi_sky", lin(g.hemi.sky) * float(g.hemi.intensity))
	RenderingServer.global_shader_parameter_set("bh_hemi_ground", lin(g.hemi.ground) * float(g.hemi.intensity))
	RenderingServer.global_shader_parameter_set("bh_fade_mode", 0)
	moon = DirectionalLight3D.new()
	moon.light_color = Color.html(g.moon.color)
	moon.light_energy = g.moon.intensity
	moon.light_specular = 0.0
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 80.0
	moon.shadow_bias = 0.03
	moon.shadow_normal_bias = 0.6
	moon.shadow_blur = 1.0
	add_child(moon)


## occl: see BhMat.shader_for. own: a tag that keeps this material apart from its twins (each roof
## fades on its own, so roofs don't share).
func material(mi: int, vc: bool, uv: bool, recv: bool, occl := "", own := "") -> ShaderMaterial:
	var key := "%d|%s|%s|%s|%s|%s" % [mi, vc, uv, recv, occl, own]
	if not mats.has(key):
		var info: Dictionary = meta.materials[mi]
		var m := BhMat.make(info, vc, uv, recv, textures, occl)
		mats[key] = m
		if info.anim != "":
			anim_mats.append([m, info.anim])
	return mats[key]


func _roof(id: String) -> Dictionary:
	if not roofs.has(id):
		var r: Dictionary = world.roofs[id]
		roofs[id] = { "kind": r.kind, "h": float(r.get("h", 0.0)), "rects": r.rects, "nodes": [], "mats": [], "opacity": 1.0 }
	return roofs[id]


static func load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), st)
	assert(err == OK, "could not read " + path)
	return doc.generate_scene(st)


func _build_meshes() -> void:
	var root := load_glb(DIR + "slice.glb")
	add_child(root)
	var by_name := {}
	for g in meta.groups:
		by_name[g.name] = g
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var g: Dictionary = by_name.get(String(mi.name), {})
		if g.is_empty():
			push_warning("unmatched mesh " + mi.name)
			continue
		var oc: String = g.get("occ", "")
		var occl := ""
		if oc == "trees":
			occl = "tree"
		elif oc != "" and g.roof == "":
			occl = "cut"
		var m := material(int(g.mat), g.vc, g.uv, g.recv, occl, g.roof)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if occl == "cut":
			if not occ_nodes.has(oc):
				occ_nodes[oc] = []
			occ_nodes[oc].append(mi)
		if oc != "" and oc != "trees":
			var box: AABB = (mi.global_transform if mi.is_inside_tree() else Transform3D.IDENTITY) * mi.get_aabb()
			occ_tops[oc] = maxf(float(occ_tops.get(oc, 0.0)), box.end.y)
		if g.roof != "":
			var r := _roof(g.roof)
			r.nodes.append(mi)
			if not r.mats.has(m):
				r.mats.append(m)


## The greybox meshes of a built map: building pieces slice down with their occluder, roofs fade.
func _build_map() -> void:
	map_meshes = MapMeshes.build(built)
	add_child(map_meshes.root)
	occ_nodes = map_meshes.occ_nodes
	occ_tops = map_meshes.occ_tops
	for id: String in map_meshes.roof_nodes:
		var rn: Dictionary = map_meshes.roof_nodes[id]
		var r := _roof(id)
		r.nodes.append(rn.node)
		r.mats.append(rn.mat)
	if map_meshes.lake_mat:
		anim_mats.append([map_meshes.lake_mat, "lake"])
	LakeGlow.water = map_meshes.water_rects
	LakeGlow.dry = map_meshes.deck_rects      # but not the boards over it
	if map_meshes.lake_mat and map_meshes.crash != Vector3.INF:
		map_meshes.lake_mat.set_shader_parameter("glow_at", map_meshes.crash)
		map_meshes.lake_mat.set_shader_parameter("glow_r", 26.0)
		map_meshes.lake_mat.set_shader_parameter("glow_yaw", -map_meshes.crash_yaw)
	if not map_meshes.lake_rects.is_empty():
		lake = LakeGlow.new().setup(map_meshes.lake_rects, map_meshes.crash)
		add_child(lake)


func _build_occlusion() -> void:
	occlusion = Occlusion.new().setup(world.get("occluders", {}), world.get("trees", []), grid, occ_tops)
	var b: Dictionary = world.box
	var w := ceili((float(b.x1) - float(b.x0)) / DARK_TEXEL)
	var h := ceili((float(b.z1) - float(b.z0)) / DARK_TEXEL)
	dark_img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	dark_tex = ImageTexture.create_from_image(dark_img)
	RenderingServer.global_shader_parameter_set("bh_dark_map", dark_tex)
	RenderingServer.global_shader_parameter_set("bh_dark_box", Vector4(float(b.x0), float(b.z0), 1.0 / DARK_TEXEL, 1.0))


func _build_sprites() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	for s in meta.sprites:
		if float(s.opacity) <= 0.0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = BhMat.sprite(s, textures)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = maxf(s.scale[0], s.scale[1])
		mi.position = Vector3(s.pos[0], s.pos[1], s.pos[2])
		add_child(mi)


func _build_lights() -> void:
	for l in world.lights:
		var o := OmniLight3D.new()
		o.position = Vector3(l.pos[0], l.pos[1], l.pos[2])
		o.light_color = Color.html(l.color)
		o.light_energy = l.intensity
		o.light_specular = 0.0
		o.omni_range = l.distance if float(l.distance) > 0.0 else 200.0
		o.omni_attenuation = l.decay
		o.shadow_enabled = false
		add_child(o)
		lamps.append([o, float(l.intensity), String(l.get("area", ""))])


## Shows or hides a whole building built off the map: its meshes, its roof and its lamps (user, 2026-12-07: the lab
## "needs to be hidden until the door opens", and Anselm's rooms weren't to be seen from the Undercroft).
func show_area(key: String, on: bool) -> void:
	if hidden.has(key) != on:
		return
	if on:
		hidden.erase(key)
	else:
		hidden[key] = true
	if not _area_nodes.has(key):
		var ns: Array = []
		if map_meshes:
			for c: Node in map_meshes.root.get_children():
				var nm := String(c.name)
				if nm.ends_with("_" + key) and not nm.begins_with("roof_"):
					ns.append(c)
		for l: Array in lamps:
			if String(l[2]) == key:
				ns.append(l[0])
		_area_nodes[key] = ns
	for n: Node3D in _area_nodes[key]:
		n.visible = on


## Give an imported model (the hunter, an arrow) the slice's materials: surfaces named BH<n>.
func dress(model: Node) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var src: Material = mi.mesh.surface_get_material(0)
		var nm := src.resource_name if src else ""
		if not nm.begins_with("BH"):
			continue
		var idx := int(nm.substr(2))
		var vc: bool = (mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
		var info: Dictionary = meta.materials[idx]
		mi.material_override = material(idx, vc, int(info.map) >= 0, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## What the ground is made of here: flagstones inside the church/crypt zones, earth elsewhere (a built
## map: the chapel's flags, grass in the orchard and the graveyard).
## What the ground at `p` is, for footsteps and arrows (Sfx): dry_grass, lush_grass, dirt, mud, stone
## (outdoors), tile (indoor stone), wood; the old slice still says earth or stone.
func floor_surface(p: Vector3) -> String:
	if built:
		var key := built.layout.area_at(p.x, p.z)
		var a: Dictionary = built.layout.areas.get(key, {})
		if a.get("kind", "") == "building":
			var look: Dictionary = built.layout.buildings[key].get("look", {})
			return "tile" if look.get("floor_kind", "planks") == "flags" else "wood"
		for r: Array in built.carve:   # the jetty's boards
			if p.x >= float(r[0]) and p.x <= float(r[2]) and p.z >= float(r[1]) and p.z <= float(r[3]):
				return "wood"
		if key != "" and built.path_dist(p.x, p.z) < PATH_HALF:
			return "mud" if raining else "dirt"
		return String(a.get("step", "dry_grass"))
	for id in meta.roofs:
		var r: Dictionary = meta.roofs[id]
		if r.kind != "zone":
			continue
		for rc in r.rects:
			if p.x >= rc[0] and p.x < rc[1] and p.z >= rc[2] and p.z < rc[3]:
				return "stone"
	return "earth"


## The room a sound at `p` rings in (Sfx reverb): "hall" (the chapel's stone), "room" (wood floors), or ""
## outdoors.
func space_at(p: Vector3) -> String:
	if built:
		var key := built.layout.area_at(p.x, p.z)
		if built.layout.areas.get(key, {}).get("kind", "") != "building":
			return ""
		return "hall" if floor_surface(p) == "tile" else "room"
	return "hall" if floor_surface(p) == "stone" else ""


func update(dt: float, hunter_pos: Vector3) -> void:
	t += dt
	occlusion.update(dt, hunter_pos, to_cam)
	_update_roofs(dt, hunter_pos)
	for id: String in occ_nodes:
		var c := occlusion.cut_for(id)
		if c != occ_cut.get(id, -1.0):
			occ_cut[id] = c
			for n: GeometryInstance3D in occ_nodes[id]:
				n.set_instance_shader_parameter("cut_h", c)
	if occlusion.dirty:
		occlusion.paint(dark_img, Vector2(float(world.box.x0), float(world.box.z0)), DARK_TEXEL)
		dark_tex.update(dark_img)
	if lake:
		lake.update(dt)
	for a in anim_mats:
		var k := 0.0
		match a[1]:
			"lake": k = 0.45 + sin(t * 0.7) * 0.08 + (lake.level() * 0.2 if lake else 0.0)   # (the pulses carry a surge, not the whole lake)
			"ship": k = 0.6 + sin(t * 1.3) * 0.25
			"coals": k = 1.2 + sin(t * 3.1) * 0.3 + randf() * 0.2
		a[0].set_shader_parameter("emissive_intensity", k)


func _update_roofs(dt: float, hp: Vector3) -> void:
	for id in roofs:
		var r: Dictionary = roofs[id]
		var inside := occlusion.roof_off(id)
		for rc in ([] if occlusion.occ.has(id) else r.rects):
			# zones are grid cells (lower edge included, like the web's floor); building rooms are open rects
			var lo: bool = r.kind == "zone"
			if (hp.x >= rc[0] if lo else hp.x > rc[0]) and hp.x < rc[1] and (hp.z >= rc[2] if lo else hp.z > rc[2]) and hp.z < rc[3]:
				inside = true
				break
		var target := 0.0 if inside else 1.0
		if r.opacity != target:
			r.opacity += (target - r.opacity) * (1.0 - exp(-dt * 10.0))
			if absf(target - r.opacity) < 0.01:
				r.opacity = target
		for m in r.mats:
			m.set_shader_parameter("opacity", r.opacity)
		for n in r.nodes:
			n.visible = r.opacity > 0.01 and not hidden.has(id)


## Camera-dependent shader globals: which camera renders (shadow pass test), the hunter's and the
## aim point's place on screen (for the optional cut-out), fog offset for an orthographic camera,
## and the moon's shadow box following the view.
func set_view_globals(cam: Camera3D, focus: Vector3, aim: Vector3, center: Vector3) -> void:
	var h := get_viewport().get_visible_rect().size.y
	var inv := cam.global_transform.affine_inverse()
	to_cam = cam.global_basis.z.normalized()
	RenderingServer.global_shader_parameter_set("bh_hunter", Vector4(focus.x, focus.z, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set("bh_cam_pos", cam.global_position)
	RenderingServer.global_shader_parameter_set("bh_player_screen", cam.unproject_position(focus))
	RenderingServer.global_shader_parameter_set("bh_player_depth", -(inv * focus).z)
	RenderingServer.global_shader_parameter_set("bh_fade_radius", h * 0.24)
	RenderingServer.global_shader_parameter_set("bh_aim_screen", cam.unproject_position(aim))
	RenderingServer.global_shader_parameter_set("bh_aim_depth", -(inv * aim).z)
	RenderingServer.global_shader_parameter_set("bh_aim_radius", h * 0.15)
	var fog_offset := 0.0
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		fog_offset = (cam.global_position - center).length() - Vector3(0, 27, 18).length()
	RenderingServer.global_shader_parameter_set("bh_fog_offset", fog_offset)
	moon.global_transform = Transform3D(Basis.IDENTITY, center + Vector3(-18, 42, 14)).looking_at(center, Vector3.UP)
