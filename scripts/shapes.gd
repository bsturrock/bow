class_name Shapes
extends RefCounted
## Meshes built in code for the machines (ShrineLook, OdditronLook): turned boxes, round bars, flat rings,
## lathed surfaces and gears, vertex-coloured, through MapMeshes' face builders.

var mm := MapMeshes.new()


## MapMeshes makes a root node it never needs here: free it when done.
func free_root() -> void:
	if is_instance_valid(mm.root):
		mm.root.free()


func glow_mat(color: String, emissive: String, k: float) -> ShaderMaterial:
	return BhMat.make(BhMat.info({ "color": color, "emissive": emissive, "emissiveIntensity": k }), true, false, true, [])


func mesh(st: SurfaceTool, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func ob(st: SurfaceTool, at: Vector3, size: Vector3, rot: Vector3, col: String) -> void:
	mm._obox(st, { "at": [at.x, at.y, at.z], "size": [size.x, size.y, size.z], "rot": [rot.x, rot.y, rot.z], "color": col })


## A round bar from p0 to p1, capped.
func tube(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float, col: Color, n := 10) -> void:
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	for i in n:
		var d0 := u * cos(TAU * i / n) + v * sin(TAU * i / n)
		var d1 := u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)
		mm._quad_toward(st, d0 + d1, col.darkened(0.12), p0 + d0 * r, p0 + d1 * r, p1 + d1 * r, p1 + d0 * r)
		mm._tri_toward(st, ax, col, p1, p1 + d0 * r, p1 + d1 * r)
		mm._tri_toward(st, -ax, col.darkened(0.25), p0, p0 + d1 * r, p0 + d0 * r)


## A flat ring about axis `ax` through `c`: r0 to r1, `thick` deep.
func ring(st: SurfaceTool, c: Vector3, ax: Vector3, r0: float, r1: float, thick: float, col: Color, n := 28) -> void:
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var f := c + ax * thick / 2.0
	var b := c - ax * thick / 2.0
	for i in n:
		var d0 := u * cos(TAU * i / n) + v * sin(TAU * i / n)
		var d1 := u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)
		mm._quad_toward(st, ax, col, f + d0 * r0, f + d1 * r0, f + d1 * r1, f + d0 * r1)
		mm._quad_toward(st, -ax, col.darkened(0.3), b + d0 * r0, b + d0 * r1, b + d1 * r1, b + d1 * r0)
		mm._quad_toward(st, d0 + d1, col.darkened(0.12), f + d0 * r1, f + d1 * r1, b + d1 * r1, b + d0 * r1)
		if r0 > 0.001:
			mm._quad_toward(st, -(d0 + d1), col.darkened(0.35), f + d0 * r0, b + d0 * r0, b + d1 * r0, f + d1 * r0)


## A surface turned about the vertical through `base` from a profile [[r, y], ...], each step's outside
## facing away from the axis (or down, inside a bell).
func lathe(st: SurfaceTool, base: Vector3, prof: Array, col: Color, n := 14) -> void:
	for k in prof.size() - 1:
		var r0: float = prof[k][0]
		var y0: float = prof[k][1]
		var r1: float = prof[k + 1][0]
		var y1: float = prof[k + 1][1]
		for i in n:
			var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
			var want := (d0 + d1) * 0.5 * (y1 - y0) - Vector3.UP * (r1 - r0)
			if want.length() < 1e-5:
				continue
			var shade := col.darkened(0.1 * (0.5 + 0.5 * sin(TAU * i / n * 2.0)))
			mm._quad_toward(st, want, shade, base + d0 * r0 + Vector3(0, y0, 0), base + d1 * r0 + Vector3(0, y0, 0),
				base + d1 * r1 + Vector3(0, y1, 0), base + d0 * r1 + Vector3(0, y1, 0))


## A gear about axis `ax`: a ring with teeth round it.
func gear(st: SurfaceTool, r: float, ax: Vector3, col: Color, teeth: int) -> void:
	ring(st, Vector3.ZERO, ax, r * 0.35, r * 0.82, 0.05, col, teeth * 2)
	ring(st, Vector3.ZERO, ax, 0.0, r * 0.2, 0.08, col.darkened(0.2), 10)
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	for k in teeth:
		var a := TAU * k / teeth
		var d := u * cos(a) + v * sin(a)
		var y := d
		var z := ax
		var x := y.cross(z)
		ob(st, d * r * 0.88, Vector3(r * 0.16, r * 0.22, 0.05), Basis(x, y, z).get_euler(), col.to_html(false))
	for k in 3:   # spokes
		var a := TAU * k / 3.0 + 0.3
		var d := u * cos(a) + v * sin(a)
		ob(st, d * r * 0.27, Vector3(0.03, r * 0.5, 0.04), Basis(d.cross(ax), d, ax).get_euler(), col.darkened(0.15).to_html(false))
