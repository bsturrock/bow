class_name Hitbox
extends RefCounted
## Segment against a rig part's box (slab test in the part mesh's own frame).


## [t (0..1 along p0 -> p1), world normal of the face it went in through], or [] on a miss.
static func ray_box(xf: Transform3D, h: Vector3, p0: Vector3, p1: Vector3) -> Array:
	var inv := xf.affine_inverse()
	var a := inv * p0
	var d := inv * p1 - a
	var tmin := 0.0
	var tmax := 1.0
	var n := Vector3.ZERO
	for ax in 3:
		if absf(d[ax]) < 1e-9:
			if a[ax] < -h[ax] or a[ax] > h[ax]:
				return []
			continue
		var t1 := (-h[ax] - a[ax]) / d[ax]
		var t2 := (h[ax] - a[ax]) / d[ax]
		var sgn := -1.0
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
			sgn = 1.0
		if t1 > tmin:
			tmin = t1
			n = Vector3.ZERO
			n[ax] = sgn
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return []
	var wn := (xf.basis * n).normalized() if n != Vector3.ZERO else -(p1 - p0).normalized()
	return [tmin, wn]


## The first of `meshes` (with box half sizes `halves`, names `names`) the segment goes into:
## { t, point, normal, part, mesh } or {}. Null or hidden meshes are skipped.
static func ray_parts(meshes: Array, halves: Array, names: Array, p0: Vector3, p1: Vector3) -> Dictionary:
	var best := {}
	var best_t := INF
	for i in meshes.size():
		var m: MeshInstance3D = meshes[i]
		# the part itself hidden, not the whole zombie: one out of his sight (Sight hides it) still takes arrows
		if m == null or not is_instance_valid(m) or not m.visible:
			continue
		var r := ray_box(m.global_transform, halves[i], p0, p1)
		if r.is_empty() or float(r[0]) >= best_t:
			continue
		best_t = r[0]
		best = { "t": best_t, "point": p0.lerp(p1, best_t), "normal": r[1], "part": names[i], "mesh": m }
	return best
