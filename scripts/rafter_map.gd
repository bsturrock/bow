class_name RafterMap
extends RefCounted

const LAKE := ["~", "="]
const MARGIN := 7.0
const SHORE_STEP := 2.0
const BOARD_ASPECT := 1.7
const WOOD := Color("#4e3b28")
const WOOD_DARK := Color("#3a2b1c")
const GRAIN := Color(0.16, 0.1, 0.05, 0.35)
const CUT := Color("#c9ac7c")
const CUT_SHADOW := Color(0.08, 0.05, 0.02, 0.8)
const KNOT := Color(0.2, 0.13, 0.07, 0.7)
const NOTCH_GAP := 0.011
const NOTCH_LEN := 0.028
const TALLY := 5
const LAMP_SIZE := 0.026
const LANDMARKS := { "hostel": "house", "M": "mill", "C": "chapel", "I": "inn" }


static func plan(mb: MapBuilder, lamps: Array, hook: Vector3) -> Dictionary:
	var l := mb.layout
	var houses: Array = []
	for d: Dictionary in l.data.get("dressing", []):
		if String(d.kind) == "ruin" and LANDMARKS.has(String(d.get("name", ""))):
			var r := MapBuilder._floats(d.rect)
			houses.append({ "kind": LANDMARKS[String(d.name)], "rect": Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]) })
	for key: String in LANDMARKS:
		if l.buildings.has(key) and not bool(l.buildings[key].get("under", false)):
			var b: Dictionary = l.buildings[key]
			houses.append({ "kind": LANDMARKS[key], "rect": Rect2(MapLayout._v2(b.at), MapLayout._v2(b.size)) })
	var wells: Array = []
	for d: Dictionary in l.data.get("dressing", []):
		if String(d.kind) == "well":
			wells.append([Vector2(float(d.at[0]), float(d.at[1])), float(d.r)])
	var marks: Array = lamps.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z))
	var frame := Rect2(marks[0], Vector2.ZERO) if not marks.is_empty() else Rect2()
	for m: Vector2 in marks:
		frame = frame.expand(m)
	for h: Dictionary in houses:
		frame = frame.merge(h.rect)
	frame = frame.grow(MARGIN)
	var route: Array = l.data.get("route", [])
	var paths: Array = []
	for i in range(route.size() - 1):
		var a := Vector2(float(route[i][0]), float(route[i][1]))
		var b := Vector2(float(route[i + 1][0]), float(route[i + 1][1]))
		var area := l.area_at((a.x + b.x) / 2.0, (a.y + b.y) / 2.0)
		if area != "" and String(l.areas[area].kind) == "outdoor":
			paths.append([a, b])
	var shore := PackedVector2Array()
	var x := frame.position.x
	while x <= frame.end.x:
		var z := frame.position.y
		while z < frame.end.y and LAKE.has(l.tile_at(x, z)):
			z += 1.0
		if z > frame.position.y + 1.0 and z < frame.end.y:
			shore.append(Vector2(x, z))
		x += SHORE_STEP
	return { "frame": frame, "houses": houses, "wells": wells, "paths": paths, "shore": _smooth(shore), "lamps": marks,
		"hook": Vector2(hook.x, hook.z) if hook != Vector3.INF else Vector2.INF, "seed": marks.size() * 31 + 7 }


static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		out.append((a + pts[i] * 2.0 + b) / 4.0)
	return out


static func board(rect: Rect2) -> Rect2:
	var s := minf(rect.size.y, rect.size.x / BOARD_ASPECT)
	return Rect2(rect.position + (rect.size - Vector2(BOARD_ASPECT, 1.0) * s) * 0.5, Vector2(BOARD_ASPECT, 1.0) * s)


static func to_board(p: Dictionary, rect: Rect2, w: Vector2) -> Vector2:
	var bd := board(rect)
	var f: Rect2 = p.frame
	var s := minf(bd.size.x * 0.9 / f.size.x, bd.size.y * 0.86 / f.size.y)
	var o := bd.get_center() - f.get_center() * s
	return o + w * s


static func marks(p: Dictionary, rect: Rect2) -> Array:
	var out: Array = []
	for i in (p.lamps as Array).size():
		out.append({ "at": to_board(p, rect, p.lamps[i]), "notches": i + 1 })
	return out


static func draw(ci: CanvasItem, rect: Rect2, p: Dictionary) -> void:
	var bd := board(rect)
	var u := bd.size.y
	if u < 120.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed)
	ci.draw_rect(bd.grow(8), Color(0, 0, 0, 0.6))
	ci.draw_rect(bd, WOOD)
	for k in 60:
		var y := bd.position.y + rng.randf() * u
		var wob := rng.randf_range(-0.01, 0.01) * u
		var pts := PackedVector2Array()
		for j in 13:
			var x := bd.position.x + bd.size.x * j / 12.0
			pts.append(Vector2(x, y + wob * sin(j * 0.9 + k)))
		ci.draw_polyline(pts, GRAIN, rng.randf_range(0.6, 1.8))
	for k in 3:
		var c := bd.position + Vector2(rng.randf_range(0.05, 0.95) * bd.size.x, rng.randf_range(0.1, 0.9) * u)
		ci.draw_circle(c, u * 0.018, KNOT)
		ci.draw_arc(c, u * 0.03, 0, TAU, 24, GRAIN, 1.5)
	ci.draw_rect(Rect2(bd.position, Vector2(bd.size.x, u * 0.04)), WOOD_DARK)
	ci.draw_rect(Rect2(bd.position + Vector2(0, u * 0.96), Vector2(bd.size.x, u * 0.04)), WOOD_DARK)
	var at := func(w: Vector2) -> Vector2: return to_board(p, rect, w)
	var shore: PackedVector2Array = p.shore
	var line := PackedVector2Array()
	for q: Vector2 in shore:
		line.append(at.call(q))
	_cut(ci, rng, line, u * 0.004)
	for k in range(0, shore.size() - 1, 3):
		var q: Vector2 = at.call(shore[k]) + Vector2(0, -u * 0.035)
		_cut(ci, rng, PackedVector2Array([q, q + Vector2(u * 0.02, -u * 0.006), q + Vector2(u * 0.04, 0)]), u * 0.0025)
	for s: Array in p.paths:
		_dashed(ci, rng, at.call(s[0]), at.call(s[1]), u)
	for h: Dictionary in p.houses:
		_house(ci, rng, h, at, u)
	for wl: Array in p.wells:
		var c: Vector2 = at.call(wl[0])
		_ring(ci, rng, c, maxf(float(wl[1]) * (at.call(wl[0] + Vector2(1, 0)) - c).x, u * 0.012))
	if p.hook != Vector2.INF:
		_hook(ci, rng, at.call(p.hook), u)
	for m: Dictionary in marks(p, rect):
		_lamp(ci, rng, m.at, int(m.notches), u)
	_initials(ci, rng, bd.position + Vector2(bd.size.x - u * 0.2, u * 0.86), u * 0.07)


static func _cut(ci: CanvasItem, rng: RandomNumberGenerator, pts: PackedVector2Array, w: float) -> void:
	if pts.size() < 2:
		return
	var rough := PackedVector2Array()
	for q: Vector2 in pts:
		rough.append(q + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)))
	var shade := PackedVector2Array()
	for q: Vector2 in rough:
		shade.append(q + Vector2(1.2, 1.4))
	ci.draw_polyline(shade, CUT_SHADOW, w + 1.5)
	ci.draw_polyline(rough, CUT, w)


static func _dashed(ci: CanvasItem, rng: RandomNumberGenerator, a: Vector2, b: Vector2, u: float) -> void:
	var n := maxi(1, int(a.distance_to(b) / (u * 0.03)))
	for k in n:
		if k % 2 == 1:
			continue
		_cut(ci, rng, PackedVector2Array([a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n)]), u * 0.003)


static func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])


static func _house(ci: CanvasItem, rng: RandomNumberGenerator, h: Dictionary, at: Callable, u: float) -> void:
	var r: Rect2 = h.rect
	var a: Vector2 = at.call(r.position)
	var b: Vector2 = at.call(r.end)
	var box := Rect2(a, b - a)
	var w := u * 0.004
	_cut(ci, rng, _box(box), w)
	match String(h.kind):
		"chapel":
			var c := Vector2(box.get_center().x, box.position.y)
			_cut(ci, rng, PackedVector2Array([c, c - Vector2(0, u * 0.07)]), w)
			_cut(ci, rng, PackedVector2Array([c - Vector2(u * 0.022, u * 0.05), c + Vector2(u * 0.022, -u * 0.05)]), w)
		"mill":
			var c := Vector2(box.position.x, box.get_center().y)
			_ring(ci, rng, c, u * 0.035)
			for k in 4:
				var d := Vector2.from_angle(PI * k / 4.0) * u * 0.035
				_cut(ci, rng, PackedVector2Array([c - d, c + d]), w * 0.8)
		"inn", "house":
			_cut(ci, rng, PackedVector2Array([box.position, Vector2(box.get_center().x, box.position.y - box.size.y * 0.35),
				Vector2(box.end.x, box.position.y)]), w)


static func _ring(ci: CanvasItem, rng: RandomNumberGenerator, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for k in 17:
		pts.append(c + Vector2.from_angle(TAU * k / 16.0) * r)
	_cut(ci, rng, pts, maxf(1.5, r * 0.12))


static func _hook(ci: CanvasItem, rng: RandomNumberGenerator, c: Vector2, u: float) -> void:
	var s := u * 0.03
	var pts := PackedVector2Array([c + Vector2(0, -s * 1.6), c + Vector2(0, s * 0.4)])
	for k in 7:
		pts.append(c + Vector2(-s * 0.45, s * 0.4) + Vector2.from_angle(PI * k / 6.0) * s * 0.45)
	_cut(ci, rng, pts, u * 0.005)


static func _lamp(ci: CanvasItem, rng: RandomNumberGenerator, c: Vector2, n: int, u: float) -> void:
	var s := u * LAMP_SIZE
	var w := u * 0.0045
	_cut(ci, rng, PackedVector2Array([c + Vector2(0, s), c - Vector2(0, s * 0.6)]), w)
	_cut(ci, rng, PackedVector2Array([c - Vector2(0, s * 0.6), c - Vector2(-s * 0.55, s * 0.6)]), w)
	var head := c + Vector2(s * 0.55, -s * 0.35)
	_cut(ci, rng, PackedVector2Array([head + Vector2(0, -s * 0.25), head + Vector2(s * 0.3, s * 0.05), head + Vector2(0, s * 0.35),
		head + Vector2(-s * 0.3, s * 0.05), head + Vector2(0, -s * 0.25)]), w * 0.8)
	var x0 := c + Vector2(s * 1.4, -u * NOTCH_LEN * 0.5)
	var slot := 0
	for k in n:
		var group := k / TALLY
		var x := x0 + Vector2((slot + group * 1.2) * u * NOTCH_GAP, 0)
		if (k + 1) % TALLY == 0:
			var a := x0 + Vector2((slot - TALLY + 1 + group * 1.2 - 0.6) * u * NOTCH_GAP, u * NOTCH_LEN * 0.8)
			_cut(ci, rng, PackedVector2Array([a, a + Vector2((TALLY - 0.8) * u * NOTCH_GAP, -u * NOTCH_LEN * 0.6)]), w)
			continue
		_cut(ci, rng, PackedVector2Array([x, x + Vector2(rng.randf_range(-0.8, 0.8), u * NOTCH_LEN)]), w)
		slot += 1


static func _initials(ci: CanvasItem, rng: RandomNumberGenerator, o: Vector2, h: float) -> void:
	var w := h * 0.09
	var strokes := [
		[Vector2(0, 0), Vector2(0.6, 0)], [Vector2(0.3, 0), Vector2(0.3, 1)],
		[Vector2(0.78, 0.95), Vector2(0.82, 1.0)],
		[Vector2(1.05, 0), Vector2(1.25, 1), Vector2(1.45, 0.35), Vector2(1.65, 1), Vector2(1.85, 0)],
		[Vector2(2.05, 0.95), Vector2(2.09, 1.0)],
	]
	for s: Array in strokes:
		var pts := PackedVector2Array()
		for q: Vector2 in s:
			pts.append(o + q * h)
		_cut(ci, rng, pts, w)
