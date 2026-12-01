class_name MapMeshes
extends RefCounted
## Greybox meshes from MapBuilder's pieces, merged per area or building so the camera culls whole
## pieces of the map. Ground, floors and water lie flat; walls, props and borders are boxes; posts,
## columns and trunks are cylinders; canopies are cones. Whatever stands in an occluder's footprint
## gets the "cut" material and slices down with it; each roof has its own fading material; trees get
## the dithering one. Colours ride on the vertices, so a bucket is one draw call.

const FLAT := ["ground", "floor", "water", "deck", "reeds"]
const CUT_KINDS := ["wall", "column", "block", "rail"]   # slice down with their building; furniture and door frames stay
const DARK := Color("#161b15")
const ROOF := "#3a3c40"

var root := Node3D.new()
var occ_nodes := {}             # occluder id -> [MeshInstance3D] (cut_h set per instance)
var occ_tops := {}              # occluder id -> its tallest piece
var roof_nodes := {}            # roof id -> { node, mat }
var lake_mat: ShaderMaterial

var _buckets := {}              # key -> { st: SurfaceTool, mat, occ }


static func build(b: MapBuilder) -> MapMeshes:
	var m := MapMeshes.new()
	m.root.name = "Map"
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
		_buckets[key] = { "st": st, "mat": mat, "occ": occ }
	return _buckets[key].st


func _piece(b: MapBuilder, p: Dictionary) -> void:
	var kind: String = p.kind
	var col := Color(p.color) if p.color != "" else Color.WHITE
	var y0 := float(p.y0)
	var h := float(p.h)
	if kind == "water":
		var st := _bucket("water|" + String(p.group), Grey.water(String(p.group)))
		_quad(st, p.rect, -0.08, Color.WHITE)
		if p.group == "lake":
			lake_mat = Grey.water("lake")
		return
	if kind == "roof":
		var id: String = p.group
		var mat := BhMat.make(BhMat.info({ "color": ROOF, "transparent": true }), false, false, true, [])
		var st := _bucket("roof|" + id, mat)
		_box(st, p.rect, y0, y0 + h, Color.WHITE)
		roof_nodes[id] = { "mat": mat }
		return
	if kind in FLAT:
		var c := col
		if kind == "ground" and b.layout.is_area(String(p.group)):
			c = col.lerp(DARK, 0.68)
		elif kind == "floor":
			c = col.lerp(DARK, 0.55)
		elif kind == "reeds":
			_reeds(b, p)
			return
		var st := _bucket("flat|" + String(p.group), Grey.mat("#ffffff", "", true))
		var lift := 0.0 if kind == "ground" else (0.02 if kind == "floor" else 0.0)
		if kind == "deck":
			_box(st, p.rect, 0.0, h, c)
		else:
			_quad(st, p.rect, lift, c)
		return
	if kind == "tree":
		var at: Array = p.at
		var group := String(p.group)
		var st := _bucket("tree|" + group, Grey.mat("#ffffff", "tree", true))
		var r := float(p.r)
		_cylinder(st, float(at[0]), float(at[1]), 0.18, 0.0, h * 0.45, Color("#3a2a1c"))
		_cone(st, float(at[0]), float(at[1]), r, h * 0.3, h, col)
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
	var occ := _occ_at(b, cx, cz) if kind in CUT_KINDS else ""
	var key := ("cut|" + occ) if occ != "" else ("solid|" + String(p.group))
	var st := _bucket(key, Grey.mat("#ffffff", "cut" if occ != "" else "", true), occ)
	if occ != "":
		occ_tops[occ] = maxf(float(occ_tops.get(occ, 0.0)), y0 + h)
	if p.has("rect"):
		_box(st, p.rect, y0, y0 + h, col)
	else:
		_cylinder(st, cx, cz, float(p.r), y0, y0 + h, col)


func _reeds(b: MapBuilder, p: Dictionary) -> void:
	var st := _bucket("solid|reeds", Grey.mat("#ffffff", "", true))
	var r: Array = p.rect
	for k in 6:
		var x := lerpf(float(r[0]), float(r[2]), b.rng.randf())
		var z := lerpf(float(r[1]), float(r[3]), b.rng.randf())
		_cone(st, x, z, 0.25, 0.0, b.rng.randf_range(0.6, 1.2), Color(p.color).lerp(DARK, b.rng.randf_range(0.0, 0.4)))


func _finish() -> void:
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


# ------------------------------------------------------------------ geometry
func _tri(st: SurfaceTool, n: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(d)


func _face(st: SurfaceTool, n: Vector3, c: Color, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	# a b d e counter-clockwise seen from the normal's side; Godot's front faces are clockwise
	_tri(st, n, c, a, d, b)
	_tri(st, n, c, a, e, d)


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


func _cylinder(st: SurfaceTool, x: float, z: float, r: float, y0: float, y1: float, c: Color, n := 8) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(x + cos(a0) * r, 0, z + sin(a0) * r)
		var p1 := Vector3(x + cos(a1) * r, 0, z + sin(a1) * r)
		var nm := Vector3(cos((a0 + a1) / 2.0), 0, sin((a0 + a1) / 2.0))
		_face(st, nm, c.darkened(0.1), Vector3(p1.x, y0, p1.z), Vector3(p0.x, y0, p0.z), Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z))
		_tri(st, Vector3.UP, c, Vector3(x, y1, z), Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z))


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
