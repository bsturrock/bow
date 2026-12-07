class_name MapMeshes
extends RefCounted
## Greybox meshes from MapBuilder's pieces, merged per area or building so the camera culls whole
## pieces of the map. Ground, floors and water lie flat; walls, props and borders are boxes; posts,
## columns and trunks are cylinders; canopies are cones. Whatever stands in an occluder's footprint
## gets the "cut" material and slices down with it; each roof has its own fading material; trees get
## the dithering one. Colours ride on the vertices, so a bucket is one draw call.

const FLAT := ["ground", "floor", "floorseam", "water", "deck", "reeds"]
const CUT_KINDS := ["wall", "column", "block", "rail", "post", "trim"]   # slice down with their building; furniture and door frames stay
const DARK := Color("#161b15")
## A piece's part in a room, carried in its vertex colour's alpha (BhMat, a hidden room): the building
## itself (shown plain in a room he's never been in), its floor (under the fog), or what's in it (not
## drawn there at all). Outdoors it makes no difference.
const ROLE_BUILT := 1.0
const ROLE_FLOOR := 0.5
const ROLE_CONTENTS := 0.25
const BUILT := ["wall", "trim", "post", "column", "doorpost", "threshold", "rail", "beam", "roof", "glass"]
const ROOF := "#3a3c40"
## Pieces drawn from a model (tools/forma, assets/models/<name>.glb) in place of their box, one of these picked
## by where it stands: fit to the piece's rect and height, coloured its colour, shaded like a box.
const MODELED := { "headstone": ["headstone_round", "headstone_peak"] }
const MODELS := "res://assets/models/"

var root := Node3D.new()
var occ_nodes := {}             # occluder id -> [MeshInstance3D] (cut_h set per instance)
var occ_tops := {}              # occluder id -> its tallest piece
var roof_nodes := {}            # roof id -> { node, mat }
var lake_mat: ShaderMaterial
var lake_rects: Array = []      # the lake's water, [x0, z0, x1, z1] each (LakeGlow)
var crash := Vector3.INF        # what's down in the lake (the map's lake_crash): the glow comes from it
var crash_yaw := 0.0
var water_rects: Array = []     # all of it, lake, river and bog (floating, sinking, the lake aliens)
var deck_rects: Array = []      # boards over it (bridges, the jetty): dry, whatever's under them

var _buckets := {}              # key -> { st: SurfaceTool, mat, occ }
static var _models := {}        # model name -> { tris: [[a, b, c, albedo]...] (Godot's winding), box: AABB }
var _role := ROLE_CONTENTS      # the piece being built's (ROLE_*), on every vertex _tri writes


static func build(b: MapBuilder) -> MapMeshes:
	var m := MapMeshes.new()
	m.root.name = "Map"
	var cd: Dictionary = b.layout.data.get("lake_crash", {})
	if not cd.is_empty():
		m.crash = Vector3(float(cd.at[0]), 0, float(cd.at[1]))
		m.crash_yaw = float(cd.get("yaw", 0.0))
	for p: Dictionary in b.pieces:
		m._piece(b, p)
	m._finish()
	return m


func _occ_at(b: MapBuilder, x: float, z: float) -> String:
	for id: String in b.occluders:
		for a: Array in b.occluders[id].areas:
			if x > float(a[0]) - 0.2 and x < float(a[1]) + 0.2 and z > float(a[2]) - 0.2 and z < float(a[3]) + 0.2:
				return id
	return ""


func _bucket(key: String, mat: Material, occ := "") -> SurfaceTool:
	if not _buckets.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if occ != "":
			st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)   # each piece's wall line (cut_line)
		_buckets[key] = { "st": st, "mat": mat, "occ": occ }
	return _buckets[key].st


func _piece(b: MapBuilder, p: Dictionary) -> void:
	var kind: String = p.kind
	_role = ROLE_FLOOR if kind in ["floor", "floorseam"] else (ROLE_BUILT if kind in BUILT else ROLE_CONTENTS)
	var col := Color(p.color) if p.color != "" else Color.WHITE
	var y0 := float(p.y0)
	var h := float(p.h)
	if kind == "water":
		var st := _bucket("water|" + String(p.group), Grey.water(String(p.group)))
		var fl: Array = p.get("flow", [0.0, 1.0])   # which way it runs, in its vertex colour (Grey._clear_water)
		_quad(st, p.rect, -0.08, Color(float(fl[0]) * 0.5 + 0.5, float(fl[1]) * 0.5 + 0.5, 1.0))
		water_rects.append(p.rect)
		if BED_DEPTH.has(String(p.group)):
			_beds.append([p.rect, String(p.group)])
		if p.group == "lake":
			lake_mat = Grey.water("lake")
			lake_rects.append(p.rect)
		return
	if kind == "roof":
		var id: String = p.group
		if not roof_nodes.has(id):
			roof_nodes[id] = { "mat": BhMat.make(BhMat.info({ "color": "#ffffff", "transparent": true }), true, false, true, []) }
		var st := _bucket("roof|" + id, roof_nodes[id].mat)
		if p.get("spire", false):
			_spire(st, p.rect, y0, h, col)
		elif p.has("ridge") and h > 0.3:
			_gable(st, p, col)
			occ_tops[id] = maxf(float(occ_tops.get(id, 0.0)), y0 + h)
		else:
			_box(st, p.rect, y0, y0 + h, col)
		return
	if kind in FLAT:
		var c := col
		if kind == "ground" and b.layout.is_area(String(p.group)) and not b.layout.areas[p.group].has("floor"):
			c = col.lerp(DARK, 0.68)
		elif kind == "floor":
			c = col.lerp(DARK, 0.55)
		elif kind == "reeds":
			_reeds(b, p)
			return
		var st := _bucket("flat|" + String(p.group), Grey.mat("#ffffff", "", true))
		var lift: float = { "ground": 0.0, "floor": 0.02, "floorseam": 0.03 }.get(kind, 0.0)
		if kind == "ground" and b.layout.is_area(String(p.group)) and (b.layout.areas[p.group].get("floor", []) as Array).size() > 1:
			_ground_quad(st, p.rect, b.layout.areas[p.group].floor, b.layout.areas[p.group].get("grass", []))
		elif kind == "deck":
			deck_rects.append(p.rect)
			_box(st, p.rect, float(p.get("y0", 0.0)), float(p.get("y0", 0.0)) + h, c)
		else:
			_quad(st, p.rect, lift, c)
		return
	if kind == "tree":
		var at: Array = p.at
		var group := String(p.group)
		var st := _bucket("tree|" + group, Grey.mat("#ffffff", "tree", true))
		var r := float(p.r)
		var x := float(at[0])
		var z := float(at[1])
		_cylinder(st, x, z, 0.16, 0.0, h * 0.45, Color("#3a2a1c"), 6)
		if p.get("style", "pine") == "round":
			# an apple tree's crown: two cones base to base
			_cone(st, x, z, r, h * 0.62, h, col)
			_cone_down(st, x, z, r, h * 0.62, h * 0.34, col.darkened(0.15))
		else:
			# a pine: three tiers
			_cone(st, x, z, r, h * 0.22, h * 0.62, col.darkened(0.1))
			_cone(st, x, z, r * 0.75, h * 0.45, h * 0.85, col)
			_cone(st, x, z, r * 0.5, h * 0.66, h, col.lightened(0.06))
		return
	if kind == "fruit_tree":
		_fruit_tree(p)
		return
	if kind == "glow" or kind == "flame":
		# one bucket a colour; in a building off the map, one of its own, so it hides with it (Slice.show_area)
		var bg := String(p.group)
		var own := b.layout.buildings.has(bg) and bool(b.layout.buildings[bg].get("under", false))
		var st := _bucket("glow|" + String(p.color) + ("|" + bg if own else ""), Grey.glow(String(p.color)))
		if kind == "flame":
			_cone(st, float(p.at[0]), float(p.at[1]), float(p.r), y0, y0 + h, Color.WHITE, 5)
		else:
			_box(st, p.rect, y0, y0 + h, Color.WHITE)
		return
	if kind == "tuft":
		var at: Array = p.at
		var st := _bucket("tuft|" + String(p.group), Grey.mat("#ffffff", "", true))
		_cone(st, float(at[0]), float(at[1]), float(p.r), 0.0, h, col, 5)
		return
	if kind == "glass":
		# stained glass: its own colour lit a little, as if the day were behind it; drops with its wall
		var go := _occ_at(b, float(p.rect[0] + p.rect[2]) / 2.0, float(p.rect[1] + p.rect[3]) / 2.0)
		var sg := _bucket("glass|%s|%s" % [go, p.color], Grey.glass(String(p.color), go != ""), go)
		if go != "":
			sg.set_custom(0, cut_line(p))
		_box(sg, p.rect, y0, y0 + h, Color.WHITE)
		return
	if kind == "obox":
		# one hung off a building's wall (the smithy's sign) names its occluder and drops with the wall
		var oc: String = p.get("occ", "")
		var sto := _bucket(("cut|" + oc) if oc != "" else ("solid|" + String(p.group)), Grey.mat("#ffffff", "cut" if oc != "" else "", true), oc)
		if oc != "":
			sto.set_custom(0, cut_line(p))
		_obox(sto, p)
		return
	if kind == "model":
		# a model stood anywhere (MapBuilder.model): its foot's middle at `at`, turned by `rot`, sized by `scale`
		var at: Array = p.at
		var sc: Array = p.get("scale", [1.0, 1.0, 1.0])
		var ro: Array = p.get("rot", [0.0, 0.0, 0.0])
		var xf := Transform3D(Basis.from_euler(Vector3(float(ro[0]), float(ro[1]), float(ro[2]))).scaled_local(
			Vector3(float(sc[0]), float(sc[1]), float(sc[2]))), Vector3(float(at[0]), float(at[1]), float(at[2])))
		_model_xf(_bucket("solid|" + String(p.group), Grey.mat("#ffffff", "", true)), String(p.name), xf,
			Color(p.color) if String(p.get("color", "")) != "" else Color.WHITE)
		return
	if kind == "path":
		var st := _bucket("flat|" + String(p.group), Grey.mat("#ffffff", "", true))
		_strip(st, Vector2(float(p.a[0]), float(p.a[1])), Vector2(float(p.b[0]), float(p.b[1])), float(p.w), maxf(y0, 0.012), col)
		return
	# everything else stands up: cut with its building if it's in one
	var cx: float
	var cz: float
	if p.has("rect"):
		cx = (float(p.rect[0]) + float(p.rect[2])) / 2.0
		cz = (float(p.rect[1]) + float(p.rect[3])) / 2.0
	else:
		cx = float(p.at[0])
		cz = float(p.at[1])
	if MODELED.has(kind) and p.has("rect"):
		var names: Array = MODELED[kind]
		_model(_bucket("solid|" + String(p.group), Grey.mat("#ffffff", "", true)), names[absi(int(cx * 7.0 + cz * 13.0)) % names.size()],
			p.rect, y0, h, col)
		return
	var occ := _occ_at(b, cx, cz) if kind in CUT_KINDS else ""
	var key := ("cut|" + occ) if occ != "" else ("solid|" + String(p.group))
	var st := _bucket(key, Grey.mat("#ffffff", "cut" if occ != "" else "", true), occ)
	if occ != "" and y0 < 0.01:   # what stands on the ground: the tower's upper walls don't widen the lowering
		occ_tops[occ] = maxf(float(occ_tops.get(occ, 0.0)), y0 + h)
	if occ != "":
		st.set_custom(0, cut_line(p))
	if p.has("rect"):
		_box(st, p.rect, y0, y0 + h, col)
	else:
		_cylinder(st, cx, cz, float(p.r), y0, y0 + h, col)


## A model's triangles, read once from its glb: { tris: [[a, b, c, albedo], ...] in Godot's winding, box }.
static func model(name: String) -> Dictionary:
	if not _models.has(name):
		var root := Slice.load_glb(MODELS + name + ".glb")
		var tris: Array = []
		var box := AABB()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D()
			var n: Node = mi
			while n != root:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var mat := mi.mesh.surface_get_material(s)
				var col: Color = (mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else Color.WHITE
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
				for i in range(0, ix.size() - 2, 3):
					var t := [xf * vs[ix[i]], xf * vs[ix[i + 1]], xf * vs[ix[i + 2]], col]
					for k in 3:
						box = AABB(t[k], Vector3.ZERO) if tris.is_empty() and k == 0 else box.expand(t[k])
					tris.append(t)
		root.free()
		_models[name] = { "tris": tris, "box": box }
	return _models[name]


## A model (`model`) stood in `rect` from y0, `h` tall, its front (+z) to the rect's long side's +z (+x if it's
## deeper than wide).
func _model(st: SurfaceTool, name: String, rect: Array, y0: float, h: float, col: Color) -> void:
	var box: AABB = model(name).box
	var w := float(rect[2]) - float(rect[0])
	var d := float(rect[3]) - float(rect[1])
	var turn := d > w
	var c := Vector3((float(rect[0]) + float(rect[2])) / 2.0, y0, (float(rect[1]) + float(rect[3])) / 2.0)
	var k := Vector3((d if turn else w) / maxf(box.size.x, 1e-4), h / maxf(box.size.y, 1e-4), (w if turn else d) / maxf(box.size.z, 1e-4))
	_model_xf(st, name, Transform3D((Basis(Vector3.UP, PI / 2.0) if turn else Basis()).scaled_local(k), c), col)


## A model (`model`) put by `xf` (its foot's middle, the bottom of its box's middle, to the origin first); in `col`
## if given (not white), else its own colours. Shaded like _obox: tops lit, sides and undersides darker.
func _model_xf(st: SurfaceTool, name: String, xf: Transform3D, col: Color) -> void:
	var m := model(name)
	var box: AABB = m.box
	var mid := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for t: Array in m.tris:
		var p: Array = []
		for i in 3:
			p.append(xf * ((t[i] as Vector3) - mid))
		var n: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0])
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized()
		var base: Color = col if col != Color.WHITE else t[3]
		_tri(st, n, base.darkened(0.12 * (1.0 - n.y) if n.y >= 0.0 else 0.12 - 0.2 * n.y), p[0], p[1], p[2])


## Which line a cut piece stands on, for the shader's in-front test (BhMat bh_front): the one
## MapBuilder tagged it with, or one read off its shape: a thin box is a wall along its long side, a
## small one a post; anything bigger (a cottage) drops whole.
static func cut_line(p: Dictionary) -> Color:
	if p.has("line"):
		# w: 1 for a building wall's body, whose ends the shader leaves out (MapBuilder._wall)
		var l: Array = p.line
		return Color(float(l[0]), float(l[1]) if l.size() > 1 else 0.0, float(l[2]) if l.size() > 2 else 0.0,
			1.0 if p.get("ends_hidden", false) else 0.0)
	if p.has("at"):
		return Color(3.0, float(p.at[0]), float(p.at[1]), 0.0)
	var r: Array = p.rect
	var w := float(r[2]) - float(r[0])
	var d := float(r[3]) - float(r[1])
	if w <= 0.6 and d <= 0.6:
		return Color(3.0, (float(r[0]) + float(r[2])) / 2.0, (float(r[1]) + float(r[3])) / 2.0, 0.0)
	if w <= 0.6:
		return Color(1.0, (float(r[0]) + float(r[2])) / 2.0, 0.0, 0.0)
	if d <= 0.6:
		return Color(2.0, (float(r[1]) + float(r[3])) / 2.0, 0.0, 0.0)
	return Color(0.0, 0.0, 0.0, 0.0)


func _reeds(b: MapBuilder, p: Dictionary) -> void:
	var st := _bucket("solid|reeds", Grey.mat("#ffffff", "", true))
	var r: Array = p.rect
	for k in 6:
		var x := lerpf(float(r[0]), float(r[2]), b.rng.randf())
		var z := lerpf(float(r[1]), float(r[3]), b.rng.randf())
		_cone(st, x, z, 0.25, 0.0, b.rng.randf_range(0.6, 1.2), Color(p.color).lerp(DARK, b.rng.randf_range(0.0, 0.4)))


## What lies under the clear water (Grey._clear_water): its bed at its depth, and banks down to it wherever
## its edge meets ground (or shallower water). The bog's opaque: no bed.
const BED_DEPTH := { "river": 1.0, "lake": 9.0 }   # (the lake deepened, 2026-12-05 and again 2026-12-06: "need the lake to be deeper")
const BED := { "river": "#2c3226", "lake": "#1c2420" }
const BANK := "#2e2a22"
const SHELF := { "river": 1.8, "lake": 9.0 }      # m the bed takes to shelve down from a shore (the lake's: a long drop-off)
const SHALLOWS := { "river": "#4a4834", "lake": "#706a52" }
## Where the lake takes in shallower water (the river's mouth) its bed climbs to meet that bed over this many
## metres, instead of dropping away under a wall; the surfaces blend over the same band (Grey._clear_water).
const MOUTH_RAMP := 6.0
const MOUTHS_MAX := 8
var _beds: Array = []           # [rect, group]
var mouths: Array = []          # Vector4(x0, z0, x1, z1): lake edges meeting the river


func _depth_at(x: float, z: float) -> float:
	for bd: Array in _beds:
		var r: Array = bd[0]
		if x > float(r[0]) and x < float(r[2]) and z > float(r[1]) and z < float(r[3]):
			return float(BED_DEPTH[bd[1]])
	return 0.0


func _bed_meshes() -> void:
	var st := _bucket("flat|bed", Grey.mat("#ffffff", "", true))
	for bd: Array in _beds:
		var r: Array = bd[0]
		var deep: float = BED_DEPTH[bd[1]]
		_quad(st, r, -deep, Color(BED[bd[1]]))
		var x0 := float(r[0])
		var z0 := float(r[1])
		var x1 := float(r[2])
		var z1 := float(r[3])
		for e: Array in [[Vector2(x0, z0), Vector2(x1, z0), Vector2(0, -1)], [Vector2(x0, z1), Vector2(x1, z1), Vector2(0, 1)],
				[Vector2(x0, z0), Vector2(x0, z1), Vector2(-1, 0)], [Vector2(x1, z0), Vector2(x1, z1), Vector2(1, 0)]]:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var out: Vector2 = e[2]
			var len_ := a.distance_to(b)
			var n := maxi(1, ceili(len_ / 0.5))
			var run_from := Vector2.INF
			for k in n:
				var p0 := a.lerp(b, float(k) / n)
				var p1 := a.lerp(b, float(k + 1) / n)
				var mid := (p0 + p1) / 2.0 + out * 0.05
				var top := -_depth_at(mid.x, mid.y)
				var mouth := top < -0.01 and top > -deep + 0.01
				if mouth and run_from == Vector2.INF:
					run_from = p0
				if not mouth and run_from != Vector2.INF:
					_mouth(run_from, p0)
					run_from = Vector2.INF
				if top <= -deep + 0.01:
					continue
				var inward := Vector3(-out.x, 0, -out.y)
				if mouth:
					_ramp(st, p0, p1, inward, top, -deep, Color(_bed_color_at(mid.x, mid.y)), Color(BED[bd[1]]))
					continue
				if top > -0.01 and SHELF.has(bd[1]):
					# a shore: a lip of bank, then the bed shelving down from the shallows to the deep
					var lip := -0.14
					_quad_toward(st, inward, Color(BANK), Vector3(p0.x, top, p0.y), Vector3(p1.x, top, p1.y),
						Vector3(p1.x, lip, p1.y), Vector3(p0.x, lip, p0.y))
					_shelf(st, p0, p1, inward, lip, -deep + 0.015, float(SHELF[bd[1]]), Color(SHALLOWS[bd[1]]), Color(BED[bd[1]]))
					continue
				_quad_toward(st, inward, Color(BANK), Vector3(p0.x, top, p0.y), Vector3(p1.x, top, p1.y),
					Vector3(p1.x, -deep, p1.y), Vector3(p0.x, -deep, p0.y))
			if run_from != Vector2.INF:
				_mouth(run_from, b)
	Grey.set_mouths(mouths)


func _bed_color_at(x: float, z: float) -> String:
	for bd: Array in _beds:
		var r: Array = bd[0]
		if x > float(r[0]) and x < float(r[2]) and z > float(r[1]) and z < float(r[3]):
			return BED[bd[1]]
	return BANK


func _mouth(a: Vector2, b: Vector2) -> void:
	if mouths.size() < MOUTHS_MAX:
		mouths.append(Vector4(a.x, a.y, b.x, b.y))


## The bed rising to a shore over `wide` m: steep at first off the lip, then easing into the deep, its colour from
## the shallows' sand to the bed's.
func _shelf(st: SurfaceTool, p0: Vector2, p1: Vector2, inward: Vector3, top: float, bottom: float, wide: float, c0: Color, c1: Color) -> void:
	var steps := 5
	var d := Vector2(inward.x, inward.z) * wide
	for k in steps:
		var u0 := float(k) / steps
		var u1 := float(k + 1) / steps
		var y0 := lerpf(top, bottom, sqrt(u0))
		var y1 := lerpf(top, bottom, sqrt(u1))
		_quad_toward(st, Vector3.UP, c0.lerp(c1, (u0 + u1) / 2.0), Vector3((p0 + d * u0).x, y0, (p0 + d * u0).y),
			Vector3((p1 + d * u0).x, y0, (p1 + d * u0).y), Vector3((p1 + d * u1).x, y1, (p1 + d * u1).y), Vector3((p0 + d * u1).x, y1, (p0 + d * u1).y))


func _ramp(st: SurfaceTool, p0: Vector2, p1: Vector2, inward: Vector3, top: float, bottom: float, c0: Color, c1: Color) -> void:
	var steps := 6
	var d := Vector2(inward.x, inward.z) * MOUTH_RAMP
	for k in steps:
		var u0 := float(k) / steps
		var u1 := float(k + 1) / steps
		var y0 := lerpf(top, bottom, smoothstep(0.0, 1.0, u0))
		var y1 := lerpf(top, bottom, smoothstep(0.0, 1.0, u1))
		var q0 := p0 + d * u0
		var q1 := p1 + d * u0
		var q2 := p1 + d * u1
		var q3 := p0 + d * u1
		_quad_toward(st, Vector3.UP, c0.lerp(c1, (u0 + u1) / 2.0), Vector3(q0.x, y0, q0.y), Vector3(q1.x, y0, q1.y),
			Vector3(q2.x, y1, q2.y), Vector3(q3.x, y1, q3.y))


## An orchard tree: a trunk with a little lean forking into three or four limbs, and a crown of lumps round
## their ends; each its own (`seed`).
## `style`: apple (broad, red fruit), pear (tall and narrow, yellow), plum (small, dark, purple), dead (bare
## limbs), young (a sapling on its stake).
func _fruit_tree(p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed)
	var st := _bucket("tree|" + String(p.group), Grey.mat("#ffffff", "tree", true))
	var at: Array = p.at
	var x := float(at[0])
	var z := float(at[1])
	var h := float(p.h)
	var r := float(p.r)
	var style := String(p.style)
	var leaf := Color(p.color)
	var bark := Color("#4a3a2a") if style != "dead" else Color("#5a5048")
	var lean := Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
	var tw := 0.06 if style == "young" else rng.randf_range(0.15, 0.22)
	var fork_h := h * (0.28 if style != "pear" else 0.36)
	var fork := Vector3(x, 0, z) + Basis.from_euler(lean) * Vector3(0, fork_h, 0)
	_obox(st, { "at": [(x + fork.x) / 2.0, fork_h / 2.0, (z + fork.z) / 2.0], "size": [tw * 2.0, fork_h + 0.1, tw * 2.0],
		"rot": [lean.x, rng.randf() * TAU, lean.z], "color": bark.to_html(false) })
	if style == "young":
		_obox(st, { "at": [x + 0.12, 0.7, z], "size": [0.05, 1.4, 0.05], "rot": [0, 0, 0.04], "color": "#7a6a50" })
		_obox(st, { "at": [x + 0.06, 1.0, z], "size": [0.14, 0.03, 0.03], "rot": [0, 0, 0], "color": "#8a7a5a" })
		_lump(st, fork + Vector3(0, r * 0.4, 0), Vector3(r, r * 0.8, r), leaf, rng)
		return
	var limbs := rng.randi_range(3, 4) if style != "dead" else 5
	var ends: Array = []
	var a0 := rng.randf() * TAU
	for k in limbs:
		var a := a0 + TAU * k / limbs + rng.randf_range(-0.4, 0.4)
		var spread := r * (0.55 if style != "pear" else 0.35) * rng.randf_range(0.7, 1.1)
		var up := (h - fork_h) * rng.randf_range(0.45, 0.7) * (0.75 if style == "dead" else 1.0)
		var e := fork + Vector3(cos(a) * spread, up, sin(a) * spread)
		ends.append(e)
		var mid := (fork + e) / 2.0
		var dir := (e - fork).normalized()
		var y_axis := dir
		var x_axis := y_axis.cross(Vector3.FORWARD).normalized() if absf(y_axis.z) < 0.99 else Vector3.RIGHT
		var z_axis := x_axis.cross(y_axis).normalized()
		var eu := Basis(x_axis, y_axis, z_axis).get_euler()
		var lw := tw * (0.55 if style != "dead" else 0.45)
		_obox(st, { "at": [mid.x, mid.y, mid.z], "size": [lw * 2.0, fork.distance_to(e) + 0.1, lw * 2.0], "rot": [eu.x, eu.y, eu.z],
			"color": bark.to_html(false) })
		if style == "dead":   # a twig off it
			var tdir := (dir + Vector3(rng.randf_range(-0.8, 0.8), 0.3, rng.randf_range(-0.8, 0.8))).normalized()
			var t0 := fork.lerp(e, 0.6)
			var t1 := t0 + tdir * 0.7
			var tm := (t0 + t1) / 2.0
			var tx := tdir.cross(Vector3.FORWARD).normalized() if absf(tdir.z) < 0.99 else Vector3.RIGHT
			var te := Basis(tx, tdir, tx.cross(tdir).normalized()).get_euler()
			_obox(st, { "at": [tm.x, tm.y, tm.z], "size": [0.05, 0.75, 0.05], "rot": [te.x, te.y, te.z], "color": bark.to_html(false) })
	if style == "dead":
		return
	# the crown: a lump at each limb's end and one over the middle, a little overlapping
	var fruit: Array = { "apple": ["#a8322a", "#b8402a", "#8a2a22"], "pear": ["#b8b04a", "#a8a840"], "plum": ["#4a2a4a", "#5a2a50"] }.get(style, [])
	var lumps: Array = []
	for e: Vector3 in ends:
		var lr := r * rng.randf_range(0.5, 0.65)
		lumps.append([e + Vector3(0, lr * 0.3, 0), Vector3(lr, lr * rng.randf_range(0.75, 0.95), lr)])
	var top := r * (0.6 if style != "pear" else 0.55)
	lumps.append([Vector3(fork.x, h - top * 0.8, fork.z) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)),
		Vector3(top, top * (1.0 if style != "pear" else 1.4), top)])
	for lp: Array in lumps:
		_lump(st, lp[0], lp[1], leaf.lerp(Color("#5a7a3a"), rng.randf_range(0.0, 0.25)), rng)
	for k in (rng.randi_range(5, 10) if rng.randf() < 0.8 else 0):
		var lp: Array = lumps[rng.randi() % lumps.size()]
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.4), rng.randf_range(-1, 1)).normalized()
		var c: Vector3 = lp[0] + d * (lp[1] as Vector3) * 0.95
		_obox(st, { "at": [c.x, c.y, c.z], "size": [0.12, 0.12, 0.12], "rot": [0, rng.randf(), 0], "color": fruit[rng.randi() % fruit.size()] })


## A lump of leaves: a rough ball, low poly, each vertex pushed in or out a little, lighter on top.
func _lump(st: SurfaceTool, c: Vector3, rad: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var n := 7
	var lats := [-0.55, 0.05, 0.6]
	var rings: Array = []
	for la: float in lats:
		var ring: Array = []
		var off := rng.randf() * TAU
		for i in n:
			var a := off + TAU * i / n
			var j := rng.randf_range(0.82, 1.12)
			ring.append(c + Vector3(cos(a) * cos(la * PI / 2.0) * rad.x * j, sin(la * PI / 2.0) * rad.y * j, sin(a) * cos(la * PI / 2.0) * rad.z * j))
		rings.append(ring)
	var top := c + Vector3(rng.randf_range(-0.1, 0.1), rad.y * rng.randf_range(0.95, 1.1), rng.randf_range(-0.1, 0.1))
	var bot := c + Vector3(0, -rad.y * 0.7, 0)
	var tri := func(a: Vector3, b: Vector3, d: Vector3) -> void:
		var m := (a + b + d) / 3.0
		var up := clampf((m.y - c.y) / rad.y * 0.5 + 0.5, 0.0, 1.0)
		var shade := col.darkened(0.28 * (1.0 - up)).lightened(0.06 * up)
		_tri_toward(st, m - c, shade, a, b, d)
	for i in n:
		var i2 := (i + 1) % n
		tri.call(bot, rings[0][i], rings[0][i2])
		for r in range(lats.size() - 1):
			# (the rings' starts are turned apart: each quad to its nearest on the next ring)
			var a: Vector3 = rings[r][i]
			var b: Vector3 = rings[r][i2]
			var d: Vector3 = rings[r + 1][i]
			var e: Vector3 = rings[r + 1][i2]
			tri.call(a, b, e)
			tri.call(a, e, d)
		tri.call(top, rings[lats.size() - 1][i], rings[lats.size() - 1][i2])


func _finish() -> void:
	if not _beds.is_empty():
		_bed_meshes()
	for key: String in _buckets:
		var bk: Dictionary = _buckets[key]
		var st: SurfaceTool = bk.st
		var mi := MeshInstance3D.new()
		mi.name = key.replace("|", "_")
		mi.mesh = st.commit()
		mi.material_override = bk.mat
		var flat := key.begins_with("flat") or key.begins_with("water")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if flat else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
		if bk.occ != "":
			if not occ_nodes.has(bk.occ):
				occ_nodes[bk.occ] = []
			occ_nodes[bk.occ].append(mi)
		if key.begins_with("roof|"):
			roof_nodes[key.substr(5)].node = mi


## A quad facing `want` (corners in order round it, either way): flips the order if need be.
func _quad_toward(st: SurfaceTool, want: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	var n := (b - a).cross(d - a)
	if n.dot(want) > 0.0:
		_face(st, want.normalized(), c, a, b, d, e)
	else:
		_face(st, want.normalized(), c, a, e, d, b)


func _tri_toward(st: SurfaceTool, want: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3) -> void:
	if (b - a).cross(d - a).dot(want) > 0.0:
		_tri(st, want.normalized(), c, a, d, b)
	else:
		_tri(st, want.normalized(), c, a, b, d)


## A gable roof over a rect (web Building.gable): two slopes past the walls by `ov`, rows of shingle,
## a ridge cap, and the gable ends in the wall colour.
func _gable(st: SurfaceTool, p: Dictionary, col: Color) -> void:
	var r: Array = p.rect
	var y := float(p.y0)
	var rise := float(p.h)
	var ov := float(p.ov)
	var along_x: bool = p.ridge == "x"
	# a: along the ridge, b: across it
	var a0: float = (r[0] if along_x else r[1]) - ov
	var a1: float = (r[2] if along_x else r[3]) + ov
	var b0: float = r[1] if along_x else r[0]
	var b1: float = r[3] if along_x else r[2]
	var bm := (b0 + b1) / 2.0
	var half := (b1 - b0) / 2.0
	var drop := ov * rise / half
	var P := func(a: float, b: float, yy: float) -> Vector3:
		return Vector3(a, yy, b) if along_x else Vector3(b, yy, a)
	var sh := Color(p.shingle)
	for s: float in [-1.0, 1.0]:
		var be := bm + s * (half + ov)
		var want: Vector3 = (P.call(0.0, s, 0.0) - P.call(0.0, 0.0, 0.0)) * rise / half + Vector3.UP
		_quad_toward(st, want, col, P.call(a0, be, y - drop), P.call(a1, be, y - drop), P.call(a1, bm, y + rise), P.call(a0, bm, y + rise))
		# shingle rows down the slope
		var k := 0.12
		while k < 0.96:
			var bb := lerpf(be, bm, k)
			var yy := lerpf(y - drop, y + rise, k) + 0.03
			var bb2 := lerpf(be, bm, k + 0.025)
			var yy2 := lerpf(y - drop, y + rise, k + 0.025) + 0.03
			_quad_toward(st, want, sh, P.call(a0, bb, yy), P.call(a1, bb, yy), P.call(a1, bb2, yy2), P.call(a0, bb2, yy2))
			k += 0.11
	# the ridge cap
	var rc := col.darkened(0.25)
	_quad_toward(st, Vector3.UP, rc, P.call(a0, bm - 0.12, y + rise + 0.06), P.call(a1, bm - 0.12, y + rise + 0.06),
		P.call(a1, bm + 0.12, y + rise + 0.06), P.call(a0, bm + 0.12, y + rise + 0.06))
	# gable ends, flush with the end walls
	var gc := Color(p.gable)
	for end: Array in [[(r[0] if along_x else r[1]), -1.0], [(r[2] if along_x else r[3]), 1.0]]:
		var ae: float = end[0]
		var want: Vector3 = P.call(float(end[1]), 0.0, 0.0) - P.call(0.0, 0.0, 0.0)
		_tri_toward(st, want, gc, P.call(ae, b0, y), P.call(ae, b1, y), P.call(ae, bm, y + rise))


## A four-sided spire over a rect.
func _spire(st: SurfaceTool, r: Array, y: float, h: float, col: Color) -> void:
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var tip := Vector3((x0 + x1) / 2.0, y + h, (z0 + z1) / 2.0)
	var cs := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	for i in 4:
		var a: Vector3 = cs[i]
		var b: Vector3 = cs[(i + 1) % 4]
		var mid := (a + b) / 2.0
		var want := Vector3(mid.x - tip.x, 0.0, mid.z - tip.z).normalized() + Vector3.UP * 0.4
		_tri_toward(st, want, col.darkened(0.08 * i), a, b, tip)


func _tri(st: SurfaceTool, n: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3) -> void:
	st.set_normal(n)
	c.a = _role
	st.set_color(c)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(d)


func _face(st: SurfaceTool, n: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	# a b d e counter-clockwise seen from the normal's side; Godot's front faces are clockwise
	_tri(st, n, c, a, d, b)
	_tri(st, n, c, a, e, d)


## Open ground (an outdoor area's, MapBuilder._ground): each corner coloured from the area's palette by where it
## is, so the colours run into each other in broad patches instead of a checkerboard of 2 m squares.
func _ground_quad(st: SurfaceTool, r: Array, palette: Array, grass: Array) -> void:
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var a := Vector3(x0, 0, z1)
	var b := Vector3(x1, 0, z1)
	var d := Vector3(x1, 0, z0)
	var e := Vector3(x0, 0, z0)
	st.set_normal(Vector3.UP)
	for v: Vector3 in [a, d, b, a, e, d]:
		var c := ground_color(v.x, v.z, palette, grass)
		c.a = _role
		st.set_color(c)
		st.add_vertex(v)


## The ground's colour at x z from an area's palette: a slow drift through it, a quicker mottle over that, and
## where the grass grows thick (its `grass` colours, darkened) broad patches of it.
static func ground_color(x: float, z: float, palette: Array, grass := []) -> Color:
	var n := palette.size()
	var u := _vnoise(x * 0.11, z * 0.11) * 0.75 + _vnoise(x * 0.37 + 11.0, z * 0.37 + 5.0) * 0.25
	var f := clampf(u, 0.0, 0.999) * (n - 1)
	var i := int(f)
	var c := Color(palette[i]).lerp(Color(palette[mini(i + 1, n - 1)]), f - i)
	if not grass.is_empty():
		var lush := smoothstep(0.5, 0.78, _vnoise(x * 0.16 - 23.0, z * 0.16 + 41.0))
		c = c.lerp(Color(grass[0]).darkened(0.3), lush * 0.55)
	var m := (_vnoise(x * 0.9 + 3.0, z * 0.9 - 7.0) - 0.5) * 2.0
	return c.darkened(m * 0.08) if m > 0.0 else c.lightened(-m * 0.05)


## Smooth value noise, 0..1.
static func _vnoise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var h := func(i: float, j: float) -> float: return fposmod(sin(i * 127.1 + j * 311.7) * 43758.5453, 1.0)
	return lerpf(lerpf(h.call(ix, iz), h.call(ix + 1.0, iz), fx), lerpf(h.call(ix, iz + 1.0), h.call(ix + 1.0, iz + 1.0), fx), fz)


func _quad(st: SurfaceTool, r: Array, y: float, c: Color) -> void:
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	_face(st, Vector3.UP, c, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0))


func _box(st: SurfaceTool, r: Array, y0: float, y1: float, c: Color) -> void:
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var side := c.darkened(0.12)
	_face(st, Vector3.UP, c, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0))
	_face(st, Vector3.BACK, side, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	_face(st, Vector3.FORWARD, side, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))
	_face(st, Vector3.RIGHT, side, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1))
	_face(st, Vector3.LEFT, side, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))


## A box turned any way (MapBuilder.obox: an overturned cart, a skeleton's bones, an anvil): `at` its
## centre, `size` its edges, `rot` Euler angles (rad, Godot's YXZ order). Bottom face included, since a
## tilted box shows it.
func _obox(st: SurfaceTool, p: Dictionary) -> void:
	var c := Vector3(float(p.at[0]), float(p.at[1]), float(p.at[2]))
	var hs := Vector3(float(p.size[0]), float(p.size[1]), float(p.size[2])) / 2.0
	var bs := Basis.from_euler(Vector3(float(p.rot[0]), float(p.rot[1]), float(p.rot[2])))
	var col := Color(p.color)
	var side := col.darkened(0.12)
	var v := func(x: float, y: float, z: float) -> Vector3: return c + bs * Vector3(x * hs.x, y * hs.y, z * hs.z)
	_face(st, bs * Vector3.UP, col, v.call(-1, 1, 1), v.call(1, 1, 1), v.call(1, 1, -1), v.call(-1, 1, -1))
	_face(st, bs * Vector3.DOWN, side.darkened(0.2), v.call(-1, -1, -1), v.call(1, -1, -1), v.call(1, -1, 1), v.call(-1, -1, 1))
	_face(st, bs * Vector3.BACK, side, v.call(-1, -1, 1), v.call(1, -1, 1), v.call(1, 1, 1), v.call(-1, 1, 1))
	_face(st, bs * Vector3.FORWARD, side, v.call(1, -1, -1), v.call(-1, -1, -1), v.call(-1, 1, -1), v.call(1, 1, -1))
	_face(st, bs * Vector3.RIGHT, side, v.call(1, -1, 1), v.call(1, -1, -1), v.call(1, 1, -1), v.call(1, 1, 1))
	_face(st, bs * Vector3.LEFT, side, v.call(-1, -1, -1), v.call(-1, -1, 1), v.call(-1, 1, 1), v.call(-1, 1, -1))


func _cylinder(st: SurfaceTool, x: float, z: float, r: float, y0: float, y1: float, c: Color, n := 8) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(x + cos(a0) * r, 0, z + sin(a0) * r)
		var p1 := Vector3(x + cos(a1) * r, 0, z + sin(a1) * r)
		var nm := Vector3(cos((a0 + a1) / 2.0), 0, sin((a0 + a1) / 2.0))
		_face(st, nm, c.darkened(0.1), Vector3(p1.x, y0, p1.z), Vector3(p0.x, y0, p0.z), Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z))
		_tri(st, Vector3.UP, c, Vector3(x, y1, z), Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z))


## A flat band between two points, rounded off at the ends with a square so joins don't gap.
func _strip(st: SurfaceTool, a: Vector2, b: Vector2, w: float, y: float, c: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * w / 2.0
	var a2 := a - d * w * 0.3
	var b2 := b + d * w * 0.3
	var p := [a2 + n, b2 + n, b2 - n, a2 - n]
	var v: Array = p.map(func(q: Vector2) -> Vector3: return Vector3(q.x, y, q.y))
	_quad_toward(st, Vector3.UP, c, v[0], v[1], v[2], v[3])


## A cone pointing down (the underside of a round crown).
func _cone_down(st: SurfaceTool, x: float, z: float, r: float, y0: float, y1: float, c: Color, n := 7) -> void:
	var tip := Vector3(x, y1, z)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(x + cos(a0) * r, y0, z + sin(a0) * r)
		var p1 := Vector3(x + cos(a1) * r, y0, z + sin(a1) * r)
		var mid := (a0 + a1) / 2.0
		_tri_toward(st, Vector3(cos(mid), -0.6, sin(mid)), c, p0, p1, tip)


func _cone(st: SurfaceTool, x: float, z: float, r: float, y0: float, y1: float, c: Color, n := 7) -> void:
	var tip := Vector3(x, y1, z)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(x + cos(a0) * r, y0, z + sin(a0) * r)
		var p1 := Vector3(x + cos(a1) * r, y0, z + sin(a1) * r)
		var mid := (a0 + a1) / 2.0
		var nm := Vector3(cos(mid), r / maxf(0.01, y1 - y0), sin(mid)).normalized()
		var shade := c.darkened(0.15 * (0.5 + 0.5 * sin(a0 * 1.7)))
		_tri(st, nm, shade, p0, p1, tip)
		_tri(st, Vector3.DOWN, c.darkened(0.3), p1, p0, Vector3(x, y0, z))
