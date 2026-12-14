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
const PALE := ["#8a877a", "#7a776b", "#989484", "#6c6a60"]
const BOULDER := ["#464c4f", "#3c4245"]
const UNLIT_WATER := "#070b0d"
const POOL_TOP := -0.08
const LIP := 4.6
const TALL := 4.8
const DIVIDE_LINE := 10.3
const DARK_FROM := 4.0
const BRIGHT_FROM := 1.0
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
const RAIN_DIP_R := 1.2
const ALONG := Vector2(0.70711, 0.70711)
const ACROSS := Vector2(0.70711, -0.70711)
const POOL_FROM := -2.0
const POOL_TO := 8.2
const POOL := [[-0.8, 1.6], [0.8, 2.65], [2.9, 2.95], [4.9, 2.5], [6.7, 1.55]]
const DIVIDE := [[10.1, 9.6, 1.5, 4.9], [10.5, 11.3, 1.7, 5.6], [10.2, 13.1, 1.6, 5.3], [10.6, 14.9, 1.8, 5.7], [10.2, 16.7, 1.6, 5.0], [10.0, 18.3, 1.4, 4.2]]
const DIVIDE_DEEP := 2.0
const SOLID := [[0, 0, 13.6, 5.2, 2.3], [0, 5.2, 3.4, 7.6, 2.3], [0, 7.6, 1.6, 20, 5], [0, 20.2, 3.4, 26, 1.3], [13.6, 0, 18.6, 1.9, 5],
	[18.6, 0, 28, 2.3, 4], [25.9, 2.3, 28, 4, 1.6], [27.2, 4, 28, 11.2, 4.8], [27.2, 14.8, 28, 26, 4.8], [24.8, 19.8, 27.2, 26, 1.1],
	[22.4, 21.6, 24.8, 26, 1.1], [1.6, 24.8, 22.4, 26, 4.8], [17.2, 23, 22.4, 24.8, 1.2], [11.6, 23.4, 14.8, 24.8, 1.2], [8.8, 24, 11.6, 24.8, 1],
	[26, 4, 27.2, 5.9, 1.2], [25.5, 18.5, 27.2, 19.8, 1.1]]
const LEDGES := [[1.0, 20.2, 3.4, 25.2, 1.1], [1.0, 5.0, 3.4, 7.6, 1.9], [25.9, 2.0, 27.8, 4.2, 1.5], [26, 4, 27.4, 5.9, 1.0], [25.5, 18.5, 27.4, 19.8, 0.9],
	[24.8, 19.8, 27.2, 25, 0.95], [22.4, 21.6, 24.8, 25, 0.85], [17.2, 23, 22.4, 25.2, 0.75], [11.6, 23.4, 14.8, 25.2, 0.55], [8.8, 24, 11.6, 25.2, 0.6],
	[12.6, 1.0, 13.7, 3.4, 0.85], [13.0, 3.4, 13.7, 5.1, 0.5], [14.9, 0.9, 18.7, 2.0, 0.8], [0.9, 15.3, 1.7, 16.9, 0.8]]
const BASINS := [[5.2, 1.9, 1.5, 2.3, 1.2], [8.2, 1.7, 1.6, 1.8, 0.8], [11.1, 2.0, 1.4, 1.3, 0.4], [4.6, 4.2, 1.2, 1.25, 0.0], [7.2, 4.0, 1.3, 0.85, 0.0],
	[10.0, 4.1, 1.2, 0.5, 0.0], [12.3, 4.1, 0.95, 0.28, 0.0]]
const COLUMNS := [[2.2, 8.6, 0.5], [1.9, 14.2, 0.6], [2.2, 18.2, 0.42]]
const STALAGMITES := [[20.8, 21.3, 1.3, 0.42], [21.7, 20.6, 0.7, 0.3], [22.6, 21.6, 1.7, 0.5], [13.2, 23.6, 1.0, 0.35], [12.2, 24.1, 1.5, 0.42], [14.3, 24.2, 0.6, 0.28],
	[25.6, 5.0, 1.2, 0.4], [26.3, 6.1, 0.7, 0.3], [24.9, 18.9, 0.9, 0.36], [25.8, 18.2, 1.4, 0.45], [2.9, 7.1, 0.9, 0.34]]
const BOULDERS := [[23.8, 22.6, 1.9], [26.2, 21.0, 1.6], [18.4, 23.8, 1.5], [9.6, 24.6, 1.2], [26.6, 2.8, 1.5], [2.6, 6.0, 1.0], [14.9, 1.6, 1.0]]
const LIGHTS := [[17.6, 3.4, 10.6, "bcd6e6", 13.0, 13.0], [16.0, 6.8, 2.6, "9fb2c0", 7.0, 9.0], [7.4, 3.4, 13.0, "8fb4c8", 7.5, 11.0], [8.8, 4.4, 6.0, "9fb2c0", 8.0, 9.0],
	[22.6, 3.4, 5.6, "7f98b0", 5.5, 9.0], [18.6, 2.8, 18.6, "7f98b0", 4.2, 8.5]]
const STANDING := [[2.2, 8.6, 0.8], [1.9, 14.2, 0.9], [2.2, 18.2, 0.7], [20.8, 21.3, 0.42], [21.7, 20.6, 0.3], [25.6, 5.0, 0.4], [26.3, 6.1, 0.3],
	[24.9, 18.9, 0.36], [25.8, 18.2, 0.45]]


static func dress(mb_: MapBuilder, o_: Vector2) -> void:
	var d := _at(mb_, GROUP, o_)
	mb_.occluders[GROUP] = { "kind": "building", "name": GROUP, "h": HEIGHT, "areas": [[o_.x, o_.x + SIZE.x, o_.y, o_.y + SIZE.y]], "rooms": [] }
	mb_.quest.cave = {
		"rect": Rect2(o_, SIZE + Vector2(DOOR_DEEP.y, 0)),
		"door": Rect2(o_ + DOOR - Vector2(DOOR_DEEP.x, DOOR_HALF), Vector2(DOOR_DEEP.x + DOOR_DEEP.y, DOOR_HALF * 2.0)),
	}
	mb_.quest.cave.water = d._dips()
	d._floor()
	d._far_rock()
	d._near_rock()
	d._solids()
	d._wet_rock()
	d._puddles()
	d._underfoot()
	d._pool()
	d._fall()
	d._spur()
	d._dividing_rock()
	d._flowstone()
	for b: Array in BASINS:
		d._basin(Vector2(b[0], b[1]), b[2], b[3], b[4])
	for c: Array in COLUMNS:
		d._column(Vector2(c[0], c[1]), c[2])
	for s: Array in STALAGMITES:
		d._stalagmite(Vector2(s[0], s[1]), s[2], s[3])
	d._stalactites()
	d._loose_rock()
	d._hanging_rain()
	for l: Array in LIGHTS:
		d._light(l[0], l[1], l[2], "still", l[3], l[4], l[5])


static func mouth(mb_: MapBuilder, key: String, e: float, a: float, b: float) -> void:
	var d := _at(mb_, key, Vector2(e - DOOR.x, (a + b) / 2.0 - DOOR.y))
	d._broken_gap((b - a) / 2.0)
	d._damp_tongue()
	d._light(DOOR.x - 0.8, 1.9, DOOR.y, "still", "9fb2c0", 2.5, 5.0)


static func lit_for(metres_off: float) -> float:
	return 1.0 - smoothstep(BRIGHT_FROM, DARK_FROM, metres_off)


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


func _dips() -> Array:
	var dips: Array = [{ "at": W(RAIN.x, 0, RAIN.y), "r": RAIN_DIP_R, "era": Era.PAST }]
	for c: Array in POOL:
		var at := FALL + ALONG * float(c[0])
		dips.append({ "at": W(at.x, POOL_TOP, at.y), "r": float(c[1]), "era": Era.PAST })
	return dips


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
	var south := { "occ": GROUP, "line": [2.0, o.y + SIZE.y] }
	var east := { "occ": GROUP, "line": [1.0, o.x + SIZE.x] }
	var x := -0.2
	while x < SIZE.x:
		var w := rng.randf_range(1.5, 2.8)
		var out := rng.randf_range(1.0, 1.45)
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
		_collide(s[0] - s[2] / 2.0, s[1] - DIVIDE_DEEP / 2.0, s[0] + s[2] / 2.0, s[1] + DIVIDE_DEEP / 2.0, TALL, "stone")
	for c: Array in STANDING:
		mb.circle(o.x + c[0], o.y + c[1], c[2], 1.4, "stone")
	for c: Array in POOL:
		var at := o + FALL + ALONG * float(c[0])
		mb.circle(at.x, at.y, c[1], MapBuilder.WATER_H, "water", { "noRay": true, "noPhysics": true, "surface": "river" })

func _pool() -> void:
	const STEP := 0.6
	var edge: Array[Vector2] = []
	for side: float in [1.0, -1.0]:
		for k in ceili((POOL_TO - POOL_FROM) / STEP):
			var u := POOL_FROM + k * STEP if side > 0.0 else POOL_TO - k * STEP
			edge.append(FALL + ALONG * u + ACROSS * side * pool_half(clampf(u, POOL_FROM + 0.01, POOL_TO - 0.01)))
	for i in edge.size():
		var a := edge[i]
		var d := edge[(i + 1) % edge.size()] - a
		var m := a + d / 2.0
		_ob(Vector3(m.x, -0.1 + rng.randf_range(0.0, 0.06), m.y), Vector3(d.length() + 0.22, 0.42, rng.randf_range(0.42, 0.6)),
			Vector3(rng.randf_range(-0.05, 0.05), -atan2(d.y, d.x), rng.randf_range(-0.06, 0.06)), PALE[i % PALE.size()])
	_ob(Vector3(11.0, -6.4, 4.0), Vector3(15.0, 0.04, 15.0), Vector3.ZERO, UNLIT_WATER)


func _mirrored(at: Vector3, size: Vector3, rot: Vector3, col: String) -> void:
	_ob(at, size, rot, col)
	_ob(Vector3(at.x, 2.0 * POOL_TOP - at.y, at.z), size, Vector3(-rot.x, rot.y, -rot.z), "#" + Color(col).darkened(0.35).to_html(false))


func _fall() -> void:
	const STRANDS := 8
	const DROPS := 60
	const CROWN := 12
	for s in STRANDS:
		var ang := TAU * s / STRANDS + rng.randf_range(-0.3, 0.3)
		var off := Vector2(cos(ang) * rng.randf_range(0.12, 0.4), sin(ang) * rng.randf_range(0.05, 0.16))
		var y := LIP - rng.randf_range(0.0, 0.35)
		while y > POOL_TOP + 0.1:
			var t := 1.0 - (y - POOL_TOP) / (LIP - POOL_TOP)
			var l := minf(lerpf(1.15, 0.12, pow(t, 0.6)) * rng.randf_range(0.7, 1.2), y - POOL_TOP)
			var w := lerpf(0.11, 0.085, t) * rng.randf_range(0.7, 1.35)
			var foam := rng.randf() < 0.45 + 0.4 * t
			_mirrored(Vector3(FALL.x + off.x * (1.0 + t * 0.9), y - l / 2.0, FALL.y - 0.35 * (1.0 - sqrt(t)) + off.y * (1.0 + t * 0.9)), Vector3(w, l, w * 0.6),
				Vector3(rng.randf_range(-0.05, 0.05), PI / 4.0 + rng.randf_range(-0.5, 0.5), rng.randf_range(-0.05, 0.05)), (MapBuilder.FOAM_PALE if foam else MapBuilder.WATER_PALE)[s % 3])
			y -= l + lerpf(0.04, 0.34, t) * rng.randf_range(0.6, 1.5)
	for k in DROPS:
		var at := FALL + Vector2.from_angle(rng.randf() * TAU) * (0.4 + absf(rng.randfn(0.0, 0.6)))
		var d := rng.randf_range(0.04, 0.1)
		_mirrored(Vector3(at.x, POOL_TOP + 0.15 + pow(rng.randf(), 1.8) * 4.0, at.y), Vector3(d, d * 1.7, d), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), MapBuilder.FOAM_PALE[k % 3])
	for k in CROWN:
		var a := TAU * k / CROWN
		var out := Vector3(sin(a), 0, cos(a))
		var foot := Vector3(FALL.x, POOL_TOP - 0.02, FALL.y) + out * 0.7
		for tier: Array in [[0.36, 0.3, 0.3, MapBuilder.WATER_PALE], [0.3, 0.85, 0.17, MapBuilder.FOAM_PALE]]:
			var up := Vector3.UP * cos(tier[1]) + out * sin(tier[1])
			var h: float = tier[0] * rng.randf_range(0.7, 1.3)
			_ob(foot + up * h * 0.5, Vector3(tier[2], h, 0.06), Vector3(tier[1], a, 0), tier[3][k % 3])
			foot += up * h
	_rings(FALL, POOL_TOP + 0.003, [1.2, 1.75, 2.3], 0.055)


func _spur() -> void:
	const BLOCKS := 6
	for k in BLOCKS:
		var t := k / (BLOCKS - 1.0)
		var h := lerpf(1.7, 0.45, t)
		_rock(Vector3(FALL.x + 0.15 * sin(k * 2.0), lerpf(5.6, LIP + 0.05, t) - h / 2.0 + 0.1, 0.8 + k * 1.4), Vector3(lerpf(3.0, 0.95, t), h, 1.9),
			Vector3(0.06, rng.randf_range(-0.12, 0.12), rng.randf_range(-0.08, 0.08)))
		_ob(Vector3(FALL.x + 0.1 * sin(k * 1.7), lerpf(5.78, LIP + 0.17, t), 0.8 + k * 1.4), Vector3(lerpf(0.4, 0.7, t), 0.05, 1.6), Vector3(0.11, 0.1 * sin(k), 0), MapBuilder.WATER_PALE[k % 3])
	for k in 10:
		var t := rng.randf()
		_spike(Vector3(FALL.x + rng.randf_range(-0.9, 0.9) * lerpf(1.3, 0.4, t), lerpf(4.1, 4.3, t), 1.5 + t * 5.4), rng.randf_range(0.3, 0.9), 0.13)
	_ob(Vector3(FALL.x, 6.5, 0.62), Vector3(0.3, 1.7, 0.1), Vector3(0, 0.1, 0.16), MapBuilder.FOAM_PALE[1])


func _spike(top: Vector3, l: float, r: float) -> void:
	var col: String = ROCK[rng.randi() % ROCK.size()]
	for tier: Array in [[0.2, 0.45, 1.0], [0.58, 0.35, 0.62], [0.88, 0.3, 0.3]]:
		_ob(top - Vector3(0, l * float(tier[0]), 0), Vector3(r * 2.0 * float(tier[2]), l * float(tier[1]), r * 2.0 * float(tier[2])), Vector3(0, float(tier[0]), 0), col)


func _stalactites() -> void:
	for k in 26:
		var top := Vector3(rng.randf_range(1.0, 27.0), 5.4, rng.randf_range(0.9, 1.5)) if k % 2 == 0 else Vector3(rng.randf_range(0.9, 1.5), 5.4, rng.randf_range(1.0, 25.0))
		_spike(top, rng.randf_range(0.5, 1.6), rng.randf_range(0.1, 0.2))


func _stalagmite(at: Vector2, h: float, r: float) -> void:
	var col := Color(String(PALE[int(at.x) % PALE.size()]))
	for tier: Array in [[0.12, 0.3, 1.9, 0.18], [0.4, 0.34, 1.35, 0.12], [0.68, 0.3, 0.85, 0.06], [0.9, 0.24, 0.4, 0.0]]:
		_ob(Vector3(at.x, h * float(tier[0]), at.y), Vector3(r * float(tier[2]), h * float(tier[1]), r * float(tier[2]) * 0.9), Vector3(0.05, 1.9 * float(tier[0]) + at.x, 0.04),
			"#" + col.darkened(tier[3]).to_html(false))


func _dividing_rock() -> void:
	const TIERS := [1.15, 0.95, 0.8]
	const DEEP := [1.05, 1.0, 0.9]
	var drop := { "occ": GROUP, "line": [1.0, o.x + DIVIDE_LINE] }
	for s: Array in DIVIDE:
		for tier in TIERS.size():
			var h := float(s[3]) / TIERS.size()
			_rock(Vector3(s[0] + rng.randf_range(-0.12, 0.12), h * (tier + 0.5), s[1] + rng.randf_range(-0.12, 0.12)), Vector3(float(s[2]) * TIERS[tier], h + 0.25, DIVIDE_DEEP * DEEP[tier]),
				Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.25, 0.25), rng.randf_range(-0.1, 0.1)), drop)


func _flowstone() -> void:
	for k in 17:
		var x := 19.2 + k * 0.48
		var h := 3.0 + 1.5 * sin(k * 0.55 + 0.4) + rng.randf_range(-0.3, 0.3)
		_ob(Vector3(x, h / 2.0, 1.35 + 0.25 * sin(k * 1.3)), Vector3(0.5, h, 0.7), Vector3(-0.1, rng.randf_range(-0.2, 0.2), 0), PALE[k % PALE.size()])
		_ob(Vector3(x, 0.3, 1.8 + 0.2 * sin(k * 1.3)), Vector3(0.52, 0.6, 0.6), Vector3(0.2, 0, 0), PALE[(k + 1) % PALE.size()])


func _basin(at: Vector2, r: float, top: float, foot: float) -> void:
	const SLABS := 12
	const UNSEEN_BACK := -0.35
	var lip: Array[Vector2] = []
	for k in SLABS:
		lip.append(at + Vector2.from_angle(TAU * k / SLABS) * r * rng.randf_range(0.82, 1.14))
	for k in SLABS:
		var d := lip[(k + 1) % SLABS] - lip[k]
		var m := lip[k] + d / 2.0
		_ob(Vector3(m.x, top + 0.02 * sin(k * 2.1), m.y), Vector3(d.length() + 0.12, 0.16, 0.22), Vector3(0, -atan2(d.y, d.x), 0), PALE[(k + int(at.x)) % PALE.size()])
		var out := (m - at).normalized()
		if out.dot(ALONG) >= UNSEEN_BACK:
			_ob(Vector3(m.x - out.x * 0.02, foot + (top - foot) * 0.46, m.y - out.y * 0.02), Vector3(d.length() + 0.05, (top - foot) * 1.05, 0.3), Vector3(0.14, atan2(out.x, out.y), 0),
				PALE[(k * 3 + int(at.y)) % PALE.size()])
	_round(at.x, at.y, r * 0.86, 0.012, WATER, top + 0.02)
	_rings(at, top + 0.039, [0.2, 0.45], 0.02)


func _column(at: Vector2, r: float) -> void:
	const TIERS := 14
	for j in TIERS:
		var t := j / (TIERS - 1.0)
		var w := r * (0.72 + 1.0 * pow(absf(t - 0.55) * 1.8, 2.2)) * 2.0
		_ob(Vector3(at.x + 0.05 * sin(j * 0.8), 0.2 + t * TALL, at.y + 0.05 * cos(j * 1.2)), Vector3(w, 0.5, w * 0.88), Vector3(0.05 * sin(j), 0.3 * j + at.y, 0.05 * cos(j)), PALE[(j / 2 + int(at.y)) % PALE.size()])


func _loose_rock() -> void:
	const BLOCK := 1.3
	for s: Array in LEDGES:
		var across := maxi(1, roundi((float(s[2]) - float(s[0])) / BLOCK))
		var down := maxi(1, roundi((float(s[3]) - float(s[1])) / BLOCK))
		var size := Vector2((float(s[2]) - float(s[0])) / across, (float(s[3]) - float(s[1])) / down)
		for i in across:
			for j in down:
				var h := float(s[4]) * rng.randf_range(0.72, 1.0)
				_rock(Vector3(s[0] + (i + 0.5) * size.x, h / 2.0 - 0.05, s[1] + (j + 0.5) * size.y), Vector3(size.x * 1.04, h + 0.1, size.y * 1.04),
					Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.16, 0.16), rng.randf_range(-0.06, 0.06)))
	for q: Array in BOULDERS:
		mb.model(g, MapBuilder.ROCKS[int(q[0]) % MapBuilder.ROCKS.size()], W(q[0], -0.1, q[1]), Vector3(0.1, q[0], 0.1), Vector3.ONE * float(q[2]), BOULDER[int(q[1]) % BOULDER.size()])


func _hanging_rain() -> void:
	const DROPS := 120
	const RINGS := 9
	for k in DROPS:
		var at := RAIN + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * RAIN_R
		_ob(Vector3(at.x, 0.3 + rng.randf() * 3.9, at.y), Vector3(0.05, rng.randf_range(0.1, 0.2), 0.05), Vector3(0, PI / 4.0, 0), MapBuilder.FOAM_PALE[k % 3])
	for k in RINGS:
		var at := RAIN + Vector2.from_angle(k * 2.4) * (0.6 + 0.3 * k)
		if in_puddle(at, -0.3):
			_rings(at, RINGS_TOP, [0.12, 0.27], 0.018)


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
