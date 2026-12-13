class_name ReeveDress
extends ChapelDress

const WALL_H := 2.6
const WATER := "#121918"
const WATER_H := 0.012
const PUDDLE_Y := 0.045
const COIN := ["#8a7a4a", "#6e6a5a", "#9a8650"]
const VOUSSOIR := ["#5c574c", "#534e44"]
const BRICK := ["#5a4436", "#4e3a2e", "#634a3a"]
const MORTAR := "#2c2924"
const EARTH := ["#3a3026", "#2e261e", "#443a2e"]
const RUBBLE := ["#5a564c", "#4a463e", "#625c50", "#3e3a34"]
const SHORING := "#4a3a28"
const SHORING_CAP := "#3e3022"
const ROTTEN := "#2e261c"
const OAK_OLD := "#4a3626"
const SEEP := "#232826"
const PLASTER := "#504a40"
const LEDGER := ["#5a3a2a", "#3a4a3a", "#6a5a3a", "#4a3a4a"]
const SACK := ["#6a5e48", "#5e5440", "#72664e"]
const EAST := 0.0
const NORTH := PI / 2.0
const TW := 2.4
const CISTERN := Rect2(1, 13, 9, 10)
const SILT := Rect2(1.15, 13.15, 8.7, 9.7)
const SILT_TOP := 0.032
const SILT_COL := "#3a352b"
const TIDES := [[Vector2(6.1, 16.75), 3.35, "#47402f", "#342f26"], [Vector2(6.75, 15.9), 2.5, "#433c2d", "#2d2a23"], [Vector2(7.25, 15.1), 1.7, "#3c372a", "#262520"]]
const TIDE_STEP := 0.004
const TIDE_RIM := 0.07
const TIDE_ON_THE_WALLS := [[0.42, "#6a6658"], [0.78, "#5c594e"], [1.02, "#56534a"]]
const POOL := Vector2(7.6, 14.3)
const POOL_R := 0.8
const POOL_Y := 0.06
const SEEPS_UNDER := [[0.0, -0.1, 0.62], [-0.34, 0.16, 0.5], [0.36, 0.12, 0.46], [0.08, -0.52, 0.3], [0.04, -0.8, 0.2]]
const STONE_AT := Vector2(3.2, 18.4)
const STONE_R := 0.5
const STONE_H := 0.32
const ROPE_AT := Vector2(7.05, 18.6)
const RUNS := [Rect2(6.4, 10.6, 23.6, TW), Rect2(27.6, 6.2, 24.4, TW), Rect2(49.6, 1.8, 25.4, TW)]
const ARCH := [Vector2(7.6, 13.0), NORTH]
const ARCH_WEST := 6.25
const FALLS := [[Vector2(28.8, 10.6), NORTH], [Vector2(50.8, 6.2), NORTH]]
const FALL_W := 2.0
const BEHIND_THE_FACE := 0.1
const DOOR := Vector2(40.0, 42.0)
const STRONG := Vector2(37.0, 0.2)
const TABLE := Rect2(3.35, 1.0, 1.3, 0.75)
const TABLE_H := 0.5
const TROUGH := Rect2(7.0, 3.2, 0.75, 1.6)
const STAIR := [Vector2(76.0, 3.0), EAST]
const STAIR_LEN := 3.7
const STEPS := 8
const STEP_RISE := 0.25
const SHORE_EVERY := 3.5
const NICHE_LIGHT := Vector2(1.6, 4.0)
const CRACK := "9fb2c0"
const CRACK_LIGHT := Vector2(1.4, 3.4)
const CRACK_Y := 1.9
const FALL_LIGHT := Vector2(2.4, 5.5)
const TABLE_LIGHT := Vector2(2.0, 4.5)
const SEEPS := [14.5, 24.0, 47.0, 58.5, 69.0]
const NICHES := [18.0, 35.5, 62.0]
const PUDDLES := [[Vector2(20.5, 11.95), 0.75, "pocket_arch"], [Vector2(35.0, 7.15), 0.7, "pocket_mid"], [Vector2(65.0, 3.2), 0.8, "pocket_stair"]]
const ZONES := { "cistern": Vector2(5.0, 18.0), "pocket_arch": Vector2(19.0, 11.8), "pocket_mid": Vector2(41.0, 7.4),
	"strongroom": Vector2(41.0, 3.6), "pocket_stair": Vector2(67.0, 3.0) }

var spots := {}


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := ReeveDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 59
	d.spots = { "water": [], "zones": {} }
	for z: String in ZONES:
		d.spots.zones[z] = d.W(ZONES[z].x, 0, ZONES[z].y)
	FloorWear.rooms(d, mb_.layout.buildings[key], {}, 0.4, [CISTERN])
	d._cistern()
	d._arch(ReeveDress.frame(ARCH))
	d._tunnel()
	for f: Array in FALLS:
		d._fall(ReeveDress.frame(f))
	d._strongroom_door()
	d._strongroom()
	d._stair(ReeveDress.frame(STAIR))
	d._puddles()
	mb_.quest.reeve_way = d.spots


static func frame(at_heading: Array) -> Transform3D:
	var at: Vector2 = at_heading[0]
	return Transform3D(Basis(Vector3.UP, float(at_heading[1])), Vector3(at.x, 0, at.y))


static func footprint(f: Transform3D, a0: float, c0: float, a1: float, c1: float) -> Rect2:
	var p := f * Vector3(a0, 0, c0)
	var q := f * Vector3(a1, 0, c1)
	return Rect2(Vector2(minf(p.x, q.x), minf(p.z, q.z)), Vector2(absf(q.x - p.x), absf(q.z - p.z)))


static func run_at(x: float, z := INF) -> Rect2:
	for r: Rect2 in RUNS:
		if x >= r.position.x and x <= r.end.x and (z == INF or (z >= r.position.y and z <= r.end.y)):
			return r
	return RUNS[0]


func _framed(f: Transform3D, at: Vector3, size: Vector3, rot: Vector3, col: String, extra := {}) -> void:
	_ob(f * at, size, (f.basis * Basis.from_euler(rot)).get_euler(), col, extra)


func _fbox(f: Transform3D, a0: float, c0: float, a1: float, c1: float, h: float, col: String, y0 := 0.0, kind := "furn") -> void:
	var r := ReeveDress.footprint(f, a0, c0, a1, c1)
	_box(r.position.x, r.position.y, r.end.x, r.end.y, h, col, y0, kind)


func _fcollide(f: Transform3D, a0: float, c0: float, a1: float, c1: float, h: float, kind: String, extra := {}) -> void:
	var r := ReeveDress.footprint(f, a0, c0, a1, c1)
	mb.box(R(r.position.x, r.position.y, r.end.x, r.end.y), h, kind, extra)


func _across(f: Transform3D) -> Dictionary:
	var at := f * Vector3(BEHIND_THE_FACE, 0, 0)
	var line := [1.0, o.x + at.x] if absf(f.basis.x.x) > 0.5 else [2.0, o.y + at.z]
	return { "occ": g, "line": line }


func _water_spot(rect: Rect2, y: float) -> void:
	var c := rect.get_center()
	(spots.water as Array).append({ "at": W(c.x, y, c.y), "rect": R(rect.position.x, rect.position.y, rect.end.x, rect.end.y), "place": "below" })


func _on_north_wall(x: float) -> Dictionary:
	return { "occ": g, "line": [2.0, o.y + ReeveDress.run_at(x).position.y] }


func _cistern() -> void:
	_silt()
	_pool()
	var s := STONE_AT
	_round(s.x, s.y, STONE_R + 0.08, 0.1, "#4e4a42", 0.0)
	_round(s.x, s.y, STONE_R, STONE_H, "#5e594f", 0.0)
	_round(s.x, s.y, STONE_R - 0.06, 0.02, "#6a6458", STONE_H)
	mb.circle(o.x + s.x, o.y + s.y, STONE_R + 0.05, STONE_H + 0.1, "stone")
	for k in 4:
		var a := TAU * k / 4.0 + 0.5
		_ob(Vector3(s.x + cos(a) * 0.36, STONE_H + 0.025, s.y + sin(a) * 0.36), Vector3(0.1, 0.03, 0.06), Vector3(0, -a, 0), "#2e4a3a")
	var coins := SILT.grow(-0.25)
	for k in 24:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.7, 4.2)
		var c := s + Vector2(cos(a), sin(a)) * r
		if not coins.has_point(c) or c.distance_to(POOL) < POOL_R + 0.2:
			continue
		var y := _silt_at(c) + 0.002
		if k % 3 == 0:
			_ob(Vector3(c.x, y + 0.012, c.y), Vector3(0.06, 0.008, 0.06), Vector3(rng.randf_range(0.3, 0.6), rng.randf() * TAU, 0), COIN[k % COIN.size()])
		else:
			_round(c.x, c.y, 0.032, 0.006, COIN[k % COIN.size()], y)
	_light(s.x, CRACK_Y, s.y + 0.5, "still", CRACK, CRACK_LIGHT.x, CRACK_LIGHT.y)
	spots.lantern = { "at": W(s.x, STONE_H, s.y), "r": STONE_R }
	spots.rope_below = rope_below()
	var bucket := Vector2(8.7, 19.5)
	_ob(Vector3(bucket.x, 0.16, bucket.y), Vector3(0.32, 0.26, 0.3), Vector3(PI / 2.0 - 0.2, -0.7, 0), "#3e3226")
	for k in 2:
		_ob(Vector3(bucket.x - 0.02, 0.16 + 0.07 * (k * 2 - 1), bucket.y), Vector3(0.34, 0.03, 0.32), Vector3(PI / 2.0 - 0.2, -0.7, 0), IRON)
	_ob(Vector3(2.4, SILT_TOP + 0.02, 21.3), Vector3(0.9, 0.03, 0.05), Vector3(0, -0.4, -0.05), ROTTEN)
	_ob(Vector3(8.4, SILT_TOP + 0.03, 21.6), Vector3(0.12, 0.06, 0.1), Vector3(0, -0.6, -PI / 2.0), "#7a7c76")
	var north := { "occ": g, "line": [2.0, o.y + CISTERN.position.y] }
	var west := { "occ": g, "line": [1.0, o.x + CISTERN.position.x] }
	var nz := CISTERN.position.y
	var wx := CISTERN.position.x
	for x: float in [2.0, 3.6, 5.2]:
		_ob(Vector3(x, 1.2, nz + 0.16), Vector3(0.36, 2.1, 0.01), Vector3.ZERO, SEEP, north)
		_ob(Vector3(x - 0.1, 1.6, nz + 0.17), Vector3(0.12, 1.4, 0.01), Vector3.ZERO, "#2a3a30", north)
	for z: float in [nz + 1.6, nz + 8.4]:
		_ob(Vector3(wx + 0.16, 1.2, z), Vector3(0.01, 2.1, 0.36), Vector3.ZERO, SEEP, west)
	for t: Array in TIDE_ON_THE_WALLS:
		var y: float = t[0]
		_ob(Vector3((wx + ARCH_WEST) / 2.0 + 0.1, y, nz + 0.153), Vector3(ARCH_WEST - wx - 0.3, 0.03, 0.006), Vector3(0, 0, 0.002), String(t[1]), north)
		_ob(Vector3(wx + 0.153, y, CISTERN.get_center().y), Vector3(0.006, 0.03, CISTERN.size.y - 0.4), Vector3.ZERO, String(t[1]), west)
	for k in 3:
		_ob(Vector3(2.5 + k * 1.3, 2.35, nz + 0.2), Vector3(0.5, 0.18, 0.08), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), "#3e3a34", north)


func _silt() -> void:
	var c := SILT.get_center()
	_ob(Vector3(c.x, SILT_TOP - 0.006, c.y), Vector3(SILT.size.x, 0.012, SILT.size.y), Vector3.ZERO, SILT_COL)
	for k in TIDES.size():
		var t: Array = TIDES[k]
		var at: Vector2 = t[0]
		var top := _tide_top(k)
		_round(at.x, at.y, t[1], 0.012, t[2], top - TIDE_STEP - 0.012)
		_round(at.x, at.y, float(t[1]) - TIDE_RIM, 0.012, t[3], top - 0.012)


func _tide_top(k: int) -> float:
	return SILT_TOP + TIDE_STEP * 2.0 * (k + 1)


func _silt_at(p: Vector2) -> float:
	for k in range(TIDES.size() - 1, -1, -1):
		if p.distance_to(TIDES[k][0]) < TIDES[k][1]:
			return _tide_top(k)
	return SILT_TOP


func _pool() -> void:
	for s: Array in SEEPS_UNDER:
		_round(POOL.x + float(s[0]), POOL.y + float(s[1]), s[2], WATER_H, WATER, POOL_Y - WATER_H)
	spots.pool = { "at": W(POOL.x, POOL_Y, POOL.y), "r": POOL_R * 0.6, "seeps": SEEPS_UNDER }
	(spots.water as Array).append(spots.pool.merged({ "place": "below" }))


func _arch(f: Transform3D) -> void:
	var t := MapBuilder.WALL_T
	for side: float in [-1.0, 1.0]:
		for k in 4:
			_framed(f, Vector3(0, 0.25 + k * 0.5, side * (TW / 2.0 + 0.06)), Vector3(t + 0.08, 0.48, 0.22), Vector3.ZERO, VOUSSOIR[k % 2])
	var n := 7
	for k in n:
		var a := PI * (k + 0.5) / n
		_framed(f, Vector3(0, 1.75 + sin(a) * 0.7, -cos(a) * 1.25), Vector3(t + 0.08, 0.26, 0.42), Vector3(a - PI / 2.0, 0, 0), VOUSSOIR[k % 2])
	mb.in_era(Era.BEFORE, _bricks.bind(f))
	mb.in_era(Era.PAST | Era.AFTER, _threshold.bind(f))


func _bricks(f: Transform3D) -> void:
	var half := TW / 2.0 - 0.06
	var t := MapBuilder.WALL_T
	var drops := _across(f)
	_framed(f, Vector3(0, (WALL_H - 0.03) / 2.0, 0), Vector3(t - 0.04, WALL_H - 0.03, half * 2.0), Vector3.ZERO, MORTAR, drops)
	var course := 0
	var y := 0.02
	while y < WALL_H - 0.1:
		var c := -half + (0.13 if course % 2 == 1 else 0.0)
		while c < half - 0.08:
			var l := minf(0.25, half - c)
			_framed(f, Vector3(0, y + 0.055, c + l / 2.0), Vector3(t - 0.01, 0.1, l - 0.018), Vector3.ZERO, BRICK[(course + int((c + half) * 8.0)) % BRICK.size()], drops)
			c += 0.26
		y += 0.12
		course += 1
	_fcollide(f, -t / 2.0, -TW / 2.0, t / 2.0, TW / 2.0, WALL_H, "building", { "surface": "stone" })


func _threshold(f: Transform3D) -> void:
	_framed(f, Vector3(0, 0.03, 0), Vector3(0.5, 0.03, TW - 0.1), Vector3.ZERO, "#5a554a")


func _tunnel() -> void:
	for run: Rect2 in RUNS:
		var x := run.position.x + 1.6
		while x < run.end.x - 0.8:
			if not _near_blocker(x, 1.2) and absf(x - (DOOR.x + DOOR.y) / 2.0) > 1.6:
				_shore(ReeveDress.frame([Vector2(x, run.get_center().y), EAST]), 0.0, false)
			x += SHORE_EVERY
		for k in 18:
			var p := Vector2(rng.randf_range(run.position.x + 0.5, run.end.x - 0.5), rng.randf_range(run.position.y + 0.3, run.end.y - 0.3))
			if _near_blocker(p.x, 1.6):
				continue
			_ob(Vector3(p.x, 0.04, p.y), Vector3(rng.randf_range(0.08, 0.2), 0.06, rng.randf_range(0.06, 0.16)),
				Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), RUBBLE[k % RUBBLE.size()])
	for x: float in SEEPS:
		var nz := ReeveDress.run_at(x).position.y
		_ob(Vector3(x, 1.2, nz + 0.16), Vector3(0.32, 2.1, 0.01), Vector3.ZERO, SEEP, _on_north_wall(x))
		FloorWear.stain(self, Vector2(x, nz + 0.55), Vector2(0.8, 0.5), "#1f2422")
	for x: float in NICHES:
		var nz := ReeveDress.run_at(x).position.y
		_ob(Vector3(x, 1.45, nz + 0.165), Vector3(0.34, 0.4, 0.02), Vector3.ZERO, "#16130f", _on_north_wall(x))
		mb.in_era(Era.BEFORE, _round.bind(x - 0.05, nz + 0.28, 0.025, 0.06, WAX[1], 1.27))
		mb.in_era(Era.PAST, _burning.bind(Vector3(x - 0.05, 1.27, nz + 0.28), 0.17, NICHE_LIGHT))
		_ob(Vector3(x, 1.255, nz + 0.25), Vector3(0.3, 0.02, 0.18), Vector3.ZERO, "#3e3a34")
	_ruts()


func _ruts() -> void:
	for k in 2:
		var a := DOOR.y - 1.0
		while a < RUNS[-1].end.x - 2.0:
			var l := rng.randf_range(0.6, 1.4)
			var run := ReeveDress.run_at(a)
			if not _near_blocker(a + l / 2.0, 1.4) and ReeveDress.run_at(a + l) == run:
				var z := run.position.y + 1.05 + k * 0.32
				_ob(Vector3(a + l / 2.0, FloorWear.LAID_Y + 0.004, z + rng.randf_range(-0.03, 0.03)), Vector3(l, FloorWear.LAID_H, 0.035),
					Vector3(0, rng.randf_range(-0.03, 0.03), 0), "#29241e")
			a += l + rng.randf_range(0.3, 1.1)


func _burning(at: Vector3, h: float, power: Vector2) -> void:
	_candle(at.x, at.z, at.y, 0.026, h, true)
	_light(at.x, at.y + h + 0.15, at.z, "candle", "ffb46a", power.x, power.y)


func _near_blocker(x: float, pad: float) -> bool:
	for fa: Array in FALLS + [ARCH]:
		var r := ReeveDress.footprint(ReeveDress.frame(fa), 0.0, -TW / 2.0, FALL_W, TW / 2.0)
		if x > r.position.x - pad and x < r.end.x + pad:
			return true
	return false


func _shore(f: Transform3D, a: float, lagged: bool) -> void:
	for c: float in [-TW / 2.0 + 0.24, TW / 2.0 - 0.24]:
		_fbox(f, a - 0.08, c - 0.07, a + 0.08, c + 0.07, 2.3, SHORING)
	_fbox(f, a - 0.1, -TW / 2.0 + 0.16, a + 0.1, TW / 2.0 - 0.16, 0.16, SHORING_CAP, 2.3)
	if lagged:
		for c: float in [-TW / 2.0 + 0.18, TW / 2.0 - 0.18]:
			for k in 4:
				_fbox(f, a - 0.7, c - 0.015, a + 0.7, c + 0.015, 0.2, SHORING if k % 2 == 0 else SHORING_CAP, 0.35 + k * 0.5)


func _fall(f: Transform3D) -> void:
	mb.in_era(Era.BEFORE, _fall_heap.bind(f))
	mb.in_era(Era.BEFORE, _daylight_through_the_fall.bind(f))
	mb.in_era(Era.PAST | Era.AFTER, _sound_shoring.bind(f))


func _fall_heap(f: Transform3D) -> void:
	var drops := _across(f)
	var w := TW - 0.34
	_framed(f, Vector3(FALL_W / 2.0, 1.2, 0), Vector3(FALL_W - 0.3, 2.4, w), Vector3.ZERO, EARTH[0], drops)
	for k in 26:
		var up := rng.randf_range(0.0, 1.0)
		var spread := 0.25 + (1.0 - up) * 0.9
		var p := Vector3(rng.randf_range(-spread, FALL_W + spread), 0.1 + up * 2.2, rng.randf_range(-TW / 2.0 + 0.3, TW / 2.0 - 0.3))
		var size := Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.2, 0.45), rng.randf_range(0.25, 0.55)) * (1.3 - up * 0.5)
		_framed(f, p, size, Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)),
			(RUBBLE if k % 3 != 0 else EARTH)[k % 3], drops)
	for side: float in [-1.0, 1.0]:
		var foot := -0.5 if side < 0.0 else FALL_W + 0.5
		_framed(f, Vector3(foot, 0.12, 0), Vector3(0.9, 0.3, w + 0.1), Vector3(0, 0, side * 0.35), EARTH[1], drops)
		for k in 5:
			_framed(f, Vector3(foot + side * rng.randf_range(0.3, 1.1), 0.06, rng.randf_range(-TW / 2.0 + 0.4, TW / 2.0 - 0.4)),
				Vector3(rng.randf_range(0.12, 0.3), 0.1, rng.randf_range(0.1, 0.25)), Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, -0.2),
				RUBBLE[k % RUBBLE.size()], drops)
	_framed(f, Vector3(FALL_W - 0.3, 1.0, TW / 2.0 - 0.3), Vector3(0.14, 2.2, 0.14), Vector3(0.0, 0.0, -0.45), ROTTEN, drops)
	_framed(f, Vector3(0.2, 1.9, 0), Vector3(0.16, 0.14, 2.3), Vector3(0.5, -0.3, 0.0), ROTTEN, drops)
	_framed(f, Vector3(-0.35, 0.5, -TW / 2.0 + 0.35), Vector3(0.14, 1.1, 0.14), Vector3(0.2, 0.0, 0.9), SHORING, drops)
	_fcollide(f, 0.0, -TW / 2.0 + 0.15, FALL_W, TW / 2.0 - 0.15, WALL_H, "stone")


func _daylight_through_the_fall(f: Transform3D) -> void:
	var at := f * Vector3(FALL_W / 2.0 - 0.3, WALL_H - 0.1, 0)
	_light(at.x, at.y, at.z, "still", CRACK, FALL_LIGHT.x, FALL_LIGHT.y)
	for k in 4:
		_framed(f, Vector3(FALL_W - 0.4 - k * 0.4, WALL_H - 0.25 - 0.1 * (k % 2), -TW / 2.0 + 0.6 + k * 0.35), Vector3(0.02, 0.5 + 0.15 * k, 0.02),
			Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), "#3a3020")


func _sound_shoring(f: Transform3D) -> void:
	for a: float in [0.35, FALL_W - 0.35]:
		_shore(f, a, true)


func _strongroom_door() -> void:
	mb.in_era(Era.BEFORE, _plastered)
	mb.in_era(Era.PAST | Era.AFTER, _open_door)


func _door_wall_z() -> float:
	return ReeveDress.run_at((DOOR.x + DOOR.y) / 2.0).position.y


func _plastered() -> void:
	var t := MapBuilder.WALL_T
	var z := _door_wall_z()
	mb.piece("wall", g, R(DOOR.x, z - t / 2.0, DOOR.y, z + t / 2.0), WALL_H, String(mb.layout.buildings[g].look.wall), 0.0,
		{ "line": [2.0, o.y + z], "ends_hidden": true })
	var skin := _on_north_wall(DOOR.x)
	_ob(Vector3((DOOR.x + DOOR.y) / 2.0, 1.2, z + t / 2.0 + 0.03), Vector3(DOOR.y - DOOR.x + 0.3, 2.3, 0.02), Vector3.ZERO, PLASTER, skin)
	_ob(Vector3(DOOR.x + 0.6, 1.3, z + t / 2.0 + 0.045), Vector3(0.015, 0.9, 0.01), Vector3(0, 0, 0.35), "#2e2a24", skin)
	_ob(Vector3(DOOR.x + 0.85, 0.75, z + t / 2.0 + 0.045), Vector3(0.012, 0.4, 0.01), Vector3(0, 0, -0.5), "#2e2a24", skin)
	mb.box(R(DOOR.x, z - t / 2.0, DOOR.y, z + t / 2.0), WALL_H, "building", { "surface": "stone" })


func _open_door() -> void:
	var z := _door_wall_z()
	var t := MapBuilder.WALL_T
	for x: float in [DOOR.x + 0.09, DOOR.y - 0.09]:
		_box(x - 0.09, z - t / 2.0 - 0.02, x + 0.09, z + t / 2.0 + 0.02, 2.2, OAK_OLD, 0.0, "doorpost")
	_box(DOOR.x, z - t / 2.0 - 0.02, DOOR.y, z + t / 2.0 + 0.02, 0.2, OAK_OLD, 2.2, "doorpost")
	mb.piece("wall", g, R(DOOR.x, z - t / 2.0, DOOR.y, z + t / 2.0), WALL_H - 2.4, String(mb.layout.buildings[g].look.wall), 2.4,
		{ "line": [2.0, o.y + z], "ends_hidden": true })
	_ob(Vector3((DOOR.x + DOOR.y) / 2.0, 0.02, z), Vector3(DOOR.y - DOOR.x - 0.3, 0.04, t + 0.2), Vector3.ZERO, "#5a554a")
	var hinge := Vector2(DOOR.x + 0.2, z - t / 2.0 - 0.05)
	var leaf := DOOR.y - DOOR.x - 0.38
	var yaw := PI / 2.0 - 0.18
	var along := Vector2(cos(yaw), -sin(yaw))
	var mid := hinge + along * (leaf / 2.0)
	_ob(Vector3(mid.x, 1.06, mid.y), Vector3(leaf, 2.1, 0.08), Vector3(0, yaw, 0), OAK_OLD)
	for y: float in [0.35, 1.06, 1.77]:
		_ob(Vector3(mid.x, y, mid.y), Vector3(leaf + 0.01, 0.07, 0.095), Vector3(0, yaw, 0), IRON)
		for k in 4:
			var p := hinge + along * (0.15 + k * (leaf - 0.3) / 3.0)
			_ob(Vector3(p.x, y, p.y), Vector3(0.035, 0.035, 0.11), Vector3(0, yaw, 0), "#4a4a4c")
	var ring := hinge + along * (leaf - 0.18)
	_ob(Vector3(ring.x, 1.0, ring.y), Vector3(0.1, 0.1, 0.12), Vector3(0, yaw, PI / 4.0), IRON)


func _strongroom() -> void:
	var s := STRONG
	var tb := Rect2(TABLE.position + s, TABLE.size)
	var top := TABLE_H
	_box(tb.position.x, tb.position.y, tb.end.x, tb.end.y, 0.06, OAK_OLD, top - 0.06)
	for c: Vector2 in [tb.position + Vector2(0.06, 0.06), Vector2(tb.end.x - 0.06, tb.position.y + 0.06), Vector2(tb.position.x + 0.06, tb.end.y - 0.06), tb.end - Vector2(0.06, 0.06)]:
		_box(c.x - 0.04, c.y - 0.04, c.x + 0.04, c.y + 0.04, top - 0.06, WOOD_DARK)
	_collide(tb.position.x, tb.position.y, tb.end.x, tb.end.y, top)
	for k in 5:
		_round(tb.position.x + 0.15 + k * 0.05, tb.end.y - 0.12, 0.03, 0.006, COIN[k % COIN.size()], top + 0.002 + k * 0.006)
	_ob(Vector3(tb.end.x - 0.22, top + 0.012, tb.end.y - 0.2), Vector3(0.28, 0.024, 0.2), Vector3(0, 0.25, 0), LEDGER[0])
	_ob(Vector3(tb.end.x - 0.22, top + 0.026, tb.end.y - 0.2), Vector3(0.26, 0.004, 0.18), Vector3(0, 0.25, 0), "#cfc4a6")
	_round(tb.position.x + 0.12, tb.position.y + 0.14, 0.035, 0.05, "#1a1a1c", top)
	mb.in_era(Era.BEFORE, _round.bind(tb.end.x - 0.1, tb.position.y + 0.14, 0.03, 0.04, WAX[0], top))
	mb.in_era(Era.PAST, _burning.bind(Vector3(tb.end.x - 0.1, top, tb.position.y + 0.14), 0.16, TABLE_LIGHT))
	_ob(Vector3(tb.position.x + 0.16, top + 0.08, tb.position.y + 0.16), Vector3(0.008, 0.16, 0.008), Vector3(0.3, 0, 0.4), "#d8d0bc")
	_box(s.x + 2.3, s.y + 1.1, s.x + 2.75, s.y + 1.55, 0.42, OAK_OLD)
	_collide(s.x + 2.3, s.y + 1.1, s.x + 2.75, s.y + 1.55, 0.45)
	var west := s.x + 0.15
	for y: float in [0.6, 1.2, 1.8]:
		_box(west, s.y + 1.0, west + 0.4, s.y + 4.6, 0.04, WOOD_DARK, y)
		var z := s.y + 1.1
		var k := 0
		while z < s.y + 4.4:
			var w := rng.randf_range(0.06, 0.12)
			var h := rng.randf_range(0.24, 0.34)
			_ob(Vector3(west + 0.2, y + 0.04 + h / 2.0, z + w / 2.0), Vector3(0.28, h, w), Vector3(rng.randf_range(-0.08, 0.08), 0, 0), LEDGER[k % LEDGER.size()])
			z += w + rng.randf_range(0.01, 0.12)
			k += 1
	for zz: float in [s.y + 1.0, s.y + 4.6]:
		_box(west, zz - 0.03, west + 0.42, zz + 0.03, 2.0, WOOD_DARK)
	_collide(west, s.y + 1.0, west + 0.45, s.y + 4.6, 2.0)
	var sb := s + Vector2(6.9, 1.0)
	_box(sb.x - 0.35, sb.y - 0.25, sb.x + 0.35, sb.y + 0.25, 0.4, "#3a3b3e")
	_box(sb.x - 0.36, sb.y - 0.26, sb.x + 0.36, sb.y + 0.26, 0.05, IRON, 0.4)
	_ob(Vector3(sb.x, 0.25, sb.y + 0.255), Vector3(0.1, 0.12, 0.02), Vector3.ZERO, "#6a6a5e")
	_collide(sb.x - 0.36, sb.y - 0.26, sb.x + 0.36, sb.y + 0.26, 0.45)
	for k in 4:
		var p := s + Vector2(1.0 + (k % 2) * 0.55, 5.2 - floorf(k / 2.0) * 0.5)
		_ob(Vector3(p.x, 0.28, p.y), Vector3(0.5, 0.55, 0.42), Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), SACK[k % SACK.size()])
		_ob(Vector3(p.x, 0.6, p.y), Vector3(0.14, 0.12, 0.14), Vector3(0, rng.randf(), 0), SACK[(k + 1) % SACK.size()])
	_collide(s.x + 0.7, s.y + 4.4, s.x + 1.9, s.y + 5.6, 0.7)
	var tr := Rect2(TROUGH.position + s, TROUGH.size)
	_box(tr.position.x, tr.position.y, tr.end.x, tr.end.y, 0.45, "#5a564c")
	_box(tr.position.x + 0.08, tr.position.y + 0.08, tr.end.x - 0.08, tr.end.y - 0.08, 0.012, WATER, 0.4)
	_collide(tr.position.x, tr.position.y, tr.end.x, tr.end.y, 0.45)
	_ob(Vector3(tr.end.x + 0.09, 1.6, tr.get_center().y), Vector3(0.01, 2.0, 0.3), Vector3.ZERO, SEEP)
	_ob(Vector3(tr.end.x + 0.09, 2.3, tr.get_center().y), Vector3(0.04, 0.06, 0.16), Vector3.ZERO, "#3a4a40")
	_water_spot(tr, 0.4)
	spots.chest = { "at": W(tb.get_center().x, top, tb.get_center().y), "rect": R(tb.position.x, tb.position.y, tb.end.x, tb.end.y) }


func _stair(f: Transform3D) -> void:
	var c0 := -TW / 2.0 + 0.2
	var c1 := TW / 2.0 - 0.2
	var run := STAIR_LEN / STEPS
	for k in STEPS:
		_fbox(f, k * run, c0, (k + 1) * run, c1, STEP_RISE * (k + 1), STONE_STEP[k % 2], 0.0, "plinth")
		_fbox(f, (k + 1) * run - 0.05, c0, (k + 1) * run + 0.01, c1, 0.02, "#5e5a50", STEP_RISE * (k + 1) - 0.005)
	_fbox(f, STAIR_LEN, c0, STAIR_LEN + 0.15, c1, STEP_RISE * STEPS, STONE_STEP[0], 0.0, "plinth")
	_fcollide(f, 0.0, c0, STAIR_LEN + 0.15, c1, STEP_RISE * STEPS, "stone")
	for c: float in [-1.8, 1.8]:
		var at := f * Vector3(1.8, 0, c)
		_round(at.x, at.z, 0.3, 0.8, "#4a3a28", 0.0)
		_round(at.x, at.z, 0.31, 0.04, IRON, 0.2)
		_round(at.x, at.z, 0.31, 0.04, IRON, 0.6)
		mb.circle(o.x + at.x, o.y + at.z, 0.32, 0.85, "prop", { "surface": "wood" })
	_framed(f, Vector3(-0.4, 0.05, 1.8), Vector3(0.5, 0.08, 0.5), Vector3(0, 0.4, 0), "#5a4a32")
	var foot := f * Vector3(-0.4, 0, 0)
	var land := f * Vector3(-0.75, 0, 0)
	var r := ReeveDress.footprint(f, -0.7, -TW / 2.0 + 0.3, 0.0, TW / 2.0 - 0.3)
	spots.hatch_below = { "at": W(foot.x, 0, foot.z), "rect": R(r.position.x, r.position.y, r.end.x, r.end.y), "land": W(land.x, 0, land.z),
		"way": [_wf(f, STAIR_LEN - 0.5, STEP_RISE * STEPS), _wf(f, 0.2, 0.1), W(land.x, 0, land.z)] }


func _wf(f: Transform3D, a: float, y: float) -> Vector3:
	var p := f * Vector3(a, 0, 0)
	return W(p.x, y, p.z)


func _puddles() -> void:
	for p: Array in PUDDLES:
		var c: Vector2 = p[0]
		var r: float = p[1]
		for k in 3:
			var off := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.15)) * r
			_round(c.x + off.x, c.y + off.y, r * rng.randf_range(0.55, 0.8), WATER_H, WATER, PUDDLE_Y)
		(spots.water as Array).append({ "at": W(c.x, PUDDLE_Y, c.y), "r": r * 0.6, "place": "below" })
		_light(c.x, CRACK_Y, c.y - 0.2, "still", CRACK, CRACK_LIGHT.x, CRACK_LIGHT.y)
		var nz := ReeveDress.run_at(c.x, c.y).position.y
		_ob(Vector3(c.x, 1.6, nz + 0.16), Vector3(0.22, 1.8, 0.01), Vector3.ZERO, SEEP, _on_north_wall(c.x))


func rope_below() -> Dictionary:
	var land := W(ROPE_AT.x - 0.8, 0, ROPE_AT.y + 0.8)
	return { "at": W(ROPE_AT.x, 0, ROPE_AT.y), "rect": R(ROPE_AT.x - 0.25, ROPE_AT.y - 0.25, ROPE_AT.x + 0.25, ROPE_AT.y + 0.25), "land": land,
		"way": [W(ROPE_AT.x, 2.6, ROPE_AT.y), W(ROPE_AT.x - 0.15, 0.0, ROPE_AT.y + 0.2), land] }
