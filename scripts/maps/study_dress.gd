class_name StudyDress
extends ChapelDress
## Anselm's rooms over the chapel (user, 2026-12-07: "Anselms study should be larger, and we need an environmental
## puzzle to get the key"): built off the map like the inn's upper floor, up the stair in the Lady chapel (the map's
## `loft`; Upstairs walks it). The stairhead (north-east, the stair coming up along its north wall), his cell (a cot,
## a scourge on a nail), his library, and the study: 11 x 13, the biggest room.
##
## The key's in his safe (Safe): iron, against the study's south wall, three dials on its door. The combination is
## on his chart of the mere, spread on the chart table in the middle of the room (E: the chart, LakeChart): three
## soundings circled in red ink round the place the ship was raised, read west to east (user, 2026-12-07: "three
## depth integers in order left to right is the combination"). Different every game. His notes on the writing desk
## point at it. Here: the pieces and colliders, and where the safe and the chart are (`quest.safe`); the safe's
## door and dials are Safe's. Coordinates are the building's own (x east, z south).

const STUDY := Rect2(0, 0, 11, 13)
const SAFE := Rect2(8.95, 11.95, 1.1, 0.85)   # against the south wall, its door north
const SAFE_H := 1.25
const CHART := Rect2(3.6, 5.2, 2.6, 1.6)      # the chart table, in the middle of the rug
const WOOD_LIGHT := "#5a4030"
const BRASS := "#b8943a"
const BOOKS := ["#5a1e18", "#2a3a5a", "#3a4a2a", "#5a4a2a", "#2a2a2e"]


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := StudyDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 4401
	d._study()
	d._safe()
	d._chart_table()
	d._stairhead()
	d._cell()
	d._library()
	var rr := func(r: Rect2) -> Array: return [o_.x + r.position.x, o_.y + r.position.y, o_.x + r.end.x, o_.y + r.end.y]
	mb_.quest.safe = {
		"at": Vector3(o_.x + SAFE.get_center().x, 0, o_.y + SAFE.position.y), "rect": rr.call(SAFE), "size": SAFE.size, "h": SAFE_H,
		"chart": { "at": Vector3(o_.x + CHART.get_center().x, 0, o_.y + CHART.get_center().y), "rect": rr.call(CHART) },
	}


## The study: shelves along the north wall either side of its first window, his writing desk and notes (a
## journal), the specimen cabinet, a work table, an orrery of the lake's sky, a reading chair, the lake's old map on
## the south wall, his drawings of the Visitors pinned on the west, a rug down the middle.
func _study() -> void:
	_box(2.4, 3.6, 8.6, 9.0, 0.012, "#4a1a1a", 0.0, "inlay")   # the rug, its border
	_box(2.6, 3.8, 8.4, 8.8, 0.004, "#5a2420", 0.012, "inlay")
	for span: Array in [[0.3, 2.4], [3.6, 8.8]]:
		_shelves(float(span[0]), float(span[1]), 0.15, 0.55)
	mb._desk(g, { "rect": R(1.0, 10.2, 2.8, 10.9), "line": "notes_study" })
	# the specimen cabinet: glass-fronted, jars of the lake's things in it
	var cab := Rect2(5.3, 11.9, 1.4, 0.6)
	_box(cab.position.x, cab.position.y, cab.end.x, cab.end.y, 2.0, WOOD_DARK)
	_box(cab.position.x + 0.08, cab.position.y - 0.01, cab.end.x - 0.08, cab.position.y + 0.02, 1.7, "#3f6a64", 0.15)
	for k in 6:
		_round(cab.position.x + 0.3 + (k % 3) * 0.4, cab.position.y + 0.2, 0.1, 0.28, ["#3f6a64", "#4a5a3a", "#6a4a5a"][k % 3], 0.5 + 0.6 * floorf(k / 3.0))
	_collide(cab.position.x, cab.position.y, cab.end.x, cab.end.y, 2.0)
	# the work table by the west wall: jars, a dissecting board, one of their hands in spirits
	_box(0.6, 2.2, 1.5, 4.4, 0.06, WOOD_LIGHT, 0.82)
	for x: float in [0.7, 1.4]:
		for z: float in [2.3, 4.3]:
			_box(x - 0.04, z - 0.04, x + 0.04, z + 0.04, 0.82, WOOD_DARK)
	_collide(0.6, 2.2, 1.5, 4.4, 0.9)
	_ob(Vector3(1.05, 0.9, 2.8), Vector3(0.4, 0.03, 0.6), Vector3(0, 0.2, 0), "#6a5236")
	_round(1.05, 3.6, 0.11, 0.3, "#5a8a80", 0.88)
	_ob(Vector3(1.05, 1.02, 3.6), Vector3(0.05, 0.16, 0.03), Vector3(0, 0, 0.3), "#8a8a90")   # the long fingers, too many joints
	_round(1.2, 4.1, 0.07, 0.18, "#3f6a64", 0.88)
	# the orrery: brass rings round a dark ball, on a stand
	_round(8.6, 3.0, 0.25, 0.08, "#2e2016")
	_round(8.6, 3.0, 0.04, 0.85, BRASS, 0.08)
	_round(8.6, 3.0, 0.18, 0.36, "#1c2a30", 0.9)
	for k in 3:
		_ob(Vector3(8.6, 1.08, 3.0), Vector3(0.62, 0.02, 0.62), Vector3(0.4 * (k - 1), 0.6 * k, 0.3), BRASS)
	mb.circle(o.x + 8.6, o.y + 3.0, 0.35, 1.3, "prop", { "surface": "wood" })
	# a reading chair and a candle stand
	_box(7.9, 8.6, 8.7, 9.4, 0.42, "#4a2a22")
	_box(7.9, 9.3, 8.7, 9.45, 1.0, "#4a2a22")
	_collide(7.9, 8.6, 8.7, 9.45, 1.0)
	_round(7.5, 8.4, 0.05, 1.1, "#2a2b2f")
	_candle(7.5, 8.4, 1.1, 0.04, 0.14, true)
	# the lake's old map on the south wall, the ship marked on it
	var mx := 3.0
	var mz := 12.83
	_ob(Vector3(mx, 1.7, mz), Vector3(1.4, 1.0, 0.02), Vector3.ZERO, "#d8ccae")
	for k in 6:
		_ob(Vector3(mx + rng.randf_range(-0.35, 0.35), 1.75 + rng.randf_range(-0.2, 0.2), mz - 0.012), Vector3(rng.randf_range(0.25, 0.45), rng.randf_range(0.15, 0.3), 0.004), Vector3(0, 0, rng.randf()), "#4a7a80")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(mx + 0.05, 1.72, mz - 0.016), Vector3(0.18, 0.03, 0.004), Vector3(0, 0, s * 0.785), "#a0201a")
	# his drawings of them, pinned on the west wall: tall grey figures, too many joints
	for k in 3:
		var pz := 6.4 + k * 0.6
		_ob(Vector3(0.17, 1.4, pz), Vector3(0.02, 0.55, 0.42), Vector3.ZERO, "#e0d6bc")
		_ob(Vector3(0.185, 1.41, pz), Vector3(0.004, 0.38, 0.06), Vector3.ZERO, "#6a6a70")
		_ob(Vector3(0.185, 1.58, pz), Vector3(0.004, 0.09, 0.08), Vector3.ZERO, "#6a6a70")
		for s: float in [-1.0, 1.0]:
			_ob(Vector3(0.185, 1.35, pz + s * 0.07), Vector3(0.004, 0.3, 0.015), Vector3(s * 0.3, 0, 0), "#6a6a70")
	_light(5.5, 2.5, 6.5, "bfd0e0", 2.2, 10.0)
	_light(1.9, 1.4, 10.4, "ffc070", 1.2, 4.0)


## His safe: a squat iron box on a plinth against the south wall, riveted, gilt lines round its door (Safe hangs
## the door and its three dials on the front).
func _safe() -> void:
	var r := SAFE
	_box(r.position.x - 0.05, r.position.y - 0.05, r.end.x + 0.05, r.end.y, 0.12, "#2e2016")   # its plinth
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y + 0.08   # (its door's Study's, in front of this)
	var z1 := r.end.y
	_box(x0, z0, x1, z1, 0.1, "#2a2c30", 0.12)                     # its floor
	_box(x0, z0, x0 + 0.08, z1, SAFE_H - 0.12, "#2a2c30", 0.12)     # its sides
	_box(x1 - 0.08, z0, x1, z1, SAFE_H - 0.12, "#2a2c30", 0.12)
	_box(x0 + 0.08, z1 - 0.08, x1 - 0.08, z1, SAFE_H - 0.3, "#1e2024", 0.22)   # its back, dark inside (between floor and top)
	_box(x0, z0, x1, z1, 0.08, "#2a2c30", SAFE_H - 0.08)            # its top
	_box(x0 + 0.08, z0 + 0.04, x1 - 0.08, z1 - 0.08, 0.04, "#3a2a1c", 0.5)      # a shelf inside, the Bible on it (Lab)
	_box(x0 - 0.02, r.position.y + 0.06, x1 + 0.02, z1, 0.06, "#34373e", SAFE_H)   # its cap
	for x: float in [r.position.x + 0.05, r.end.x - 0.05]:
		for y: float in [0.25, SAFE_H - 0.12]:
			_ob(Vector3(x, y, r.position.y + 0.075), Vector3(0.04, 0.04, 0.02), Vector3.ZERO, "#4a4c52")
	_collide(r.position.x - 0.05, r.position.y - 0.02, r.end.x + 0.05, r.end.y, SAFE_H)
	_candle(r.end.x + 0.3, r.position.y + 0.3, 0.0, 0.045, 0.2, true)


## The chart table: broad, on turned legs, his chart of the mere spread on it, held flat by a candlestick, an
## inkwell and two stones; dividers and a ruler lying on it.
func _chart_table() -> void:
	var r := CHART
	_box(r.position.x, r.position.y, r.end.x, r.end.y, 0.07, WOOD_LIGHT, 0.86)
	for x: float in [r.position.x + 0.12, r.end.x - 0.12]:
		for z: float in [r.position.y + 0.12, r.end.y - 0.12]:
			_round(x, z, 0.06, 0.86, WOOD_DARK)
	_box(r.position.x + 0.2, r.position.y + 0.15, r.end.x - 0.2, r.end.y - 0.15, 0.006, "#e2d4b0", 0.93)   # the chart
	_box(r.position.x + 0.5, r.position.y + 0.4, r.end.x - 0.5, r.end.y - 0.35, 0.002, "#b8c8c0", 0.936)   # its mere
	_box(r.position.x + 0.7, r.position.y + 0.55, r.end.x - 0.7, r.end.y - 0.5, 0.002, "#a8bcb4", 0.938)
	_ob(Vector3(r.get_center().x + 0.1, 0.941, r.get_center().y), Vector3(0.12, 0.002, 0.12), Vector3(0, 0.6, 0), "#a0201a")   # a red ring
	_round(r.position.x + 0.32, r.position.y + 0.27, 0.07, 0.1, "#5a5650", 0.93)   # stones and an inkwell on its corners
	_round(r.end.x - 0.32, r.end.y - 0.27, 0.06, 0.09, "#4a4640", 0.93)
	_round(r.end.x - 0.3, r.position.y + 0.28, 0.04, 0.06, "#1c1e24", 0.93)
	_round(r.position.x + 0.3, r.end.y - 0.3, 0.05, 0.3, BRASS, 0.93)
	_candle(r.position.x + 0.3, r.end.y - 0.3, 1.23, 0.04, 0.12, true)
	_ob(Vector3(r.get_center().x - 0.4, 0.945, r.get_center().y + 0.35), Vector3(0.5, 0.01, 0.04), Vector3(0, 0.3, 0), "#c8b888")   # a ruler
	for s: float in [-1.0, 1.0]:   # dividers, open
		_ob(Vector3(r.get_center().x + 0.55, 0.945, r.get_center().y - 0.3 + s * 0.04), Vector3(0.3, 0.008, 0.012), Vector3(0, s * 0.25, 0), BRASS)
	_collide(r.position.x, r.position.y, r.end.x, r.end.y, 1.0)
	_light(r.get_center().x, 2.0, r.get_center().y, "ffd49a", 1.4, 4.5)


## Shelves against a north or south wall from x `a` to `b`, `z0`..`z1` deep: uprights, four boards, books.
func _shelves(a: float, b: float, z0: float, z1: float) -> void:
	for x: float in [a + 0.04, b - 0.04]:
		_box(x - 0.03, z0 + 0.05, x + 0.03, z1 + 0.01, 2.2, "#2e2016")
	for y: float in [0.5, 1.05, 1.6, 2.15]:
		_box(a, z0 + 0.03, b, z1 + 0.03, 0.04, WOOD_DARK, y)
		var x := a + 0.12
		while x < b - 0.12:
			var w := rng.randf_range(0.05, 0.1)
			_box(x, z0 + 0.09, x + w, z1 - 0.03, rng.randf_range(0.22, 0.38), BOOKS[rng.randi() % BOOKS.size()], y + 0.04)
			x += w + rng.randf_range(0.005, 0.03)
	_collide(a, z0, b, z1 + 0.05, 2.3)


## The same against an east or west wall, from z `a` to `b`, `x0`..`x1` deep.
func _shelves_ns(a: float, b: float, x0: float, x1: float) -> void:
	for z: float in [a + 0.04, b - 0.04]:
		_box(x0 + 0.05, z - 0.03, x1 + 0.01, z + 0.03, 2.2, "#2e2016")
	for y: float in [0.5, 1.05, 1.6, 2.15]:
		_box(x0 + 0.03, a, x1 + 0.03, b, 0.04, WOOD_DARK, y)
		var z := a + 0.12
		while z < b - 0.12:
			var w := rng.randf_range(0.05, 0.1)
			_box(x0 + 0.09, z, x1 - 0.03, z + w, rng.randf_range(0.22, 0.38), BOOKS[rng.randi() % BOOKS.size()], y + 0.04)
			z += w + rng.randf_range(0.005, 0.03)
	_collide(x0 - 0.05, a, x1, b, 2.3)


## The stairhead: the stair coming up along the north wall (its top steps going down into the dark of the well, a
## rail round it: MapBuilder's collider), his cloak on a peg, a bench.
func _stairhead() -> void:
	for k in 4:   # the top steps, going down east
		var x0 := 13.3 + k * 0.43
		_box(x0, 0.2, x0 + 0.43, 1.35, 0.2, "#4a3626" if k % 2 == 0 else "#44301f", -(k + 1) * 0.205)
	for x: float in [13.3, 14.4, 15.5, 16.6, 17.6]:
		_box(x - 0.03, 1.4, x + 0.03, 1.46, 0.95, WOOD_DARK)
	_box(13.25, 1.4, 17.65, 1.46, 0.05, WOOD_DARK, 0.92)
	_box(17.6, 0.1, 17.66, 1.46, 0.05, WOOD_DARK, 0.92)
	_ob(Vector3(16.4, 1.75, 3.38), Vector3(0.5, 0.06, 0.06), Vector3.ZERO, WOOD_DARK)   # a peg rail, his cloak on it
	_ob(Vector3(16.25, 1.2, 3.34), Vector3(0.42, 1.05, 0.08), Vector3(0.05, 0, 0.04), "#1c1a1e")
	_box(11.4, 2.7, 12.9, 3.25, 0.45, WOOD_LIGHT)
	_collide(11.4, 2.7, 12.9, 3.25, 0.5)
	_light(14.5, 2.2, 2.4, "ffb070", 1.4, 6.0)


## His cell: a cot against the east wall, the crucifix over it, a washstand, a prie-dieu, his scourge on a nail.
func _cell() -> void:
	_box(16.7, 4.3, 17.8, 6.5, 0.4, WOOD_DARK)
	_box(16.75, 4.35, 17.75, 6.45, 0.08, "#6a6250", 0.4)
	_box(16.8, 4.35, 17.7, 4.75, 0.08, "#8a8470", 0.48)   # a bolster
	_collide(16.7, 4.3, 17.8, 6.5, 0.5)
	_ob(Vector3(17.83, 1.6, 5.4), Vector3(0.03, 0.6, 0.06), Vector3.ZERO, "#6a5236")
	_ob(Vector3(17.83, 1.72, 5.4), Vector3(0.03, 0.06, 0.32), Vector3.ZERO, "#6a5236")
	_ob(Vector3(17.84, 1.2, 6.9), Vector3(0.03, 0.05, 0.05), Vector3.ZERO, "#2a2b2f")   # the nail, the scourge on it
	for k in 4:
		_ob(Vector3(17.82, 0.95, 6.86 + k * 0.03), Vector3(0.01, 0.45, 0.01), Vector3(0.1 * (k - 1.5), 0, 0), "#3a2418")
	_box(11.3, 7.2, 12.0, 7.8, 0.8, WOOD_LIGHT)   # the washstand, its bowl
	_round(11.65, 7.5, 0.2, 0.08, "#c8c0b0", 0.8)
	_collide(11.3, 7.2, 12.0, 7.8, 0.85)
	_box(14.2, 7.2, 14.8, 7.6, 0.2, WOOD_DARK)   # the prie-dieu
	_box(14.2, 7.6, 14.8, 7.7, 0.9, WOOD_DARK)
	_collide(14.2, 7.2, 14.8, 7.7, 0.9)
	_candle(11.5, 7.35, 0.88, 0.04, 0.1, true)
	_light(14.5, 2.0, 5.8, "ffb46a", 1.3, 6.0)


## His library: shelves up the east and south walls, a lectern with a great book open on it, a ladder, books
## piled where he left them.
func _library() -> void:
	_shelves_ns(8.3, 12.6, 17.4, 17.85)
	_shelves(11.3, 17.2, 12.4, 12.8)
	_box(13.85, 10.3, 14.35, 10.8, 1.0, WOOD_DARK)
	_ob(Vector3(14.1, 1.12, 10.55), Vector3(0.7, 0.05, 0.5), Vector3(-0.35, 0, 0), WOOD_LIGHT)
	_ob(Vector3(14.1, 1.17, 10.55), Vector3(0.6, 0.03, 0.42), Vector3(-0.35, 0, 0), "#e8dfc6")
	_collide(13.85, 10.3, 14.35, 10.8, 1.1)
	_ob(Vector3(17.1, 1.3, 9.4), Vector3(0.06, 2.6, 0.5), Vector3(0, 0, 0.18), WOOD_LIGHT)   # the ladder, leant
	for k in 5:
		_box(12.0 + k * 0.5, 8.6, 12.3 + k * 0.5, 8.95, 0.1 + 0.08 * (k % 3), BOOKS[k % BOOKS.size()])
	_light(14.5, 2.2, 10.5, "ffc080", 1.5, 7.0)


func _light(x: float, y: float, z: float, col: String, intensity: float, dist: float) -> void:
	mb._late_lights.append({ "type": "point", "pos": [o.x + x, y, o.y + z], "color": col, "intensity": intensity,
		"distance": dist, "decay": 1.4, "area": g })


## The stair in the Lady chapel (the chapel's north-east corner), up along its north wall from the east to Anselm's
## rooms (the map's `loft`; Upstairs walks it): its steps, a handrail, a lantern at its foot, a prie-dieu.
static func lady_stair(mb_: MapBuilder) -> void:
	var lf: Dictionary = mb_.layout.data.get("loft", {})
	if lf.is_empty():
		return
	var d := StudyDress.new()
	d.mb = mb_
	d.g = String(lf.from)
	d.o = MapLayout._v2(mb_.layout.buildings[d.g].at)
	var st := MapBuilder._floats(lf.stair)
	var run := float(lf.run)
	var rise := float(lf.rise)
	var top: float = st[0]
	var foot: float = st[2]
	var n := roundi((foot - top) / run)
	for k in n:
		var x1 := foot - k * run
		d._box(x1 - run, st[1], x1, st[3], (k + 1) * rise, "#7c776b" if k % 2 == 0 else "#88826f", 0.0, "stone")
	var b := Basis(Vector3.FORWARD, -atan2(rise, run))
	var mid := Vector3((top + foot) / 2.0, n * rise / 2.0 + 0.85, st[3] + 0.02)
	d._ob(mid, Vector3(n * run * 1.08, 0.06, 0.06), b.get_euler(), WOOD_DARK)   # the handrail
	for k in range(1, n, 3):
		d._ob(Vector3(foot - k * run - run / 2.0, (k + 1) * rise + 0.42, st[3]), Vector3(0.05, 0.85, 0.05), Vector3.ZERO, IRON)
	d._collide(top, st[1], foot, st[3] + 0.05, 1.2, "stone")
	d._round(foot + 0.5, st[3] + 0.3, 0.12, 0.3, IRON)   # a lantern at its foot, lit
	d._flame(foot + 0.5, st[3] + 0.3, 0.3, 0.05)
	d._box(26.9, 4.4, 27.5, 4.8, 0.2, WOOD_DARK)   # the prie-dieu
	d._box(26.9, 4.8, 27.5, 4.9, 0.9, WOOD_DARK)
	d._collide(26.9, 4.4, 27.5, 4.9, 0.9)
	mb_._late_lights.append({ "type": "point", "pos": [d.o.x + foot + 0.5, 1.0, d.o.y + st[3] + 0.4], "color": "ffb46a",
		"intensity": 1.6, "distance": 5.0, "decay": 1.4, "area": d.g })
