class_name ReeveDress
extends ChapelDress

const WALL_H := 2.6
const WATER := "#121918"
const WATER_Y := 0.07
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
const STONE_AT := Vector2(73.4, 7.2)
const STONE_R := 0.5
const STONE_H := 0.32
const ROPE_AT := Vector2(73.95, 7.65)
const ARCH_X := 71.0
const TUNNEL := Vector2(6.0, 8.4)
const TUNNEL_Z := Vector2(6.0, 8.4)
const FALLS := [28.0, 50.0]
const FALL_W := 2.0
const DOOR := Vector2(39.0, 41.0)
const TABLE := Rect2(39.35, 1.0, 1.3, 0.75)
const TABLE_H := 0.5
const TROUGH := Rect2(43.0, 3.2, 0.75, 1.6)
const STAIR_FOOT := 5.0
const STAIR_TOP := 1.3
const STEPS := 8
const STEP_RISE := 0.25
const SHORE_EVERY := 3.5
const NICHE_LIGHT := Vector2(1.6, 4.0)
const CRACK := "9fb2c0"
const CRACK_LIGHT := Vector2(1.4, 3.4)
const CRACK_Y := 1.9
const FALL_LIGHT := Vector2(2.4, 5.5)
const TABLE_LIGHT := Vector2(2.0, 4.5)
const PUDDLES := [[Vector2(60.5, 7.35), 0.75, "pocket_arch"], [Vector2(46.0, 6.95), 0.7, "pocket_mid"], [Vector2(16.0, 7.4), 0.8, "pocket_stair"]]
const ZONES := { "cistern": Vector2(76.5, 7.0), "pocket_arch": Vector2(62.0, 7.2), "pocket_mid": Vector2(40.0, 7.2),
	"strongroom": Vector2(40.0, 3.4), "pocket_stair": Vector2(14.0, 7.2) }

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
	FloorWear.rooms(d, mb_.layout.buildings[key], {}, 0.4, [Rect2(71, 2, 9, 10)])
	d._cistern()
	d._arch()
	d._tunnel()
	for x: float in FALLS:
		d._fall(x)
	d._strongroom_door()
	d._strongroom()
	d._stair()
	d._puddles()
	mb_.quest.reeve_way = d.spots


func _water_spot(rect: Rect2, y: float) -> void:
	var c := rect.get_center()
	(spots.water as Array).append({ "at": W(c.x, y, c.y), "rect": R(rect.position.x, rect.position.y, rect.end.x, rect.end.y), "place": "below" })


func _on_tunnel_wall() -> Dictionary:
	return { "occ": g, "line": [2.0, o.y + TUNNEL_Z.x] }


func _cistern() -> void:
	var pool := Rect2(71.15, 2.15, 8.7, 9.7)
	_ob(Vector3(pool.get_center().x, WATER_Y, pool.get_center().y), Vector3(pool.size.x, WATER_H, pool.size.y), Vector3.ZERO, WATER)
	_water_spot(pool, WATER_Y)
	var s := STONE_AT
	_round(s.x, s.y, STONE_R + 0.08, 0.1, "#4e4a42", 0.0)
	_round(s.x, s.y, STONE_R, STONE_H, "#5e594f", 0.0)
	_round(s.x, s.y, STONE_R - 0.06, 0.02, "#6a6458", STONE_H)
	mb.circle(o.x + s.x, o.y + s.y, STONE_R + 0.05, STONE_H + 0.1, "stone")
	for k in 4:
		var a := TAU * k / 4.0 + 0.5
		_ob(Vector3(s.x + cos(a) * 0.36, STONE_H + 0.025, s.y + sin(a) * 0.36), Vector3(0.1, 0.03, 0.06), Vector3(0, -a, 0), "#2e4a3a")
	for k in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.7, 3.2)
		var c := s + Vector2(cos(a), sin(a)) * r
		if not Rect2(71.4, 2.4, 8.2, 9.2).has_point(c):
			continue
		var y := WATER_Y + WATER_H / 2.0 + 0.004
		if k % 3 == 0:
			_ob(Vector3(c.x, y + 0.012, c.y), Vector3(0.06, 0.008, 0.06), Vector3(rng.randf_range(0.3, 0.6), rng.randf() * TAU, 0), COIN[k % COIN.size()])
		else:
			_round(c.x, c.y, 0.032, 0.006, COIN[k % COIN.size()], y)
	spots.lantern = { "at": W(s.x, STONE_H, s.y), "r": STONE_R }
	spots.rope_below = rope_below()
	var bucket := Vector2(77.6, 4.1)
	_ob(Vector3(bucket.x, 0.16, bucket.y), Vector3(0.32, 0.26, 0.3), Vector3(PI / 2.0 - 0.2, 0.7, 0), "#3e3226")
	for k in 2:
		_ob(Vector3(bucket.x + 0.02, 0.16 + 0.07 * (k * 2 - 1), bucket.y), Vector3(0.34, 0.03, 0.32), Vector3(PI / 2.0 - 0.2, 0.7, 0), IRON)
	_ob(Vector3(78.6, WATER_Y + 0.02, 10.3), Vector3(0.9, 0.03, 0.05), Vector3(0, 0.4, 0.05), ROTTEN)
	_ob(Vector3(72.6, WATER_Y + 0.03, 10.6), Vector3(0.12, 0.06, 0.1), Vector3(0, 0.6, PI / 2.0), "#7a7c76")
	var north := { "occ": g, "line": [2.0, o.y + 2.0] }
	var west := { "occ": g, "line": [1.0, o.x + 71.0] }
	for x: float in [73.6, 75.9, 78.4]:
		_ob(Vector3(x, 1.2, 2.16), Vector3(0.36, 2.1, 0.01), Vector3.ZERO, SEEP, north)
		_ob(Vector3(x + 0.1, 1.6, 2.17), Vector3(0.12, 1.4, 0.01), Vector3.ZERO, "#2a3a30", north)
	for z: float in [3.6, 10.4]:
		_ob(Vector3(71.16, 1.2, z), Vector3(0.01, 2.1, 0.36), Vector3.ZERO, SEEP, west)
	for k in 6:
		_ob(Vector3(72.0 + k * 1.3, 2.35, 2.2), Vector3(0.5, 0.18, 0.08), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), "#3e3a34", north)


func _arch() -> void:
	var x := ARCH_X
	var z0 := TUNNEL_Z.x
	var z1 := TUNNEL_Z.y
	var t := MapBuilder.WALL_T
	for side: float in [-1.0, 1.0]:
		var jz := z0 - 0.06 if side < 0.0 else z1 + 0.06
		for k in 4:
			_ob(Vector3(x, 0.25 + k * 0.5, jz), Vector3(t + 0.08, 0.48, 0.22), Vector3.ZERO, VOUSSOIR[k % 2])
	var n := 7
	for k in n:
		var a := PI * (k + 0.5) / n
		var c := Vector2((z0 + z1) / 2.0 - cos(a) * 1.25, 1.75 + sin(a) * 0.7)
		_ob(Vector3(x, c.y, c.x), Vector3(t + 0.08, 0.26, 0.42), Vector3(a - PI / 2.0, 0, 0), VOUSSOIR[k % 2])
	mb.in_era(Era.BEFORE, _bricks.bind(x))
	mb.in_era(Era.PAST | Era.AFTER, _threshold.bind(x))


func _bricks(x: float) -> void:
	var z0 := TUNNEL_Z.x + 0.06
	var z1 := TUNNEL_Z.y - 0.06
	var t := MapBuilder.WALL_T
	var drops := { "occ": g, "line": [1.0, o.x + x] }
	_ob(Vector3(x, (WALL_H - 0.03) / 2.0, (z0 + z1) / 2.0), Vector3(t - 0.04, WALL_H - 0.03, z1 - z0), Vector3.ZERO, MORTAR, drops)
	var course := 0
	var y := 0.02
	while y < WALL_H - 0.1:
		var z := z0 + (0.13 if course % 2 == 1 else 0.0)
		while z < z1 - 0.08:
			var l := minf(0.25, z1 - z)
			_ob(Vector3(x, y + 0.055, z + l / 2.0), Vector3(t - 0.01, 0.1, l - 0.018), Vector3.ZERO, BRICK[(course + int(z * 8.0)) % BRICK.size()], drops)
			z += 0.26
		y += 0.12
		course += 1
	mb.box(R(x - t / 2.0, TUNNEL_Z.x, x + t / 2.0, TUNNEL_Z.y), WALL_H, "building", { "surface": "stone" })


func _threshold(x: float) -> void:
	_ob(Vector3(x, 0.03, (TUNNEL_Z.x + TUNNEL_Z.y) / 2.0), Vector3(0.5, 0.03, TUNNEL_Z.y - TUNNEL_Z.x - 0.1), Vector3.ZERO, "#5a554a")


func _tunnel() -> void:
	var x := TUNNEL.x + 1.6
	while x < ARCH_X - 0.8:
		if not _near_fall(x, 1.2) and absf(x - (DOOR.x + DOOR.y) / 2.0) > 1.6:
			_shore(x, false)
		x += SHORE_EVERY
	for k in 18:
		var p := Vector2(rng.randf_range(TUNNEL.x + 0.5, ARCH_X - 0.5), rng.randf_range(TUNNEL_Z.x + 0.3, TUNNEL_Z.y - 0.3))
		if _near_fall(p.x, 1.6):
			continue
		_ob(Vector3(p.x, 0.04, p.y), Vector3(rng.randf_range(0.08, 0.2), 0.06, rng.randf_range(0.06, 0.16)),
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), RUBBLE[k % RUBBLE.size()])
	var wall := _on_tunnel_wall()
	for x2: float in [12.0, 22.5, 34.0, 57.0, 66.5]:
		_ob(Vector3(x2, 1.2, TUNNEL_Z.x + 0.16), Vector3(0.32, 2.1, 0.01), Vector3.ZERO, SEEP, wall)
		FloorWear.stain(self, Vector2(x2, TUNNEL_Z.x + 0.55), Vector2(0.8, 0.5), "#1f2422")
	for x2: float in [19.0, 45.5, 63.0]:
		_ob(Vector3(x2, 1.45, TUNNEL_Z.x + 0.165), Vector3(0.34, 0.4, 0.02), Vector3.ZERO, "#16130f", wall)
		mb.in_era(Era.BEFORE, _round.bind(x2 + 0.05, TUNNEL_Z.x + 0.28, 0.025, 0.06, WAX[1], 1.27))
		mb.in_era(Era.PAST, _burning.bind(Vector3(x2 + 0.05, 1.27, TUNNEL_Z.x + 0.28), 0.17, NICHE_LIGHT))
		_ob(Vector3(x2, 1.255, TUNNEL_Z.x + 0.25), Vector3(0.3, 0.02, 0.18), Vector3.ZERO, "#3e3a34")
	for k in 2:
		var z := TUNNEL_Z.x + 1.05 + k * 0.32
		var a := DOOR.x + 1.0
		while a > TUNNEL.x + 2.0:
			var l := rng.randf_range(0.6, 1.4)
			if not _near_fall(a - l / 2.0, 1.4):
				_ob(Vector3(a - l / 2.0, FloorWear.LAID_Y + 0.004, z + rng.randf_range(-0.03, 0.03)), Vector3(l, FloorWear.LAID_H, 0.035),
					Vector3(0, rng.randf_range(-0.03, 0.03), 0), "#29241e")
			a -= l + rng.randf_range(0.3, 1.1)


func _burning(at: Vector3, h: float, power: Vector2) -> void:
	_candle(at.x, at.z, at.y, 0.026, h, true)
	_light(at.x, at.y + h + 0.15, at.z, "ffb46a", power.x, power.y)


func _near_fall(x: float, pad: float) -> bool:
	for f: float in FALLS:
		if x > f - pad and x < f + FALL_W + pad:
			return true
	return false


func _shore(x: float, lagged: bool) -> void:
	for z: float in [TUNNEL_Z.x + 0.24, TUNNEL_Z.y - 0.24]:
		_box(x - 0.08, z - 0.07, x + 0.08, z + 0.07, 2.3, SHORING)
	_box(x - 0.1, TUNNEL_Z.x + 0.16, x + 0.1, TUNNEL_Z.y - 0.16, 0.16, SHORING_CAP, 2.3)
	if lagged:
		for z: float in [TUNNEL_Z.x + 0.18, TUNNEL_Z.y - 0.18]:
			for k in 4:
				_box(x - 0.7, z - 0.015, x + 0.7, z + 0.015, 0.2, SHORING if k % 2 == 0 else SHORING_CAP, 0.35 + k * 0.5)


func _fall(x0: float) -> void:
	mb.in_era(Era.BEFORE, _fall_heap.bind(x0))
	mb.in_era(Era.BEFORE, _daylight_through_the_fall.bind(x0))
	mb.in_era(Era.PAST | Era.AFTER, _sound_shoring.bind(x0))


func _fall_heap(x0: float) -> void:
	var x1 := x0 + FALL_W
	var drops := { "occ": g, "line": [1.0, o.x + x1] }
	var zc := (TUNNEL_Z.x + TUNNEL_Z.y) / 2.0
	var w := TUNNEL_Z.y - TUNNEL_Z.x - 0.34
	_ob(Vector3((x0 + x1) / 2.0, 1.2, zc), Vector3(FALL_W - 0.3, 2.4, w), Vector3.ZERO, EARTH[0], drops)
	for k in 26:
		var up := rng.randf_range(0.0, 1.0)
		var spread := 0.25 + (1.0 - up) * 0.9
		var p := Vector3(rng.randf_range(x0 - spread, x1 + spread), 0.1 + up * 2.2, rng.randf_range(TUNNEL_Z.x + 0.3, TUNNEL_Z.y - 0.3))
		var size := Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.2, 0.45), rng.randf_range(0.25, 0.55)) * (1.3 - up * 0.5)
		_ob(p, size, Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)),
			(RUBBLE if k % 3 != 0 else EARTH)[k % 3], drops)
	for side: float in [-1.0, 1.0]:
		var foot := x0 - 0.5 if side < 0.0 else x1 + 0.5
		_ob(Vector3(foot, 0.12, zc), Vector3(0.9, 0.3, w + 0.1), Vector3(0, 0, side * 0.35), EARTH[1], drops)
		for k in 5:
			_ob(Vector3(foot + side * rng.randf_range(0.3, 1.1), 0.06, rng.randf_range(TUNNEL_Z.x + 0.4, TUNNEL_Z.y - 0.4)),
				Vector3(rng.randf_range(0.12, 0.3), 0.1, rng.randf_range(0.1, 0.25)), Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0.2),
				RUBBLE[k % RUBBLE.size()], drops)
	_ob(Vector3(x0 + 0.3, 1.0, TUNNEL_Z.y - 0.3), Vector3(0.14, 2.2, 0.14), Vector3(0.0, 0.0, 0.45), ROTTEN, drops)
	_ob(Vector3(x1 - 0.2, 1.9, zc), Vector3(0.16, 0.14, 2.3), Vector3(0.5, 0.3, 0.0), ROTTEN, drops)
	_ob(Vector3(x1 + 0.35, 0.5, TUNNEL_Z.x + 0.35), Vector3(0.14, 1.1, 0.14), Vector3(0.2, 0.0, -0.9), SHORING, drops)
	mb.box(R(x0, TUNNEL_Z.x + 0.15, x1, TUNNEL_Z.y - 0.15), WALL_H, "stone")


func _daylight_through_the_fall(x0: float) -> void:
	_light(x0 + FALL_W / 2.0 + 0.3, WALL_H - 0.1, (TUNNEL_Z.x + TUNNEL_Z.y) / 2.0, CRACK, FALL_LIGHT.x, FALL_LIGHT.y)
	for k in 4:
		_ob(Vector3(x0 + 0.4 + k * 0.4, WALL_H - 0.25 - 0.1 * (k % 2), TUNNEL_Z.x + 0.6 + k * 0.35), Vector3(0.02, 0.5 + 0.15 * k, 0.02),
			Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), "#3a3020")


func _sound_shoring(x0: float) -> void:
	for x: float in [x0 + 0.35, x0 + FALL_W - 0.35]:
		_shore(x, true)


func _strongroom_door() -> void:
	mb.in_era(Era.BEFORE, _plastered)
	mb.in_era(Era.PAST | Era.AFTER, _open_door)


func _plastered() -> void:
	var t := MapBuilder.WALL_T
	var z := TUNNEL_Z.x
	mb.piece("wall", g, R(DOOR.x, z - t / 2.0, DOOR.y, z + t / 2.0), WALL_H, String(mb.layout.buildings[g].look.wall), 0.0,
		{ "line": [2.0, o.y + z], "ends_hidden": true })
	var skin := _on_tunnel_wall()
	_ob(Vector3((DOOR.x + DOOR.y) / 2.0, 1.2, z + t / 2.0 + 0.03), Vector3(DOOR.y - DOOR.x + 0.3, 2.3, 0.02), Vector3.ZERO, PLASTER, skin)
	_ob(Vector3(DOOR.x + 0.6, 1.3, z + t / 2.0 + 0.045), Vector3(0.015, 0.9, 0.01), Vector3(0, 0, 0.35), "#2e2a24", skin)
	_ob(Vector3(DOOR.x + 0.85, 0.75, z + t / 2.0 + 0.045), Vector3(0.012, 0.4, 0.01), Vector3(0, 0, -0.5), "#2e2a24", skin)
	mb.box(R(DOOR.x, z - t / 2.0, DOOR.y, z + t / 2.0), WALL_H, "building", { "surface": "stone" })


func _open_door() -> void:
	var z := TUNNEL_Z.x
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
	var tb := TABLE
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
	_box(38.3, 1.1, 38.75, 1.55, 0.42, OAK_OLD)
	_collide(38.3, 1.1, 38.75, 1.55, 0.45)
	var west := 36.15
	for y: float in [0.6, 1.2, 1.8]:
		_box(west, 1.0, west + 0.4, 4.6, 0.04, WOOD_DARK, y)
		var z := 1.1
		var k := 0
		while z < 4.4:
			var w := rng.randf_range(0.06, 0.12)
			var h := rng.randf_range(0.24, 0.34)
			_ob(Vector3(west + 0.2, y + 0.04 + h / 2.0, z + w / 2.0), Vector3(0.28, h, w), Vector3(rng.randf_range(-0.08, 0.08), 0, 0), LEDGER[k % LEDGER.size()])
			z += w + rng.randf_range(0.01, 0.12)
			k += 1
	for zz: float in [1.0, 4.6]:
		_box(west, zz - 0.03, west + 0.42, zz + 0.03, 2.0, WOOD_DARK)
	_collide(west, 1.0, west + 0.45, 4.6, 2.0)
	var sb := Vector2(42.9, 1.0)
	_box(sb.x - 0.35, sb.y - 0.25, sb.x + 0.35, sb.y + 0.25, 0.4, "#3a3b3e")
	_box(sb.x - 0.36, sb.y - 0.26, sb.x + 0.36, sb.y + 0.26, 0.05, IRON, 0.4)
	_ob(Vector3(sb.x, 0.25, sb.y + 0.255), Vector3(0.1, 0.12, 0.02), Vector3.ZERO, "#6a6a5e")
	_collide(sb.x - 0.36, sb.y - 0.26, sb.x + 0.36, sb.y + 0.26, 0.45)
	for k in 4:
		var p := Vector2(37.0 + (k % 2) * 0.55, 5.2 - floorf(k / 2.0) * 0.5)
		_ob(Vector3(p.x, 0.28, p.y), Vector3(0.5, 0.55, 0.42), Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), SACK[k % SACK.size()])
		_ob(Vector3(p.x, 0.6, p.y), Vector3(0.14, 0.12, 0.14), Vector3(0, rng.randf(), 0), SACK[(k + 1) % SACK.size()])
	_collide(36.7, 4.4, 37.9, 5.6, 0.7)
	var tr := TROUGH
	_box(tr.position.x, tr.position.y, tr.end.x, tr.end.y, 0.45, "#5a564c")
	_box(tr.position.x + 0.08, tr.position.y + 0.08, tr.end.x - 0.08, tr.end.y - 0.08, 0.012, WATER, 0.4)
	_collide(tr.position.x, tr.position.y, tr.end.x, tr.end.y, 0.45)
	_ob(Vector3(43.84, 1.6, tr.get_center().y), Vector3(0.01, 2.0, 0.3), Vector3.ZERO, SEEP)
	_ob(Vector3(43.84, 2.3, tr.get_center().y), Vector3(0.04, 0.06, 0.16), Vector3.ZERO, "#3a4a40")
	_water_spot(tr, 0.4)
	spots.chest = { "at": W(tb.get_center().x, top, tb.get_center().y), "rect": R(tb.position.x, tb.position.y, tb.end.x, tb.end.y) }


func _stair() -> void:
	var z0 := TUNNEL_Z.x + 0.2
	var z1 := TUNNEL_Z.y - 0.2
	var run := (STAIR_FOOT - STAIR_TOP) / STEPS
	for k in STEPS:
		var x := STAIR_FOOT - (k + 1) * run
		_box(x, z0, x + run, z1, STEP_RISE * (k + 1), STONE_STEP[k % 2], 0.0, "plinth")
		_box(x - 0.01, z0, x + 0.05, z1, 0.02, "#5e5a50", STEP_RISE * (k + 1) - 0.005)
	_box(1.15, z0, STAIR_TOP, z1, STEP_RISE * STEPS, STONE_STEP[0], 0.0, "plinth")
	mb.box(R(1.15, z0, STAIR_FOOT, z1), STEP_RISE * STEPS, "stone")
	for z: float in [5.4, 9.0]:
		_round(3.2, z, 0.3, 0.8, "#4a3a28", 0.0)
		_round(3.2, z, 0.31, 0.04, IRON, 0.2)
		_round(3.2, z, 0.31, 0.04, IRON, 0.6)
		mb.circle(o.x + 3.2, o.y + z, 0.32, 0.85, "prop", { "surface": "wood" })
	_ob(Vector3(5.4, 0.05, 9.0), Vector3(0.5, 0.08, 0.5), Vector3(0, 0.4, 0), "#5a4a32")
	var foot := Vector2(STAIR_FOOT + 0.4, (TUNNEL_Z.x + TUNNEL_Z.y) / 2.0)
	var land := W(foot.x + 0.35, 0, foot.y)
	spots.hatch_below = { "at": W(foot.x, 0, foot.y), "rect": R(STAIR_FOOT, TUNNEL_Z.x + 0.3, foot.x + 0.3, TUNNEL_Z.y - 0.3), "land": land,
		"way": [W(STAIR_TOP + 0.5, STEP_RISE * STEPS, foot.y), W(STAIR_FOOT - 0.2, 0.1, foot.y), land] }


func _puddles() -> void:
	for p: Array in PUDDLES:
		var c: Vector2 = p[0]
		var r: float = p[1]
		for k in 3:
			var off := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.15)) * r
			_round(c.x + off.x, c.y + off.y, r * rng.randf_range(0.55, 0.8), WATER_H, WATER, PUDDLE_Y)
		(spots.water as Array).append({ "at": W(c.x, PUDDLE_Y, c.y), "r": r * 0.6, "place": "below" })
		_light(c.x, CRACK_Y, c.y - 0.2, CRACK, CRACK_LIGHT.x, CRACK_LIGHT.y)
		_ob(Vector3(c.x, 1.6, TUNNEL_Z.x + 0.16), Vector3(0.22, 1.8, 0.01), Vector3.ZERO, SEEP, _on_tunnel_wall())


func rope_below() -> Dictionary:
	var land := W(74.75, 0, 8.45)
	return { "at": W(ROPE_AT.x, 0, ROPE_AT.y), "rect": R(ROPE_AT.x - 0.25, ROPE_AT.y - 0.25, ROPE_AT.x + 0.25, ROPE_AT.y + 0.25), "land": land,
		"way": [W(ROPE_AT.x, 2.6, ROPE_AT.y), W(ROPE_AT.x + 0.15, 0.0, ROPE_AT.y + 0.2), land] }
