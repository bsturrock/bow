extends Node3D
## Look test: Hallowmere village-to-church slice, exported from the web game, rendered to match it.
## WASD move (screen-relative), Shift sprint, C toggles today's camera / isometric, wheel zooms iso.
## `godot --path . -- --shots <dir>` saves the six comparison views (both cameras) and quits.

const SLICE := "res://assets/slice/"
const VIEWS := {
	"square": Vector2(4, 18), "oak": Vector2(10, 15), "door": Vector2(-15, -38),
	"nave": Vector2(4, -37), "graveyard": Vector2(24, -24), "shore": Vector2(-17, -42),
}
const ISO_YAW := deg_to_rad(45.0)
const ISO_PITCH := deg_to_rad(30.0)
const ISO_DIST := 60.0

var meta: Dictionary
var textures: Array = []
var mats := {}                 # "mat|vc|uv|recv" -> ShaderMaterial
var roofs := {}                # id -> { kind, h, rects, nodes, mats, opacity, cut_mats }
var anim_mats: Array = []      # [ShaderMaterial, kind]
var colliders: Array = []
var hunter: Hunter
var cam: Camera3D
var moon: DirectionalLight3D
var cam_target := Vector3.ZERO
var cam_offset := Vector3(0, 27, 18)
var look_y := 0.6
var iso := false
var iso_size := 18.6
var fade_mode := 0             # 0 off (default), 1 clean circle, 2 web dither
const FADE_NAMES := ["NO CUT-OUT", "CLEAN CUT-OUT", "DITHER CUT-OUT (WEB)"]
var t := 0.0
var hud: Label


func _ready() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string(SLICE + "meta.json"))
	for url in meta.textures:
		var raw := Marshalls.base64_to_raw(String(url).split(",")[1])
		var img := Image.new()
		img.load_png_from_buffer(raw)
		img.generate_mipmaps()
		textures.append(ImageTexture.create_from_image(img))
	_build_environment()
	_build_slice()
	_build_sprites()
	_build_lights()
	for c in meta.colliders:
		colliders.append(c)
	_build_hunter()
	cam = Camera3D.new()
	cam.fov = meta.globals.camera.fov
	cam.near = meta.globals.camera.near
	cam.far = meta.globals.camera.far
	add_child(cam)
	cam.make_current()
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 0.8))
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0:
		hud.visible = false
		_shots(args[i + 1] if i + 1 < args.size() else "res://compare/godot")
	else:
		_place(VIEWS.square)


# ------------------------------------------------------------------ build
func _lin(hex: String) -> Vector3:
	var c := Color.html(hex).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


func _build_environment() -> void:
	var g: Dictionary = meta.globals
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.html(g.background)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	RenderingServer.global_shader_parameter_set("bh_fog_color", _lin(g.fog.color))
	RenderingServer.global_shader_parameter_set("bh_fog_density", float(g.fog.density))
	RenderingServer.global_shader_parameter_set("bh_hemi_sky", _lin(g.hemi.sky) * float(g.hemi.intensity))
	RenderingServer.global_shader_parameter_set("bh_hemi_ground", _lin(g.hemi.ground) * float(g.hemi.intensity))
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


func _material(mi: int, vc: bool, uv: bool, recv: bool) -> ShaderMaterial:
	var key := "%d|%s|%s|%s" % [mi, vc, uv, recv]
	if not mats.has(key):
		var info: Dictionary = meta.materials[mi]
		var m := BhMat.make(info, vc, uv, recv, textures)
		mats[key] = m
		if info.anim != "":
			anim_mats.append([m, info.anim, float(info.emissiveIntensity)])
		if info.cut != "":
			_roof(info.cut).cut_mats.append(m)
	return mats[key]


func _roof(id: String) -> Dictionary:
	if not roofs.has(id):
		var r: Dictionary = meta.roofs[id]
		roofs[id] = { "kind": r.kind, "h": float(r.get("h", 0.0)), "rects": r.rects, "nodes": [], "mats": [], "opacity": 1.0, "cut_mats": [] }
	return roofs[id]


func _load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), st)
	assert(err == OK, "could not read " + path)
	return doc.generate_scene(st)


func _build_slice() -> void:
	var root := _load_glb(SLICE + "slice.glb")
	add_child(root)
	var by_name := {}
	for g in meta.groups:
		by_name[g.name] = g
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var g: Dictionary = by_name.get(String(mi.name), {})
		if g.is_empty():
			push_warning("unmatched mesh " + mi.name)
			continue
		var m := _material(int(g.mat), g.vc, g.uv, g.recv)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.roof != "":
			var r := _roof(g.roof)
			r.nodes.append(mi)
			if not r.mats.has(m):
				r.mats.append(m)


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
	for l in meta.lights:
		var o := OmniLight3D.new()
		o.position = Vector3(l.pos[0], l.pos[1], l.pos[2])
		o.light_color = Color.html(l.color)
		o.light_energy = l.intensity
		o.light_specular = 0.0
		o.omni_range = l.distance if float(l.distance) > 0.0 else 200.0
		o.omni_attenuation = l.decay
		o.shadow_enabled = false
		add_child(o)


func _build_hunter() -> void:
	var model := _load_glb(SLICE + "hunter.glb")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var src: Material = mi.mesh.surface_get_material(0)
		var nm := src.resource_name if src else ""
		if not nm.begins_with("BH"):
			continue
		var idx := int(nm.substr(2))
		mi.material_override = _material(idx, false, meta.materials[idx].map >= 0, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hunter = Hunter.new()
	add_child(hunter)
	hunter.setup(model, meta.rig, float(meta.hunterLeg))


# ------------------------------------------------------------------ per frame
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_C:
		iso = not iso
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_V:
		fade_mode = (fade_mode + 1) % 3
		RenderingServer.global_shader_parameter_set("bh_fade_mode", fade_mode)
	if e is InputEventMouseButton and e.pressed and iso:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			iso_size = maxf(8.0, iso_size * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			iso_size = minf(40.0, iso_size / 0.92)


func _process(dt: float) -> void:
	t += dt
	var input := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var move := Vector3.ZERO
	if input.length() > 0.0:
		input = input.normalized()
		# screen-relative: right and "up the screen", flattened onto the ground
		var right := cam.global_transform.basis.x
		var fwd := -cam.global_transform.basis.z
		right.y = 0.0
		fwd.y = 0.0
		move = (right.normalized() * input.x - fwd.normalized() * input.y).normalized()
	hunter.step(move, Input.is_key_pressed(KEY_SHIFT), dt, _collide)
	cam_target = cam_target.lerp(Vector3(hunter.position.x, 0, hunter.position.z), 1.0 - exp(-dt * 6.0))
	_update_camera()
	_update_roofs(dt)
	for a in anim_mats:
		var k := 0.0
		match a[1]:
			"lake": k = 0.45 + sin(t * 0.7) * 0.08
			"ship": k = 0.6 + sin(t * 1.3) * 0.25
			"coals": k = 1.2 + sin(t * 3.1) * 0.3 + randf() * 0.2
		a[0].set_shader_parameter("emissive_intensity", k)
	if OS.get_cmdline_user_args().has("--fps"):
		# perf probe: walk a lap of the slice in each camera, report the worst second, quit
		var lap := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]
		if int(t) != int(t - dt):
			print("fps ", Engine.get_frames_per_second(), " iso " if iso else " web ", hunter.position)
			if int(t) == 8:
				iso = true
			if int(t) == 16:
				get_tree().quit()
		hunter.step(lap[int(t / 2.0) % 4], true, dt, _collide)
	hud.text = "%s camera · C to switch%s\n%s · V to switch\n%d fps" % ["ISO" if iso else "TODAY'S", " · wheel zooms" if iso else "", FADE_NAMES[fade_mode], Engine.get_frames_per_second()]


func _update_camera() -> void:
	if iso:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = iso_size
		var dir := Vector3(cos(ISO_PITCH) * sin(ISO_YAW), sin(ISO_PITCH), cos(ISO_PITCH) * cos(ISO_YAW))
		cam.position = cam_target + dir * ISO_DIST
		RenderingServer.global_shader_parameter_set("bh_fog_offset", ISO_DIST - cam_offset.length())
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.position = cam_target + cam_offset
		RenderingServer.global_shader_parameter_set("bh_fog_offset", 0.0)
	cam.look_at(Vector3(cam_target.x, look_y, cam_target.z), Vector3.UP)
	moon.global_transform = Transform3D(Basis.IDENTITY, cam_target + Vector3(-18, 42, 14)).looking_at(cam_target, Vector3.UP)
	# occlusion dither around the hunter (and the aim point, which sits on him here)
	var h := get_viewport().get_visible_rect().size.y
	var focus := Vector3(hunter.position.x, 1.1, hunter.position.z)
	var aim := Vector3(hunter.position.x, 1.15, hunter.position.z)
	var inv := cam.global_transform.affine_inverse()
	RenderingServer.global_shader_parameter_set("bh_cam_pos", cam.global_position)
	RenderingServer.global_shader_parameter_set("bh_player_screen", cam.unproject_position(focus))
	RenderingServer.global_shader_parameter_set("bh_player_depth", -(inv * focus).z)
	RenderingServer.global_shader_parameter_set("bh_fade_radius", h * 0.24)
	RenderingServer.global_shader_parameter_set("bh_aim_screen", cam.unproject_position(aim))
	RenderingServer.global_shader_parameter_set("bh_aim_depth", -(inv * aim).z)
	RenderingServer.global_shader_parameter_set("bh_aim_radius", h * 0.15)


func _update_roofs(dt: float) -> void:
	var px := hunter.position.x
	var pz := hunter.position.z
	for id in roofs:
		var r: Dictionary = roofs[id]
		var inside := false
		for rc in r.rects:
			# zones are grid cells (lower edge included, like the web's floor()); building rooms are open rects
			var lo: bool = r.kind == "zone"
			if (px >= rc[0] if lo else px > rc[0]) and px < rc[1] and (pz >= rc[2] if lo else pz > rc[2]) and pz < rc[3]:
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
			n.visible = r.opacity > 0.01
		if r.kind == "zone":
			var cut: float = r.h + 1.0 if r.opacity >= 1.0 else meta.globals.cut + (r.h + 0.6 - meta.globals.cut) * r.opacity
			for m in r.cut_mats:
				m.set_shader_parameter("cut_h", cut)


func _collide(p: Vector3, rad: float) -> Vector3:
	for _pass in 2:
		for c in colliders:
			if c.type == "box":
				var cx := clampf(p.x, c.min[0], c.max[0])
				var cz := clampf(p.z, c.min[1], c.max[1])
				var dx: float = p.x - cx
				var dz: float = p.z - cz
				var d2: float = dx * dx + dz * dz
				if d2 >= rad * rad:
					continue
				if d2 > 1e-8:
					var d: float = sqrt(d2)
					p.x = cx + dx / d * rad
					p.z = cz + dz / d * rad
				else:
					# centre inside the box: out along the shortest side
					var outs: Array = [p.x - c.min[0], c.max[0] - p.x, p.z - c.min[1], c.max[1] - p.z]
					var k: int = outs.find(outs.min())
					match k:
						0: p.x = c.min[0] - rad
						1: p.x = c.max[0] + rad
						2: p.z = c.min[1] - rad
						3: p.z = c.max[1] + rad
			else:
				var dx: float = p.x - c.pos[0]
				var dz: float = p.z - c.pos[1]
				var rr: float = rad + float(c.r)
				var d2: float = dx * dx + dz * dz
				if d2 >= rr * rr or d2 < 1e-8:
					continue
				var d: float = sqrt(d2)
				p.x = c.pos[0] + dx / d * rr
				p.z = c.pos[1] + dz / d * rr
	return p


# ------------------------------------------------------------------ comparison shots
func _place(v: Vector2) -> void:
	hunter.position = Vector3(v.x, 0, v.y)
	hunter.vel = Vector3.ZERO
	hunter.facing = 0.0
	cam_target = hunter.position


func _shots(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	set_process(false)
	for mode in [false, true]:
		iso = mode
		for name in VIEWS:
			_place(VIEWS[name])
			for _f in 20:
				_update_camera()
				_update_roofs(0.1)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s%s.png" % [out, name, "_iso" if mode else ""])
			print("shot ", name, " iso" if mode else "")
	get_tree().quit()
