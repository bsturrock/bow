class_name FloorWear
extends RefCounted

const SHOWN_DIM := 0.55
const PLANK := 0.45
const SEAM_GAP := 0.022
const FLAG := 1.0
const LAID_Y := 0.023
const LAID_H := 0.004
const WORN_REACH := 1.6
const FLOOR_UNSET := "#4a3d2c"


static func rooms(d: ChapelDress, b: Dictionary, walks := {}, odd := 0.3, keep_clear: Array = []) -> void:
	var look: Dictionary = b.get("look", {})
	var bare := Color(String(look.get("floor", FLOOR_UNSET)))
	var base := bare.lerp(MapMeshes.DARK, SHOWN_DIM)
	var holes := keep_clear.duplicate()
	for h: Array in b.get("holes", []):
		holes.append(Rect2(float(h[0]), float(h[1]), float(h[2]) - float(h[0]), float(h[3]) - float(h[1])))
	for rm: Array in b.rooms:
		var r := Rect2(float(rm[1]), float(rm[2]), float(rm[3]) - float(rm[1]), float(rm[4]) - float(rm[2]))
		if String(look.get("floor_kind", "planks")) == "flags":
			flags(d, r, base, odd, holes)
		else:
			boards(d, r, base, bare, walks.get(String(rm[0]), PackedVector2Array()), odd, holes)


static func boards(d: ChapelDress, r: Rect2, base: Color, bare: Color, walk: PackedVector2Array, odd: float, skip: Array) -> void:
	var z := r.position.y
	while z + PLANK <= r.end.y + 0.01:
		var x := r.position.x + d.rng.randf_range(0.0, 0.8)
		while x < r.end.x - 0.4:
			var l := minf(d.rng.randf_range(0.9, 2.6), r.end.x - x)
			var c := Vector2(x + l / 2.0, z + PLANK / 2.0)
			var worn := _worn(c, walk)
			var plank := Rect2(c - Vector2(l, PLANK) / 2.0, Vector2(l, PLANK))
			if d.rng.randf() < odd + worn * 0.55 and not _hits(plank, skip):
				var col := base.lerp(bare, 0.12 + 0.3 * worn) if worn > 0.2 or d.rng.randf() < 0.45 else base.darkened(d.rng.randf_range(0.06, 0.14))
				_laid(d, c, Vector2(l - 0.03, PLANK - 2.0 * SEAM_GAP), col)
			x += l + 0.03
		z += PLANK


static func flags(d: ChapelDress, r: Rect2, base: Color, odd: float, skip: Array) -> void:
	var j := 0
	while r.position.y + j * FLAG < r.end.y - 0.3:
		var i := 0
		while r.position.x + i * FLAG < r.end.x - 0.3:
			var t := Rect2(r.position.x + i * FLAG, r.position.y + j * FLAG, FLAG, FLAG).intersection(r)
			i += 1
			if d.rng.randf() >= odd or _hits(t, skip):
				continue
			var col := base.lightened(d.rng.randf_range(0.04, 0.12)) if d.rng.randf() < 0.5 else base.darkened(d.rng.randf_range(0.1, 0.25))
			var inner := t.grow(-SEAM_GAP - 0.01)
			if d.rng.randf() < 0.25:
				var cut := d.rng.randf_range(0.35, 0.65)
				var a := Rect2(inner.position, Vector2(inner.size.x * cut - 0.012, inner.size.y))
				var b := Rect2(inner.position + Vector2(inner.size.x * cut + 0.012, 0), Vector2(inner.size.x * (1.0 - cut) - 0.012, inner.size.y))
				_laid(d, a.get_center(), a.size, col)
				_laid(d, b.get_center(), b.size, col.darkened(0.08))
			else:
				_laid(d, inner.get_center(), inner.size, col)
		j += 1


static func stain(d: ChapelDress, at: Vector2, size: Vector2, col: String) -> void:
	for k in 3:
		var a := d.rng.randf() * TAU
		var c := at + Vector2(cos(a), sin(a)) * size.length() * 0.18
		d._ob(Vector3(c.x, LAID_Y + 0.003 + 0.0006 * k, c.y), Vector3(size.x * d.rng.randf_range(0.6, 1.0), LAID_H, size.y * d.rng.randf_range(0.6, 1.0)),
			Vector3(0, d.rng.randf() * TAU, 0), col)


static func _laid(d: ChapelDress, c: Vector2, size: Vector2, col: Color) -> void:
	d._ob(Vector3(c.x, LAID_Y, c.y), Vector3(size.x, LAID_H, size.y), Vector3.ZERO, "#" + col.to_html(false))


static func _hits(r: Rect2, skip: Array) -> bool:
	return skip.any(func(s: Rect2) -> bool: return s.intersects(r))


static func _worn(p: Vector2, walk: PackedVector2Array) -> float:
	var best := INF
	for k in walk.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, walk[k], walk[k + 1])))
	return clampf(1.0 - best / WORN_REACH, 0.0, 1.0)
