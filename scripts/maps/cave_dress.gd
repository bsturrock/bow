class_name CaveDress
extends ChapelDress

const GROUP := "cave"
const SIZE := Vector2(28.0, 26.0)
const DOOR := Vector2(28.0, 13.0)
const DOOR_DEEP := Vector2(0.15, 0.8)
const DOOR_HALF := 2.1
const HEIGHT := 6.6
const EAST_FACE := 27.85
const GAP := [11.4, 14.6]
const FLOOR := "#4a5054"
const ROCK := ["#34393c", "#2c3134", "#3e4447", "#262b2e"]
const MOUTH_STONE := ["#4a4640", "#3f3b36", "#545048"]
const DAMP := ["#22282b", "#2b3236", "#1b2023"]
const WATER := "#121918"
const PUDDLE_RIM := "#5f8f98"
const FILM := "#6f8f98"
const WET := ["#22282b", "#1b2023", "#2b3236", "#262c2f"]
const THIN := 0.004
const WET_TOP := 0.033
const WET_STEP := 0.0035
const FILM_TOP := 0.048
const RIM_TOP := 0.051
const PUDDLE_TOP := 0.057
const RINGS_TOP := 0.063
const PUDDLES := [[25.2, 13.1, 1.0], [23.9, 12.3, 0.6], [20.9, 5.3, 1.0], [22.0, 4.5, 0.7], [11.6, 8.2, 0.6],
	[19.6, 16.9, 1.3], [17.6, 17.6, 1.5], [15.4, 17.0, 1.2], [12.4, 15.6, 0.9],
	[8.6, 12.2, 2.0], [6.3, 13.4, 2.2], [6.6, 10.4, 1.7], [4.6, 11.6, 1.3], [8.2, 14.9, 1.2]]
const TONGUE := Rect2(28.0, 11.8, 2.5, 2.4)
const FALL := Vector2(16.0, 9.0)
const RAIN := Vector2(6.6, 12.0)
const RAIN_R := 4.0
const ALONG := Vector2(0.70711, 0.70711)
const ACROSS := Vector2(0.70711, -0.70711)
const POOL_FROM := -2.0
const POOL_TO := 8.2
const POOL := [[-0.8, 1.6], [0.8, 2.65], [2.9, 2.95], [4.9, 2.5], [6.7, 1.55]]
const DIVIDE := [[10.1, 9.6, 1.5, 4.9], [10.5, 11.3, 1.7, 5.6], [10.2, 13.1, 1.6, 5.3], [10.6, 14.9, 1.8, 5.7], [10.2, 16.7, 1.6, 5.0], [10.0, 18.3, 1.4, 4.2]]
const DIVIDE_DEEP := 2.0
const SOLID := [[0, 0, 13.6, 5.2, 2.3], [0, 5.2, 3.4, 7.6, 2.3], [0, 7.6, 1.6, 20, 5], [0, 20.2, 3.4, 26, 5], [13.6, 0, 18.6, 1.9, 5],
	[18.6, 0, 28, 2.3, 4], [25.9, 2.3, 28, 4, 1.6], [27.2, 4, 28, 11.2, 4.8], [27.2, 14.8, 28, 26, 4.8], [24.8, 19.8, 27.2, 26, 1.6],
	[22.4, 21.6, 24.8, 26, 1.6], [1.6, 24.8, 22.4, 26, 4.8], [17.2, 23, 22.4, 24.8, 1.2], [11.6, 23.4, 14.8, 24.8, 1.2], [8.8, 24, 11.6, 24.8, 1],
	[26, 4, 27.2, 5.9, 1.2], [25.5, 18.5, 27.2, 19.8, 1.4]]
const STANDING := [[2.2, 8.6, 0.8], [1.9, 14.2, 0.9], [2.2, 18.2, 0.7], [20.8, 21.3, 0.42], [21.7, 20.6, 0.3], [25.6, 5.0, 0.4], [26.3, 6.1, 0.3],
	[24.9, 18.9, 0.36], [25.8, 18.2, 0.45]]


static func dress(mb_: MapBuilder, o_: Vector2) -> void:
	var d := _at(mb_, GROUP, o_)
	mb_.occluders[GROUP] = { "kind": "building", "name": GROUP, "h": HEIGHT, "areas": [[o_.x, o_.x + SIZE.x, o_.y, o_.y + SIZE.y]], "rooms": [] }
	mb_.quest.cave = {
		"rect": Rect2(o_, SIZE + Vector2(DOOR_DEEP.y, 0)),
		"door": Rect2(o_ + DOOR - Vector2(DOOR_DEEP.x, DOOR_HALF), Vector2(DOOR_DEEP.x + DOOR_DEEP.y, DOOR_HALF * 2.0)),
	}
	d._floor()
	d._far_rock()
	d._near_rock()
	d._solids()
	d._wet_rock()
	d._puddles()
	d._underfoot()


static func mouth(mb_: MapBuilder, key: String, e: float, a: float, b: float) -> void:
	var d := _at(mb_, key, Vector2(e - DOOR.x, (a + b) / 2.0 - DOOR.y))
	d._broken_gap((b - a) / 2.0)
	d._damp_tongue()


static func _at(mb_: MapBuilder, group: String, o_: Vector2) -> CaveDress:
	var d := CaveDress.new()
	d.mb = mb_
	d.g = group
	d.o = o_
	d.rng.seed = 77
	return d


static func pool_half(u: float) -> float:
	if u < POOL_FROM or u > POOL_TO:
		return 0.0
	return 2.75 * pow(sin(PI * pow((u - POOL_FROM) / (POOL_TO - POOL_FROM), 0.8)), 0.6)


static func in_pool(p: Vector2, grow := 0.0) -> bool:
	var d := p - FALL
	var half := pool_half(d.dot(ALONG))
	return half > 0.0 and absf(d.dot(ACROSS)) < half + grow


func _floor() -> void:
	const ROW := 0.5
	const STEP := 0.25
	for j in roundi(SIZE.y / ROW):
		var z := j * ROW
		var from := 0.0
		var dry := true
		for i in roundi(SIZE.x / STEP) + 1:
			var x := i * STEP
			var wet := x < SIZE.x and in_pool(Vector2(x + STEP / 2.0, z + ROW / 2.0))
			if wet != dry and x < SIZE.x:
				continue
			if dry and x > from:
				mb.piece("floor", g, R(from, z, x, z + ROW), 0.0, FLOOR)
			dry = not wet
			from = x


func _rock(at: Vector3, size: Vector3, rot: Vector3, extra := {}) -> void:
	var turned := Basis.from_euler(rot)
	var half := (absf(turned.x.x) * size.x + absf(turned.y.x) * size.y + absf(turned.z.x) * size.z) / 2.0
	_ob(Vector3(minf(at.x, EAST_FACE - half), at.y, at.z), size, rot, ROCK[rng.randi() % ROCK.size()], extra)


static func _crest(t: float) -> float:
	return 5.2 + 0.9 * sin(t * 0.9) + 0.6 * sin(t * 2.3 + 1.0)


func _far_rock() -> void:
	const TIERS := 3
	var x := -0.4
	while x < SIZE.x:
		var w := rng.randf_range(1.3, 2.4)
		var h := _crest(x)
		for tier in TIERS:
			var out: float = [1.3, 0.75, 0.95][tier] + rng.randf_range(-0.25, 0.25)
			_rock(Vector3(x + w / 2.0 + rng.randf_range(-0.2, 0.2), h * (tier + 0.5) / TIERS, out / 2.0 - 0.45), Vector3(w * 1.12, h / TIERS + 0.25, out + 0.9),
				Vector3(rng.randf_range(-0.12, 0.1), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.08, 0.08)))
		x += w
	var z := -0.2
	while z < SIZE.y:
		var w := rng.randf_range(1.3, 2.4)
		var h := _crest(z + 9.0)
		for tier in TIERS:
			var out: float = [1.4, 0.8, 1.0][tier] + rng.randf_range(-0.25, 0.25)
			_rock(Vector3(out / 2.0 - 0.45, h * (tier + 0.5) / TIERS, z + w / 2.0), Vector3(out + 0.9, h / TIERS + 0.25, w * 1.12),
				Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.1, 0.12)))
		z += w


func _near_rock() -> void:
	const TALL := 4.8
	var south := { "occ": GROUP, "line": [2.0, o.y + SIZE.y] }
	var east := { "occ": GROUP, "line": [1.0, o.x + SIZE.x] }
	var x := -0.2
	while x < SIZE.x:
		var w := rng.randf_range(1.5, 2.8)
		var out := rng.randf_range(1.0, 1.9)
		_rock(Vector3(x + w / 2.0, TALL / 2.0, SIZE.y + 0.2 - out / 2.0), Vector3(w * 1.1, TALL, out + 0.4), Vector3(0, rng.randf_range(-0.25, 0.25), 0), south)
		x += w
	for span: Array in [[0.0, GAP[0]], [GAP[1], SIZE.y]]:
		var z: float = span[0]
		while z < float(span[1]) - 0.2:
			var w := minf(rng.randf_range(1.5, 2.6), float(span[1]) - z)
			var out := rng.randf_range(0.7, 1.3)
			_rock(Vector3(EAST_FACE - out / 2.0, TALL / 2.0, z + w / 2.0), Vector3(out, TALL, w * 1.02), Vector3(0, rng.randf_range(-0.12, 0.12), 0), east)
			z += w


static func in_puddle(p: Vector2, grow := 0.0) -> bool:
	return PUDDLES.any(func(q: Array) -> bool: return p.distance_to(Vector2(q[0], q[1])) < float(q[2]) + grow)


static func _lies_on_the_floor(at: Vector2, size: Vector2, yaw: float) -> bool:
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := at + (c * size / 2.0).rotated(-yaw)
		if p.x > EAST_FACE or in_pool(p):
			return false
	return not in_pool(at)


func _flat(at: Vector2, top: float, size: Vector2, yaw: float, col: String) -> void:
	_ob(Vector3(at.x, top - THIN / 2.0, at.y), Vector3(size.x, THIN, size.y), Vector3(0, yaw, 0), col)


func _wet_rock() -> void:
	for k in 330:
		var at := Vector2(rng.randf_range(0.8, 27.2), rng.randf_range(0.8, 25.2))
		var size := Vector2(rng.randf_range(0.6, 1.7), rng.randf_range(0.5, 1.2))
		var yaw := rng.randf() * TAU
		if _lies_on_the_floor(at, size, yaw):
			_flat(at, WET_TOP + WET_STEP * (k % WET.size()), size, yaw, WET[k % WET.size()])
	for k in 130:
		var at := Vector2(rng.randf_range(2.5, 25.5), rng.randf_range(3.0, 23.0))
		var size := Vector2(rng.randf_range(0.3, 0.9), 0.045)
		var across_the_screen := PI / 4.0 + rng.randf_range(-0.35, 0.35)
		if _lies_on_the_floor(at, size, across_the_screen) and not in_pool(at, 0.6) and not in_puddle(at, 0.15):
			_flat(at, FILM_TOP, size, across_the_screen, FILM)


func _puddles() -> void:
	for q: Array in PUDDLES:
		_round(q[0], q[1], float(q[2]) + 0.05, THIN, PUDDLE_RIM, RIM_TOP - THIN)
		_round(q[0], q[1], q[2], THIN, WATER, PUDDLE_TOP - THIN)
	for q: Array in PUDDLES:
		if float(q[2]) >= 0.9 and not _in_the_rain(Vector2(q[0], q[1])):
			_rings(Vector2(q[0], q[1]) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * float(q[2]), RINGS_TOP, [0.16, 0.36, 0.6] if float(q[2]) > 1.4 else [0.14, 0.32], 0.02)


func _rings(c: Vector2, top: float, radii: Array, wide: float) -> void:
	for r: float in radii:
		var n := clampi(roundi(r * 16.0), 7, 26)
		for k in n:
			var a := TAU * k / n
			_flat(c + Vector2(sin(a), cos(a)) * r, top, Vector2(TAU * r / n * 0.82, wide), a, MapBuilder.WATER_PALE[k % 3])


static func _in_the_rain(p: Vector2) -> bool:
	return p.distance_to(RAIN) < RAIN_R


func _underfoot() -> void:
	for q: Array in PUDDLES:
		mb.underfoot.append({ "surface": "puddle", "era": Era.PAST, "at": o + Vector2(q[0], q[1]), "r": float(q[2]) })
	for c: Array in POOL:
		mb.underfoot.append({ "surface": "puddle", "era": Era.PAST, "at": o + FALL + ALONG * float(c[0]), "r": float(c[1]) })
	for r: Rect2 in [Rect2(Vector2.ZERO, SIZE), TONGUE]:
		mb.underfoot.append({ "surface": "wet_stone", "era": Era.PAST, "rect": Rect2(o + r.position, r.size) })


func _solids() -> void:
	for s: Array in SOLID:
		_collide(s[0], s[1], s[2], s[3], s[4], "stone")
	for s: Array in DIVIDE:
		_collide(s[0] - s[2] / 2.0, s[1] - DIVIDE_DEEP / 2.0, s[0] + s[2] / 2.0, s[1] + DIVIDE_DEEP / 2.0, 4.8, "stone")
	for c: Array in STANDING:
		mb.circle(o.x + c[0], o.y + c[1], c[2], 1.4, "stone")
	for c: Array in POOL:
		var at := o + FALL + ALONG * float(c[0])
		mb.circle(at.x, at.y, c[1], MapBuilder.WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })


func _broken_gap(half: float) -> void:
	const HEAD := 3.85
	var drops := { "occ": UnderDress.LAB, "line": [1.0, o.x + DOOR.x] }
	var course := 0.54
	for s: float in [-1.0, 1.0]:
		var reach := [0.42, 0.2, 0.36, 0.14, 0.34, 0.5, 0.72]
		for j in reach.size():
			_ob(Vector3(DOOR.x, 0.28 + j * course, DOOR.y + s * (half - reach[j] / 2.0 + 0.02)), Vector3(0.5 + 0.12 * (j % 2), 0.56, reach[j] + 0.1),
				Vector3(0.03 * s, 0.06 * (j % 3 - 1), 0), MOUTH_STONE[j % MOUTH_STONE.size()], drops)
		var edge := DOOR.y + s * (half + 0.1)
		mb.box(R(DOOR.x - 0.25, edge, DOOR.x + 0.25, edge - s * 0.55), HEAD, "building")
	for j in 3:
		_ob(Vector3(DOOR.x + 0.02, 3.35 - 0.1 * j, DOOR.y + (j - 1) * 0.9), Vector3(0.62, 0.95, 1.15), Vector3(0.22 - 0.22 * j, 0.05, 0), ROCK[j], drops)


func _damp_tongue() -> void:
	for k in 7:
		_ob(Vector3(DOOR.x - 1.1 + k * 0.42, 0.0435 + 0.004 * (k % DAMP.size()), DOOR.y + rng.randf_range(-0.5, 0.5)), Vector3(1.1, THIN, rng.randf_range(0.7, 1.4)),
			Vector3(0, rng.randf() * TAU, 0), DAMP[k % DAMP.size()])
	for k in 8:
		_ob(Vector3(DOOR.x - 1.6 + k * 0.8, 0.058, DOOR.y + 0.1 - 0.22 * k + 0.12 * sin(k * 1.9)), Vector3(1.0, THIN, 0.3 + 0.1 * (k % 3)),
			Vector3(0, 0.25 + 0.2 * sin(k * 2.0), 0), WATER)
