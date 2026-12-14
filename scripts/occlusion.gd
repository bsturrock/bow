class_name Occlusion
extends RefCounted

const FROM_Y := 0.6
const CUT := 0.35
const LOWER_T := 0.15
const DARK_T := 0.45
const EDGE := 0.35
const BEHIND := 2.5
const EDGE_KEEP := 0.9
const HOLD := 0.35
const SEEN_HOLD := 0.6
const ROOM_KEEP := 15.0
const SEE_Y := 1.4
const SAMPLE_STEP := 1.6
const LOS_BUDGET := 64
const TREE_LOOK := 14.0
const CROWN_REACH := 1.35
const SIGHT_CELL := 0.25
const TOP_SCALE := 20.0

var occ := {}
var rooms: Array = []
var trees: Array = []
var tree_fade := {}
var grid: WorldGrid
var dirty := false
var rays := 0
var _cursor := 0
var _pending: Array = []
var _clock := 0.0
var sight := PackedByteArray()
var sight_w := 0
var sight_h := 0
var sight_o := Vector2.ZERO
var face := Vector2(0, 1)
var cone_cos := -2.0
var near := 2.0
var opened := {}
var shut := {}
var present := func(work: Callable) -> void: work.call()
var _tree_xz := PackedVector2Array()
var _near := PackedInt32Array()
var _near_at := Vector2(1e9, 1e9)


func setup(occluders: Dictionary, trees_: Array, grid_: WorldGrid, tops := {}) -> Occlusion:
	grid = grid_
	trees = trees_
	for t: Array in trees:
		_tree_xz.append(Vector2(float(t[0]), float(t[1])))
	if grid:
		_build_sight()
	for id: String in occluders:
		var o: Dictionary = occluders[id]
		var h := float(o.h)
		var building: bool = o.kind == "building"
		var reach: float = (float(tops.get(id, h + 1.5)) if building else h + 1.0) + BEHIND
		occ[id] = { "kind": o.kind, "h": h, "reach": reach, "boxes": o.areas if building else merge_cells(o.areas),
			"lowered": 0.0, "want": false, "hold": 0.0 }
		for r: Array in o.rooms:
			rooms.append({ "occ": id, "rect": r, "top": h + 0.5, "dark": 1.0, "seen": false, "seen_at": -1e9,
				"samples": _samples(r), "visited": false })
	return self


func _build_sight() -> void:
	sight_o = grid.bounds.position
	sight_w = ceili(grid.bounds.size.x / SIGHT_CELL)
	sight_h = ceili(grid.bounds.size.y / SIGHT_CELL)
	sight.resize(sight_w * sight_h)
	sight.fill(0)
	for c: Dictionary in grid.cols:
		if c.noRay or float(c.h) <= SEE_Y or not (c.kind == "building" or (c.kind == "stone" and float(c.h) >= 2.0)):
			continue
		var ix0 := maxi(0, floori((float(c.x0) - sight_o.x) / SIGHT_CELL))
		var ix1 := mini(sight_w - 1, ceili((float(c.x1) - sight_o.x) / SIGHT_CELL) - 1)
		var iz0 := maxi(0, floori((float(c.z0) - sight_o.y) / SIGHT_CELL))
		var iz1 := mini(sight_h - 1, ceili((float(c.z1) - sight_o.y) / SIGHT_CELL) - 1)
		for iz in range(iz0, iz1 + 1):
			for ix in range(ix0, ix1 + 1):
				if c.type == "circle":
					var cx := sight_o.x + (ix + 0.5) * SIGHT_CELL - float(c.x)
					var cz := sight_o.y + (iz + 0.5) * SIGHT_CELL - float(c.z)
					if cx * cx + cz * cz > float(c.r) * float(c.r):
						continue
				sight[iz * sight_w + ix] = 1


func rebuild_sight() -> void:
	if grid:
		present.call(_build_sight)
	dirty = true


func clear_line(a: Vector2, b: Vector2) -> bool:
	var p := (a - sight_o) / SIGHT_CELL
	var q := (b - sight_o) / SIGHT_CELL
	var x := floori(p.x)
	var z := floori(p.y)
	var xe := floori(q.x)
	var ze := floori(q.y)
	var d := q - p
	var sx := 1 if d.x > 0.0 else -1
	var sz := 1 if d.y > 0.0 else -1
	var tdx := absf(1.0 / d.x) if absf(d.x) > 1e-9 else INF
	var tdz := absf(1.0 / d.y) if absf(d.y) > 1e-9 else INF
	var tmx := ((x + 1 - p.x) if d.x > 0.0 else (p.x - x)) * tdx if tdx != INF else INF
	var tmz := ((z + 1 - p.y) if d.y > 0.0 else (p.y - z)) * tdz if tdz != INF else INF
	var n := absi(xe - x) + absi(ze - z)
	for i in n:
		if tmx < tmz:
			x += sx
			tmx += tdx
		else:
			z += sz
			tmz += tdz
		if i == n - 1:
			break
		if x >= 0 and z >= 0 and x < sight_w and z < sight_h and sight[z * sight_w + x] != 0:
			return false
	return true


static func merge_cells(cells: Array) -> Array:
	var left := {}
	for c: Array in cells:
		left[Vector2(c[0], c[2])] = c
	var keys := left.keys()
	keys.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out: Array = []
	for k: Vector2 in keys:
		if not left.has(k):
			continue
		var c: Array = left[k]
		var w := float(c[1]) - float(c[0])
		var d := float(c[3]) - float(c[2])
		var x1 := float(c[1])
		while left.has(Vector2(x1, k.y)):
			x1 += w
		var z1 := float(c[3])
		while true:
			var row_ok := true
			var x := k.x
			while x < x1 - 0.01:
				if not left.has(Vector2(x, z1)):
					row_ok = false
					break
				x += w
			if not row_ok:
				break
			z1 += d
		var zz := k.y
		while zz < z1 - 0.01:
			var xx := k.x
			while xx < x1 - 0.01:
				left.erase(Vector2(xx, zz))
				xx += w
			zz += d
		out.append([k.x, x1, k.y, z1])
	return out


static func _samples(r: Array) -> PackedVector2Array:
	var w := float(r[1]) - float(r[0]) - 0.6
	var d := float(r[3]) - float(r[2]) - 0.6
	var nx := maxi(1, ceili(w / SAMPLE_STEP))
	var nz := maxi(1, ceili(d / SAMPLE_STEP))
	var out := PackedVector2Array()
	for i in nx:
		for j in nz:
			out.append(Vector2(float(r[0]) + 0.3 + w * (i + 0.5) / nx, float(r[2]) + 0.3 + d * (j + 0.5) / nz))
	return out


func _active(o: Dictionary) -> bool:
	return o.want or o.lowered > 0.0


func update(dt: float, hunter: Vector3, to_cam: Vector3) -> void:
	_clock += dt
	var p0 := Vector3(hunter.x, FROM_Y, hunter.z)
	for id: String in occ:
		var o: Dictionary = occ[id]
		if ray_crosses(p0, to_cam, o.reach, o.boxes, EDGE_KEEP if o.lowered > 0.0 else EDGE):
			o.hold = HOLD
		else:
			o.hold = maxf(0.0, o.hold - dt)
		o.want = o.hold > 0.0
		var was: float = o.lowered
		o.lowered = move_toward(was, 1.0 if o.want else 0.0, dt / LOWER_T)
		if (was > 0.0) != (o.lowered > 0.0):
			dirty = true
		if was <= 0.0 and o.lowered > 0.0:
			for r: Dictionary in rooms:
				if r.occ == id:
					r.seen = _inside(hunter, r.rect) or _clock - float(r.seen_at) < SEEN_HOLD
					r.seen_at = _clock if r.seen else -1e9
					r.dark = 0.0 if r.seen else 1.0
					if not r.seen and not _pending.has(r):
						_pending.append(r)
			_pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return _dist2(hunter, a.rect) < _dist2(hunter, b.rect))
	_look(hunter)
	for r: Dictionary in rooms:
		var o: Dictionary = occ[r.occ]
		if _inside(hunter, r.rect) and not r.visited:
			r.visited = true
			dirty = true
		if _inside(hunter, r.rect) and o.lowered > 0.0:
			r.seen = true
		if r.seen:
			r.seen_at = _clock
		var off := shut.has(r.occ)
		if o.lowered <= 0.0 and not off:
			continue
		var lit: bool = not off and _clock - float(r.seen_at) < SEEN_HOLD
		var d := move_toward(r.dark, 0.0 if lit else 1.0, dt / DARK_T)
		if d != r.dark:
			r.dark = d
			dirty = true
	_update_trees(dt, p0, to_cam)


func _look(hunter: Vector3) -> void:
	var n := rooms.size()
	var start := rays
	while not _pending.is_empty() and rays - start < LOS_BUDGET:
		var r: Dictionary = _pending.pop_front()
		if _active(occ[r.occ]):
			r.seen = _sees(hunter, r)
	for k in n:
		if rays - start >= LOS_BUDGET:
			break
		var r: Dictionary = rooms[_cursor]
		_cursor = (_cursor + 1) % n
		if _active(occ[r.occ]):
			r.seen = _sees(hunter, r)
		else:
			r.seen = false


static func _dist2(p: Vector3, rc: Array) -> float:
	return Vector2((float(rc[0]) + float(rc[1])) * 0.5 - p.x, (float(rc[2]) + float(rc[3])) * 0.5 - p.z).length_squared()


func _knows(r: Dictionary) -> bool:
	return not shut.has(r.occ) and (r.visited or opened.has(r.occ))


func shut_off(id: String, on: bool) -> void:
	if shut.has(id) == on:
		return
	if on:
		shut[id] = true
	else:
		shut.erase(id)
	dirty = true


func blacked_out(id: String) -> bool:
	return shut.has(id) and rooms.all(func(r: Dictionary) -> bool: return r.occ != id or r.dark >= 1.0)


func _hides(r: Dictionary) -> bool:
	return r.dark > 0.0 and (occ[r.occ].lowered > 0.0 or shut.has(r.occ))


func knows_at(p: Vector3) -> bool:
	for r: Dictionary in rooms:
		if _inside(p, r.rect):
			return _knows(r)
	return true


func in_occluder(p: Vector3, id: String) -> bool:
	for b: Array in occ[id].boxes:
		if _inside(p, b):
			return true
	return false


func sees_into(p: Vector2, hunter: Vector3) -> bool:
	var q := Vector3(p.x, 0, p.y)
	for r: Dictionary in rooms:
		if not _inside(q, r.rect):
			continue
		if not _knows(r) and not in_occluder(hunter, r.occ):
			return false
		if float(occ[r.occ].lowered) > 0.0 and float(r.dark) >= 0.5:
			return false
	return true


static func _rect_dist2(p: Vector3, rc: Array) -> float:
	var q := Vector2(clampf(p.x, float(rc[0]), float(rc[1])), clampf(p.z, float(rc[2]), float(rc[3])))
	return q.distance_squared_to(Vector2(p.x, p.z))


static func _inside(p: Vector3, rc: Array) -> bool:
	return p.x > float(rc[0]) and p.x < float(rc[1]) and p.z > float(rc[2]) and p.z < float(rc[3])


static func ray_crosses(p0: Vector3, to_cam: Vector3, h: float, boxes: Array, edge := EDGE) -> bool:
	if to_cam.y <= 0.0 or p0.y >= h:
		return false
	var p1 := p0 + to_cam * ((h - p0.y) / to_cam.y)
	for b: Array in boxes:
		if _seg_rect(Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), float(b[0]) - edge, float(b[1]) + edge,
				float(b[2]) - edge, float(b[3]) + edge):
			return true
	return false


static func _seg_rect(a: Vector2, b: Vector2, x0: float, x1: float, z0: float, z1: float) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for k in 2:
		var lo := x0 if k == 0 else z0
		var hi := x1 if k == 0 else z1
		var p := a.x if k == 0 else a.y
		var v := d.x if k == 0 else d.y
		if absf(v) < 1e-9:
			if p < lo or p > hi:
				return false
			continue
		var ta := (lo - p) / v
		var tb := (hi - p) / v
		if ta > tb:
			var tmp := ta
			ta = tb
			tb = tmp
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return false
	return true


func _sees(hunter: Vector3, r: Dictionary) -> bool:
	if _inside(hunter, r.rect) or grid == null:
		return true
	if not _knows(r) and not in_occluder(hunter, r.occ):
		return false
	var at := Vector2(hunter.x, hunter.z)
	var c := cone_cos
	if cone_cos > -1.0 and float(r.dark) < 0.5:
		c = cos(minf(PI, acos(cone_cos) + deg_to_rad(ROOM_KEEP)))
	for s: Vector2 in r.samples:
		if not Sight.in_view(at, face, s, c, near):
			continue
		rays += 1
		if clear_line(at, s):
			return true
	return false


func _update_trees(dt: float, p0: Vector3, to_cam: Vector3) -> void:
	var here := Vector2(p0.x, p0.z)
	if here.distance_squared_to(_near_at) > 4.0:
		_near_at = here
		_near.clear()
		for i in _tree_xz.size():
			if _tree_xz[i].distance_squared_to(here) < (TREE_LOOK + 2.0) * (TREE_LOOK + 2.0):
				_near.append(i)
	var check := _near.duplicate()
	for i: int in tree_fade:
		if not check.has(i):
			check.append(i)
	for i: int in check:
		var t: Array = trees[i]
		var dx := float(t[0]) - p0.x
		var dz := float(t[1]) - p0.z
		var want := false
		if dx * dx + dz * dz < TREE_LOOK * TREE_LOOK:
			var h := float(t[3])
			if h > p0.y and to_cam.y > 0.0:
				var p1 := p0 + to_cam * ((h - p0.y) / to_cam.y)
				var was_k: float = tree_fade.get(i, 0.0)
				var rad := float(t[2]) * (1.3 if was_k > 0.0 else 1.0)
				want = _seg_circle(Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(t[0], t[1]), rad)
		var was: float = tree_fade.get(i, 0.0)
		var k := move_toward(was, 1.0 if want else 0.0, dt / LOWER_T)
		if k != was:
			dirty = true
		if k > 0.0:
			tree_fade[i] = k
		else:
			tree_fade.erase(i)


static func _seg_circle(a: Vector2, b: Vector2, c: Vector2, r: float) -> bool:
	var d := b - a
	var l2 := d.length_squared()
	var t := clampf((c - a).dot(d) / l2, 0.0, 1.0) if l2 > 1e-9 else 0.0
	return (a + d * t).distance_squared_to(c) < r * r


func cut_for(id: String) -> float:
	var o: Dictionary = occ.get(id, {})
	if o.is_empty() or o.lowered <= 0.0:
		return 1000.0
	return CUT + (float(o.h) + 0.6 - CUT) * (1.0 - float(o.lowered))


func roof_off(id: String) -> bool:
	return occ.has(id) and _active(occ[id])


func dark_at(x: float, z: float) -> float:
	for r: Dictionary in rooms:
		if _hides(r) and _inside(Vector3(x, 0, z), r.rect):
			return r.dark
	return 0.0


func paint(img: Image, origin: Vector2, texel: float) -> void:
	img.fill(Color(0, 0, 0, 0))
	var bounds := Rect2i(0, 0, img.get_width(), img.get_height())
	for r: Dictionary in rooms:
		if not _hides(r):
			continue
		var rc: Array = r.rect
		var x0 := roundi((float(rc[0]) - origin.x) / texel)
		var x1 := roundi((float(rc[1]) - origin.x) / texel)
		var z0 := roundi((float(rc[2]) - origin.y) / texel)
		var z1 := roundi((float(rc[3]) - origin.y) / texel)
		var px := Rect2i(x0, z0, x1 - x0, z1 - z0).intersection(bounds)
		if px.has_area():
			img.fill_rect(px, Color(r.dark, r.top / TOP_SCALE, 0, 1.0 if r.visited and not shut.has(r.occ) else 0.0))
	for i: int in tree_fade:
		var t: Array = trees[i]
		var cx := (float(t[0]) - origin.x) / texel
		var cz := (float(t[1]) - origin.y) / texel
		var rr := float(t[2]) * CROWN_REACH / texel
		for row in range(floori(cz - rr), ceili(cz + rr)):
			var dz := row + 0.5 - cz
			if absf(dz) >= rr:
				continue
			var half := sqrt(rr * rr - dz * dz)
			var px := Rect2i(roundi(cx - half), row, maxi(1, roundi(2.0 * half)), 1).intersection(bounds)
			if px.has_area():
				img.fill_rect(px, Color(0, 0, float(tree_fade[i]), 0))
	dirty = false
