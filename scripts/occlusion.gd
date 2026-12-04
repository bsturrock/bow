class_name Occlusion
extends RefCounted
## Zomboid-style views into buildings (spec "Wall lowering and interior darkness"). Pure logic: Slice applies the
## results to the meshes and paints the shared dark map the shaders read.
##
## Lowering: a ray runs from the hunter's hips toward the camera. Any occluder (a building, or an indoor zone such as
## the church) whose footprint it crosses below the occluder's top is lowered: roof off, and the walls in front of him
## (camera side) sliced to 1 m; those behind him stay whole. It rises again once he's clear. Easing 0.15 s. Darkness:
## each room of a lowered occluder (a building's rooms, a zone's 4 m cells) that the hunter can't see into goes under
## a dark fog (BhMat). Sight lines run at chest height to points in the room; walls and high stone stop them,
## furniture doesn't, doors and windows let them through. Easing 0.25 s. Line of sight (spec
## line-of-sight-design): sight lines only count inside his cone of vision (`face`, `cone_cos`) or the ring
## round him (`near`), so a room behind him goes dark when he turns from its doorway. Outside, a building keeps its
## roof on: seeing in through a doorway or window doesn't open it (it did, and the church came open as he walked
## past its porch). A room he doesn't know (not been in, its building's door or gate not opened: `opened`) stays dark
## and shows none of the zombies in it. Veils: whole areas he hasn't reached (`veils`, `known`) are black, outdoors
## only while he's indoors or under, so the next section is blind till he gets there or opens the way. Trees: canopies the ray passes through (between him and the camera) dither out to 30%.

const FROM_Y := 0.6             # the ray leaves from his hips, so a wall he stands behind always drops
const CUT := 0.35               # lowered walls in front of him drop to ankle height (the shader keeps those behind); door frames stay up, so doorways read
const LOWER_T := 0.15
const DARK_T := 0.45             # s for a room to fog over, or clear (any quicker and it blinked as the cone swept it)
const EDGE := 0.35              # walls stand on a footprint's edge: count this far past it
const BEHIND := 2.5             # the ray test reaches this far above the roof: a building drops while he's anywhere close behind it (about 8 m), not only once it hides him, so the doors on its far side show
const EDGE_KEEP := 0.9          # once lowered, it takes this far clear to rise (no flicker along a wall)
const HOLD := 0.35              # and it stays down at least this long after the last cross
const SEEN_HOLD := 0.6          # a room lost from sight waits this long before going dark
const ROOM_KEEP := 15.0         # degrees past the cone's edge a lit room stays seen (a room seen through a window blinked lit and black as the cone swept)
const SEE_Y := 1.4              # sight lines: above window sills, below door heads
const SAMPLE_STEP := 1.6
const LOS_BUDGET := 64          # sight lines per frame: rooms just opened first (nearest first), then round-robin
const TREE_LOOK := 14.0         # trees this close (m) are tested
const SIGHT_CELL := 0.25        # sight lines walk a grid of what blocks the eye at SEE_Y
const TOP_SCALE := 20.0         # dark map: G = room top / TOP_SCALE

var occ := {}                   # id -> { kind, h, reach, boxes: [rect...], lowered (0..1), want }
var rooms: Array = []           # { occ, rect [x0,x1,z0,z1], top, dark (0..1), seen, samples }
var trees: Array = []           # [x, z, r, h]
var tree_fade := {}             # tree index -> 0..1
var grid: WorldGrid
var dirty := false              # the dark map needs repainting
var rays := 0                   # sight lines cast (for tests and the perf readout)
var _cursor := 0
var _pending: Array = []        # rooms of just-opened occluders, not looked into yet
var _clock := 0.0
var sight := PackedByteArray()  # 1: a wall at eye height (building walls, stone 2 m and up)
var sight_w := 0
var sight_h := 0
var sight_o := Vector2.ZERO
var face := Vector2(0, 1)       # where he faces (unit, x z): his cone of vision (Sight)
var cone_cos := -2.0            # cosine of its half angle; -2: he sees all round
var near := 2.0                 # m round him seen whatever way he faces
var opened := {}                # occluder id -> true: its door or gate has been opened (Game)
var veils: Array = []           # { area, rects [[x0, x1, z0, z1]...], top, dark (0..1) }: whole areas, black till known
var known := {}                 # area -> true: he's been there, or a way into it has been opened (Game)
var here_outdoor := true        # whether he stands outdoors (out in the open, nothing's veiled: he sees over fences)
var veils_on := true            # (debug)
var _tree_xz := PackedVector2Array()
var _near := PackedInt32Array() # trees within reach of the last refresh point
var _near_at := Vector2(1e9, 1e9)


## occluders: meta.occluders; trees_: meta.trees; grid_: for sight lines (null: every room is seen);
## tops: id -> highest point of its meshes (a building's roof ridge), how high the ray test reaches.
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


## Rasterise what stops the eye into `sight` (cells a blocker overlaps at all, so no line slips
## through a thin wall): the same colliders WorldGrid.wall_between stops at, far cheaper to walk.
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


## The walls changed (a door opened): redo what stops the eye, and repaint.
func rebuild_sight() -> void:
	if grid:
		_build_sight()
	dirty = true


## Nothing that stops the eye between a and b (their own cells don't count: he stands by walls,
## and sample points sit close to them).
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
			break  # b's own cell
		if x >= 0 and z >= 0 and x < sight_w and z < sight_h and sight[z * sight_w + x] != 0:
			return false
	return true


## Grid cells (zone squares) into as few rectangles as a greedy sweep finds (for the ray test).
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


## Where sight lines aim in a room: a grid of points kept off the walls.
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


## to_cam: unit vector from the scene toward the camera.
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
			# opening up: rooms start black (but his own) and light up as sight lines reach them,
			# nearest first, while the walls come down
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
		if o.lowered <= 0.0:
			continue
		var lit: bool = _clock - float(r.seen_at) < SEEN_HOLD
		var d := move_toward(r.dark, 0.0 if lit else 1.0, dt / DARK_T)
		if d != r.dark:
			r.dark = d
			dirty = true
	_update_trees(dt, p0, to_cam)
	for v: Dictionary in veils:
		var d := move_toward(float(v.dark), 1.0 if _veiled(v) else 0.0, dt / DARK_T)
		if d != float(v.dark):
			v.dark = d
			dirty = true


## A section he hasn't reached: blind while he's indoors or under (out in the open he sees over the fences, and
## buildings keep their roofs on).
func _veiled(v: Dictionary) -> bool:
	return veils_on and not here_outdoor and not known.has(v.area)


## The veil over p ({} if none).
func _veil_at(p: Vector3) -> Dictionary:
	for v: Dictionary in veils:
		for rc: Array in v.rects:
			if _inside(p, rc):
				return v
	return {}


## Re-check sight into the rooms of open occluders, a few rooms a frame, round-robin. The rest aren't seen.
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


## A room he's been in, or whose building's way in has been opened.
func _knows(r: Dictionary) -> bool:
	return r.visited or opened.has(r.occ)


## Whether he knows the room p is in (been in it, or its building opened): what's in one he doesn't shows
## nothing. True outside every room.
func knows_at(p: Vector3) -> bool:
	var v := _veil_at(p)
	if not v.is_empty() and _veiled(v):
		return false
	for r: Dictionary in rooms:
		if _inside(p, r.rect):
			return _knows(r)
	return true


## Whether p stands in occluder `id`'s footprint.
func in_occluder(p: Vector3, id: String) -> bool:
	for b: Array in occ[id].boxes:
		if _inside(p, b):
			return true
	return false


## Whether the hunter can see what's at p (a zombie) as far as rooms go: not if p is in a room he doesn't
## know and he's outside its building, nor in a room drawn dark, one he can't see into now.
func sees_into(p: Vector2, hunter: Vector3) -> bool:
	var q := Vector3(p.x, 0, p.y)
	var v := _veil_at(q)
	if not v.is_empty() and float(v.dark) >= 0.5:
		return false
	for r: Dictionary in rooms:
		if not _inside(q, r.rect):
			continue
		if not _knows(r) and not in_occluder(hunter, r.occ):
			return false
		if float(occ[r.occ].lowered) > 0.0 and float(r.dark) >= 0.5:
			return false
	return true


## Squared distance from p to a room's rect (0 inside).
static func _rect_dist2(p: Vector3, rc: Array) -> float:
	var q := Vector2(clampf(p.x, float(rc[0]), float(rc[1])), clampf(p.z, float(rc[2]), float(rc[3])))
	return q.distance_squared_to(Vector2(p.x, p.z))


static func _inside(p: Vector3, rc: Array) -> bool:
	return p.x > float(rc[0]) and p.x < float(rc[1]) and p.z > float(rc[2]) and p.z < float(rc[3])


## Does the segment from p0 toward the camera, up to height h, cross any of `boxes` (grown by `edge`)?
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
		return false   # a room he doesn't know can't be seen into from outside
	var at := Vector2(hunter.x, hunter.z)
	var c := cone_cos
	if cone_cos > -1.0 and float(r.dark) < 0.5:
		c = cos(minf(PI, acos(cone_cos) + deg_to_rad(ROOM_KEEP)))   # lit: it takes more to lose it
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
		# who's near, refreshed every 2 m he moves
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
				var rad := float(t[2]) * (1.3 if was_k > 0.0 else 1.0)   # wider to stop than to start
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


## Cut height for an occluder's meshes (1000: whole).
func cut_for(id: String) -> float:
	var o: Dictionary = occ.get(id, {})
	if o.is_empty() or o.lowered <= 0.0:
		return 1000.0
	return CUT + (float(o.h) + 0.6 - CUT) * (1.0 - float(o.lowered))


## Whether an occluder's roof should be off.
func roof_off(id: String) -> bool:
	return occ.has(id) and _active(occ[id])


## How dark a point is (0 lit.. 1 black), as the shaders will see it.
func dark_at(x: float, z: float) -> float:
	var v := _veil_at(Vector3(x, 0, z))
	if not v.is_empty() and float(v.dark) > 0.0:
		return float(v.dark)
	for r: Dictionary in rooms:
		if occ[r.occ].lowered > 0.0 and _inside(Vector3(x, 0, z), r.rect):
			return r.dark
	return 0.0


## Paint the dark map: R darkness, G room top / TOP_SCALE and A whether he's been in it (only then does
## its fog show what's there) over each open room; B how faded the tree canopy over a texel is. `img`
## is RGBA8, texel `texel` m, its (0, 0) corner at world `origin`.
func paint(img: Image, origin: Vector2, texel: float) -> void:
	img.fill(Color(0, 0, 0, 0))
	var bounds := Rect2i(0, 0, img.get_width(), img.get_height())
	for r: Dictionary in rooms:
		if r.dark <= 0.0 or occ[r.occ].lowered <= 0.0:
			continue
		var rc: Array = r.rect
		var x0 := roundi((float(rc[0]) - origin.x) / texel)
		var x1 := roundi((float(rc[1]) - origin.x) / texel)
		var z0 := roundi((float(rc[2]) - origin.y) / texel)
		var z1 := roundi((float(rc[3]) - origin.y) / texel)
		var px := Rect2i(x0, z0, x1 - x0, z1 - z0).intersection(bounds)
		if px.has_area():
			img.fill_rect(px, Color(r.dark, r.top / TOP_SCALE, 0, 1.0 if r.visited else 0.0))
	for i: int in tree_fade:
		var t: Array = trees[i]
		var cx := (float(t[0]) - origin.x) / texel
		var cz := (float(t[1]) - origin.y) / texel
		var rr := float(t[2]) / texel
		for row in range(floori(cz - rr), ceili(cz + rr)):
			var dz := row + 0.5 - cz
			if absf(dz) >= rr:
				continue
			var half := sqrt(rr * rr - dz * dz)
			var px := Rect2i(roundi(cx - half), row, maxi(1, roundi(2.0 * half)), 1).intersection(bounds)
			if px.has_area():
				img.fill_rect(px, Color(0, 0, float(tree_fade[i]), 0))
	for v: Dictionary in veils:   # over the rooms and the trees: what's under a veil shows nothing
		if float(v.dark) <= 0.0:
			continue
		for rc: Array in v.rects:
			var x0 := roundi((float(rc[0]) - origin.x) / texel)
			var x1 := roundi((float(rc[1]) - origin.x) / texel)
			var z0 := roundi((float(rc[2]) - origin.y) / texel)
			var z1 := roundi((float(rc[3]) - origin.y) / texel)
			var px := Rect2i(x0, z0, x1 - x0, z1 - z0).intersection(bounds)
			if px.has_area():
				img.fill_rect(px, Color(float(v.dark), float(v.top) / TOP_SCALE, 0, 0.5))   # A 0.5: a veil (BhMat: near black)
	dirty = false
