class_name InnDress
extends ChapelDress

const OAK := "#6b5236"
const OAK_PALE := "#7a5c3a"
const PEWTER := "#8a8c86"
const BRASS := "#8a7040"
const CLAY := "#b8ad90"
const BREAD := "#a8743a"
const BONE := "#e3dac4"
const CLOTH := "#cfc6b0"
const HEARTH_STONE := "#6e665a"
const GLOW := "#6fe8d8"
const FLAME_HEART := 0.15
const FIRELIGHT := "ff8a3a"
const SPILT := "#1e160e"
const CANDLELIGHT := "ffb060"
const SEEP := "#262b28"
const SEEP_POOL := "#1d2224"
const BOTTLES := ["#2f4a32", "#3a2a1a", "#4a3220", "#5a6a5c", "#26382a"]
const STAIRWELL_TREADS_IN_VIEW := 5
const KITCHEN_STACK_CORNER := Vector2(18.9, 18.8)


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 31
	d._bar()
	d._back_shelf()
	d._tally()
	d._hearth()
	d._tables()
	mb_.in_era(Era.PRESENT, d._regular)
	d._taproom_odds()
	d._room_list()
	d._wake_room()
	d._kitchen()
	d._stair()
	d._sign()
	d.g = "V"
	d._yard()
	d.g = "G"
	d._round_back()
	d.g = key
	d._fires()
	d._inn_floors()


static func cellar(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 37
	d._cellar_stair()
	d._cellar_casks()
	d._cellar_stores()
	d._brewhouse()
	d._cellar_lived_in()


static func passage(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 41
	d._passage()
	d._passage_damp()


static func upstairs(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := InnDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 43
	d._stairhead()
	d._landing()
	d._shared_room()
	d._smiths_room()
	d._innkeeper()
	d._dead_guest()
	d._maids_room()
	d._linen()
	d._shut_room()
	d._vigil()
	d._upstairs_floors()


const LINEN := "#d8d0bc"
const ROOMS_LET := 6
const KEYS_LEFT_ON_THE_BOARD := [0, 4]
const TICKING := "#b8ad90"
const WOOL := ["#6a3a2a", "#4a5a6a", "#6a6a4a", "#5a4a6a"]


func _bed(x0: float, z0: float, x1: float, z1: float, head: String, made := true, wool := "#6a3a2a") -> void:
	_box(x0, z0, x1, z1, 0.32, WOOD)
	_box(x0 + 0.04, z0 + 0.04, x1 - 0.04, z1 - 0.04, 0.14, TICKING, 0.32)
	var hx := { "n": 0.0, "s": 0.0, "e": 1.0, "w": -1.0 }[head] as float
	var hz := { "n": -1.0, "s": 1.0, "e": 0.0, "w": 0.0 }[head] as float
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var lx := x1 - x0
	var lz := z1 - z0
	_ob(Vector3(cx + hx * (lx / 2.0 - 0.3), 0.52, cz + hz * (lz / 2.0 - 0.3)), Vector3(0.45 if hx != 0.0 else lx - 0.3, 0.1, lz - 0.3 if hx != 0.0 else 0.4),
		Vector3.ZERO, LINEN)
	var k := 0.62 if made else 0.3
	var bc := Vector3(cx - hx * lx * (1.0 - k) / 2.0, 0.49, cz - hz * lz * (1.0 - k) / 2.0)
	_ob(bc, Vector3(lx * (k if hx != 0.0 else 1.0) + 0.06, 0.05, lz * (k if hz != 0.0 else 1.0) + 0.06), Vector3.ZERO, wool)
	var hb := Vector3(cx + hx * lx / 2.0, 0.5, cz + hz * lz / 2.0)
	_ob(hb, Vector3(0.07 if hx != 0.0 else lx + 0.06, 1.0, lz + 0.06 if hx != 0.0 else 0.07), Vector3.ZERO, WOOD_DARK)
	_collide(x0, z0, x1, z1, 0.55)


func _chest(cx: float, cz: float, along_x := true, lid := false) -> void:
	var w := 0.9 if along_x else 0.5
	var dpt := 0.5 if along_x else 0.9
	_box(cx - w / 2.0, cz - dpt / 2.0, cx + w / 2.0, cz + dpt / 2.0, 0.45, OAK)
	for f: float in [-0.3, 0.3]:
		_ob(Vector3(cx + (f * w if along_x else 0.0), 0.23, cz + (0.0 if along_x else f * dpt)), Vector3(0.05 if along_x else w + 0.02, 0.46, dpt + 0.02 if along_x else 0.05),
			Vector3.ZERO, IRON)
	if lid:
		_ob(Vector3(cx, 0.68, cz - (dpt / 2.0 if along_x else 0.0)) + (Vector3.ZERO if along_x else Vector3(-w / 2.0, 0, 0)),
			Vector3(w if along_x else 0.05, 0.46, 0.05 if along_x else dpt), Vector3.ZERO, OAK)
		_ob(Vector3(cx, 0.4, cz), Vector3(w - 0.12, 0.08, dpt - 0.12), Vector3(0, 0.2, 0), "#7a6a5a")
	else:
		_box(cx - w / 2.0 - 0.02, cz - dpt / 2.0 - 0.02, cx + w / 2.0 + 0.02, cz + dpt / 2.0 + 0.02, 0.06, WOOD_DARK, 0.45)
	_collide(cx - w / 2.0, cz - dpt / 2.0, cx + w / 2.0, cz + dpt / 2.0, 0.5)


func _washstand(cx: float, cz: float) -> void:
	_box(cx - 0.35, cz - 0.25, cx + 0.35, cz + 0.25, 0.05, OAK, 0.75)
	for sx: float in [-0.3, 0.3]:
		for sz: float in [-0.2, 0.2]:
			_box(cx + sx - 0.025, cz + sz - 0.025, cx + sx + 0.025, cz + sz + 0.025, 0.75, WOOD)
	_bowl(cx - 0.08, cz, 0.8)
	_jug(cx + 0.2, cz + 0.05, 0.8)
	_ob(Vector3(cx, 0.6, cz + 0.27), Vector3(0.5, 0.3, 0.02), Vector3.ZERO, LINEN)
	_collide(cx - 0.35, cz - 0.25, cx + 0.35, cz + 0.25, 0.8)


func _wardrobe(x0: float, z0: float, x1: float, z1: float, front: Vector3) -> void:
	_box(x0, z0, x1, z1, 2.0, WOOD_DARK)
	var c := Vector3((x0 + x1) / 2.0, 1.0, (z0 + z1) / 2.0) + front * (((x1 - x0) if front.x != 0.0 else (z1 - z0)) / 2.0 + 0.005)
	_ob(c, Vector3(0.012 if front.x != 0.0 else 0.02, 1.8, 0.02 if front.x != 0.0 else 0.012), Vector3.ZERO, "#1e140c")
	_collide(x0, z0, x1, z1, 2.0)


func _stairhead() -> void:
	var top := 20.58
	var run := 0.43
	var rise := 0.205
	for k in STAIRWELL_TREADS_IN_VIEW:
		var x0 := top + k * run
		_box(x0, 9.15, x0 + run, 10.3, 0.06, "#5a4030" if k % 2 == 0 else "#543c2c", -(k + 1) * rise - 0.06)
		_box(x0, 9.15, x0 + 0.03, 10.3, rise, "#3e2a1c", -(k + 1) * rise)
	_box(top + 0.1, 9.1, 26.65, 9.15, 0.02, "#2e2016", -0.02)
	for k in range(0, 15, 2):
		_box(top + 0.05 + k * 0.42, 10.34, top + 0.1 + k * 0.42, 10.39, 0.9, WOOD_DARK)
	_box(top, 10.32, 26.65, 10.42, 0.07, OAK, 0.9)
	_box(top - 0.12, 10.25, top + 0.08, 10.45, 1.15, WOOD_DARK)
	_pose([[Vector3(0, 0.38, 0), Vector3(1.6, 0.07, 0.85)], [Vector3(-0.6, 0.0, -0.3), Vector3(0.08, 0.7, 0.08)], [Vector3(0.6, 0.0, -0.3), Vector3(0.08, 0.7, 0.08)],
		[Vector3(-0.6, 0.0, 0.3), Vector3(0.08, 0.7, 0.08)], [Vector3(0.6, 0.0, 0.3), Vector3(0.08, 0.7, 0.08)]],
		Vector3(15.6, 0, 10.75), Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, 1.5), [OAK, WOOD])
	_collide(14.7, 10.3, 16.5, 11.2, 0.9)
	_chair(17.6, 10.9, Basis(Vector3.UP, 2.2) * Basis(Vector3.FORWARD, 1.5))
	_chair(19.4, 11.05, Basis(Vector3.UP, -0.8) * Basis(Vector3.RIGHT, 1.4))
	for k in 5:
		_ob(Vector3(rng.randf_range(15.5, 21.0), 0.06, rng.randf_range(9.4, 11.1)), Vector3(rng.randf_range(0.8, 1.3), 0.04, 0.14),
			Vector3(0, rng.randf() * TAU, 0), "#6a5038")
	_ob(Vector3(20.2, 1.3, 9.13), Vector3(0.6, 0.9, 0.01), Vector3(0, 0, 0.3), "#3a1612", { "occ": g, "line": [2.0, o.y + 9.0] })
	_ob(Vector3(19.9, 0.04, 9.6), Vector3(0.9, 0.004, 0.6), Vector3(0, 0.4, 0), "#2a100c")


func _landing() -> void:
	_ob(Vector3(9.0, 0.035, 10.25), Vector3(15.5, 0.01, 1.0), Vector3.ZERO, "#5a2a22")
	_ob(Vector3(9.0, 0.04, 10.25), Vector3(15.2, 0.004, 0.7), Vector3.ZERO, "#7a4a2a")
	_box(0.25, 9.95, 0.7, 10.55, 2.1, WOOD_DARK)
	_ob(Vector3(0.72, 1.75, 10.25), Vector3(0.02, 0.32, 0.32), Vector3.ZERO, "#d8d0b4")
	_ob(Vector3(0.74, 1.78, 10.22), Vector3(0.01, 0.12, 0.02), Vector3(0.6, 0, 0), "#1a1a1a")
	_ob(Vector3(0.74, 1.72, 10.28), Vector3(0.01, 0.1, 0.02), Vector3(-1.2, 0, 0), "#1a1a1a")
	_collide(0.2, 9.9, 0.75, 10.6, 2.1)
	var north_wall := { "occ": g, "line": [2.0, o.y + 9.0] }
	for lx: float in [3.5, 10.6, 17.6]:
		_ob(Vector3(lx, 1.9, 9.2), Vector3(0.14, 0.06, 0.3), Vector3.ZERO, IRON, north_wall)
		_ob(Vector3(lx, 1.78, 9.36), Vector3(0.16, 0.24, 0.16), Vector3.ZERO, "#3a3a36", north_wall)
	_light(10.6, 1.9, 9.7, "lantern", "ffc27a", 5.0, 11.0)
	for lx: float in [3.5, 17.6]:
		_light(lx, 1.9, 9.7, "lantern", "ffc27a", 4.2, 10.0)
	_light(23.4, 1.9, 10.6, "still", "ffc27a", 2.6, 7.0)


func _shared_room() -> void:
	_bed(0.4, 0.35, 1.4, 2.4, "n", true, WOOL[1])
	_bed(5.8, 0.35, 6.8, 2.4, "n", false, WOOL[2])
	_chest(3.6, 0.6, true, true)
	_washstand(8.4, 4.0)
	_rug(3.6, 4.5, 2.4, 1.6)
	_stool(1.0, 6.5)
	_light(4.5, 2.0, 4.5, "still", "a8b8d8", 3.0, 9.0)


func _smiths_room() -> void:
	_bed(9.45, 0.4, 10.7, 2.5, "n", false, "#5a4a3a")
	_box(10.85, 0.4, 11.45, 0.95, 0.58, OAK)
	_box(10.83, 0.38, 11.47, 0.97, 0.04, WOOD_DARK, 0.58)
	_collide(10.85, 0.4, 11.45, 0.95, 0.62)
	_candle(11.3, 0.55, 0.62, 0.025, 0.06)
	mb.quest.smithy_key = { "at": W(11.08, 0.63, 0.7), "rect": R(10.85, 0.4, 11.45, 0.95) }
	_chest(10.1, 3.1, true)
	_ob(Vector3(9.9, 0.5, 3.1), Vector3(0.45, 0.05, 0.05), Vector3(0, 0.3, 0), "#6b5236")
	_ob(Vector3(10.08, 0.53, 3.02), Vector3(0.09, 0.09, 0.16), Vector3(0, 0.3, 0), IRON)
	for k in 2:
		_ob(Vector3(10.35, 0.48 + k * 0.01, 3.2), Vector3(0.5, 0.02, 0.025), Vector3(0, 0.5 + k * 0.15, 0), IRON)
	for k in 2:
		_ob(Vector3(9.75 + k * 0.18, 0.48, 3.3), Vector3(0.14, 0.04, 0.22), Vector3(0, 0.4 * k, 0), "#3a2418")
	var east_wall := { "occ": g, "line": [1.0, o.x + 17.0] }
	var south_wall := { "occ": g, "line": [2.0, o.y + 9.0] }
	_ob(Vector3(16.85, 1.6, 2.2), Vector3(0.06, 0.06, 0.08), Vector3.ZERO, WOOD_DARK, east_wall)
	_ob(Vector3(16.8, 1.05, 2.2), Vector3(0.06, 1.0, 0.6), Vector3.ZERO, "#4a2e1c", east_wall)
	_ob(Vector3(16.85, 1.6, 3.4), Vector3(0.06, 0.06, 0.08), Vector3.ZERO, WOOD_DARK, east_wall)
	_ob(Vector3(16.78, 1.0, 3.4), Vector3(0.12, 1.1, 0.55), Vector3.ZERO, "#2a2622", east_wall)
	_round(15.6, 6.2, 0.26, 0.55, "#5a4630")
	_ob(Vector3(15.6, 0.62, 6.2), Vector3(0.36, 0.12, 0.14), Vector3(0, 0.4, 0), "#2e2f33")
	_ob(Vector3(15.6 + 0.24, 0.63, 6.2 + 0.1), Vector3(0.18, 0.05, 0.05), Vector3(0, 0.4, 0.3), "#2e2f33")
	_collide(15.3, 5.9, 15.9, 6.5, 0.6)
	for k in 6:
		_ob(Vector3(15.6 + rng.randf_range(-0.6, 0.6), 0.03, 6.2 + rng.randf_range(-0.6, 0.6)), Vector3(0.05, 0.01, 0.01), Vector3(0, rng.randf() * TAU, 0), IRON)
	for k in 3:
		var x := 12.15 + k * 0.6
		for part: Array in [[Vector3(-0.07, 2.31, 8.795), Vector3(0.025, 0.14, 0.02), 0.2], [Vector3(0.07, 2.31, 8.795), Vector3(0.025, 0.14, 0.02), -0.2],
				[Vector3(0, 2.23, 8.795), Vector3(0.12, 0.025, 0.02), 0.0]]:
			_ob(Vector3(x, 0, 0) + (part[0] as Vector3), part[1], Vector3(0, 0, float(part[2])), "#4a4a4e")
	_model("bucket", W(14.2, 0, 1.0))
	_ob(Vector3(14.2, 0.27, 1.0), Vector3(0.26, 0.01, 0.26), Vector3.ZERO, "#1a2a2a")
	_washstand(16.4, 0.8)
	_ob(Vector3(16.4, 0.6, 1.09), Vector3(0.52, 0.31, 0.02), Vector3.ZERO, "#6a6050")
	_chair(13.2, 4.4, Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, -1.45))
	for k in 5:
		_ob(Vector3(14.25 + k * 0.22, 1.1 + rng.randf_range(-0.2, 0.2), 8.846), Vector3(0.02, 0.5, 0.01), Vector3(0, 0, rng.randf_range(-0.2, 0.2)), "#c8b090",
			south_wall)
	_ob(Vector3(12.0, 2.05, 9.1), Vector3(0.14, 0.06, 0.3), Vector3.ZERO, IRON)
	_light(13.0, 2.0, 4.0, "still", "ffb46a", 3.4, 9.0)


func _model(name: String, at: Vector3, rot := Vector3.ZERO) -> void:
	mb.model(g, name, at, rot)


func _innkeeper() -> void:
	_bed(25.6, 0.6, 27.7, 2.6, "e", false, WOOL[3])
	_rug(23.0, 4.5, 2.6, 2.0)
	_box(20.6, 0.35, 22.4, 1.05, 0.06, OAK, 0.74)
	for sx: float in [20.7, 22.3]:
		_box(sx - 0.04, 0.4, sx + 0.04, 1.0, 0.74, WOOD)
	_collide(20.6, 0.35, 22.4, 1.05, 0.8)
	_ob(Vector3(21.3, 0.81, 0.7), Vector3(0.5, 0.025, 0.36), Vector3(0, 0.1, 0), "#d8cca8")
	_ob(Vector3(21.3, 0.815, 0.7), Vector3(0.012, 0.03, 0.36), Vector3(0, 0.1, 0), "#6a4a2a")
	_ob(Vector3(21.9, 0.8, 0.55), Vector3(0.06, 0.06, 0.06), Vector3.ZERO, "#1a1a2a")
	_ob(Vector3(21.95, 0.88, 0.58), Vector3(0.01, 0.16, 0.01), Vector3(0.3, 0, 0.3), "#e8e0d0")
	_candle(22.15, 0.85, 0.77, 0.03, 0.09, true)
	_light(22.15, 1.1, 0.95, "candle", "ffb24a", 3.0, 8.0, W(22.15, 0.86, 0.85))
	_chair(21.5, 1.6, Basis(Vector3.UP, PI + 0.3))
	_box(17.4, 7.8, 18.3, 8.6, 0.5, "#3a3a3c")
	_ob(Vector3(17.85, 0.72, 7.8), Vector3(0.9, 0.04, 0.45), Vector3(-1.2, 0, 0), "#3a3a3c")
	_collide(17.4, 7.8, 18.3, 8.6, 0.5)
	var east_wall := { "occ": g, "line": [1.0, o.x + 28.0] }
	_ob(Vector3(27.85, 1.6, 6.0), Vector3(0.08, 0.06, 0.06), Vector3.ZERO, WOOD_DARK, east_wall)
	_ob(Vector3(27.78, 1.1, 6.0), Vector3(0.12, 1.0, 0.5), Vector3.ZERO, "#3a3028", east_wall)
	_wardrobe(25.9, 7.7, 27.8, 8.7, Vector3(0, 0, -1))
	_light(23.0, 2.0, 4.0, "still", "a8b8d8", 2.8, 9.0)


func _dead_guest() -> void:
	_bed(0.5, 17.4, 2.6, 19.6, "w", true, LINEN)
	_ob(Vector3(1.55, 0.62, 18.5), Vector3(1.7, 0.22, 0.5), Vector3.ZERO, LINEN)
	_ob(Vector3(0.85, 0.66, 18.5), Vector3(0.3, 0.26, 0.32), Vector3.ZERO, LINEN)
	for sz: float in [17.1, 19.9]:
		_round(0.6, sz, 0.05, 0.06, "#6a5a4a", 0.0)
		_candle(0.6, sz, 0.06, 0.03, 0.05, true)
	_ob(Vector3(2.9, 0.12, 17.5), Vector3(0.14, 0.24, 0.3), Vector3.ZERO, "#2a2018")
	_ob(Vector3(3.1, 0.12, 17.45), Vector3(0.14, 0.24, 0.3), Vector3(0, 0.3, 0), "#2a2018")
	_chair(3.5, 18.9, Basis(Vector3.UP, -PI / 2.0))
	_chest(7.6, 19.3, true)
	_washstand(8.4, 14.0)


func _maids_room() -> void:
	_bed(9.4, 18.0, 11.4, 19.6, "w", true, WOOL[1])
	_chair(13.2, 18.6, Basis(Vector3.UP, PI))
	_round(14.0, 19.1, 0.22, 0.25, "#8a7448")
	_ob(Vector3(14.0, 0.28, 19.1), Vector3(0.3, 0.06, 0.25), Vector3(0, 0.4, 0), "#9a8a7a")
	var east_wall := { "occ": g, "line": [1.0, o.x + 17.0] }
	_ob(Vector3(16.7, 1.515, 13.1), Vector3(0.4, 0.03, 1.8), Vector3.ZERO, OAK, east_wall)
	for k in 3:
		_ob(Vector3(16.6, 1.62, 12.5 + k * 0.5), Vector3(0.12, 0.2, 0.08), Vector3.ZERO, [CLAY, PEWTER, "#4a3a2a"][k], east_wall)
	_light(13.0, 2.0, 16.0, "still", "a8b8d8", 2.8, 8.0)


func _linen() -> void:
	for side: Array in [[17.3, 12.0, 17.8, 19.6], [21.2, 12.0, 21.7, 19.6]]:
		for zz: float in [float(side[1]) + 0.04, (float(side[1]) + float(side[3])) / 2.0, float(side[3]) - 0.04]:
			for xx: float in [float(side[0]) + 0.04, float(side[2]) - 0.04]:
				_box(xx - 0.025, zz - 0.025, xx + 0.025, zz + 0.025, 1.78, WOOD_DARK)
		for y: float in [0.5, 1.1, 1.7]:
			_box(side[0], side[1], side[2], side[3], 0.04, OAK, y)
			var z: float = side[1] + 0.15
			while z < float(side[3]) - 0.4:
				_box(side[0] + 0.05, z, side[2] - 0.05, z + 0.4, rng.randf_range(0.12, 0.3), [LINEN, "#cfc6b0", "#c8bea8"][rng.randi() % 3], y + 0.04)
				z += 0.48
		_collide(side[0], side[1], side[2], side[3], 2.0)
	_ob(Vector3(19.5, 0.22, 17.5), Vector3(1.5, 0.44, 0.75), Vector3.ZERO, "#6a6c6e")
	_ob(Vector3(19.5, 0.39, 17.5), Vector3(1.36, 0.02, 0.6), Vector3.ZERO, "#2a2c2e")
	_collide(18.75, 17.1, 20.25, 17.9, 0.45)
	_round(19.5, 13.5, 0.3, 0.4, "#8a7448")


func _shut_room() -> void:
	_pose([[Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 2.0)]], Vector3(25.0, 0, 13.6), Basis(Vector3.UP, 0.3), [WOOD_DARK])
	_collide(24.3, 12.5, 25.8, 14.7, 0.6)
	_box(23.0, 17.6, 24.0, 19.6, 0.32, WOOD)
	_box(22.95, 19.62, 24.05, 19.7, 0.9, WOOD_DARK)
	_collide(23.0, 17.6, 24.0, 19.6, 0.4)
	for k in 5:
		_ob(Vector3(26.2 + k * 0.22, 0.2 + k * 0.24, 19.6 - k * 0.04), Vector3(0.12, 0.4, 0.12), Vector3(0.2, 0, 0.4), LINEN)
	_ob(Vector3(25.0, 1.2, 19.85), Vector3(1.02, 0.03, 0.03), Vector3.ZERO, WOOD, { "occ": g, "line": [2.0, o.y + 20.0] })
	_chair(26.8, 15.6, Basis(Vector3.UP, 1.0) * Basis(Vector3.RIGHT, 1.45))


func _vigil() -> void:
	_light(1.3, 0.9, 18.5, "candle", CANDLELIGHT, 1.1, 5.0)


func _upstairs_floors() -> void:
	FloorWear.rooms(self, mb.layout.buildings[g], { "Landing": PackedVector2Array([Vector2(0.7, 10.25), Vector2(20.5, 10.25)]) })


func _cellar_lived_in() -> void:
	FloorWear.rooms(self, mb.layout.buildings[g], {}, 0.4)
	for k: int in [0, 2, 3]:
		FloorWear.stain(self, Vector2(2.25, 3.85 + k * 1.6), Vector2(0.5, 0.35), SPILT)
	var top := Vector3(7.02, 1.54, 6.9)
	_round(top.x, top.z, 0.07, 0.012, PEWTER, top.y)
	_round(top.x, top.z, 0.035, 0.09, WAX[1], top.y + 0.012)
	for k in 3:
		_ob(top + Vector3(0.04 * cos(k * 2.1), 0.05, 0.04 * sin(k * 2.1)), Vector3(0.012, 0.07, 0.012), Vector3.ZERO, WAX[0])
	_flame(top.x, top.z, top.y + 0.1, 0.025)
	_light(top.x, top.y + 0.8, top.z + 0.3, "candle", CANDLELIGHT, 3.0, 7.5, W(top.x, top.y + 0.1, top.z))


func _passage_damp() -> void:
	FloorWear.rooms(self, mb.layout.buildings[g], {}, 0.45)
	_flame(0.13, 16.95, 1.48, 0.02)
	_light(0.6, 1.6, 16.95, "candle", CANDLELIGHT, 1.0, 3.5, W(0.13, 1.48, 16.95))
	for k in 3:
		_ob(Vector3(0.115, 1.36 - k * 0.05, 16.92 + k * 0.025), Vector3(0.01, 0.06, 0.012), Vector3.ZERO, WAX[0])
	var west_wall := { "occ": g, "line": [1.0, o.x] }
	for z: float in [6.2, 12.9, 24.3]:
		_ob(Vector3(0.105, 1.2, z), Vector3(0.008, 2.0, 0.3), Vector3.ZERO, SEEP, west_wall)
		FloorWear.stain(self, Vector2(0.6, z), Vector2(0.9, 0.6), SEEP_POOL)


func _passage() -> void:
	const PROP := "#4a3a28"
	var n := 8
	for k in n:
		var z := 1.9 + k * 3.5
		for x: float in [0.24, 2.16]:
			_box(x - 0.07, z - 0.08, x + 0.07, z + 0.08, 2.3, PROP)
			_ob(Vector3(x + (0.06 if x < 1.0 else -0.06), 2.26, z), Vector3(0.25, 0.1, 0.18), Vector3.ZERO, "#3e3022")
		_box(0.16, z - 0.1, 2.24, z + 0.1, 0.04, "#3e3022")
	_cask(Vector3(1.7, 0.36, 20.4), 0.15, 0.75, 0.34, "#5a4030")
	_collide(1.28, 19.95, 2.25, 20.85, 0.7)
	_box(0.18, 8.7, 0.75, 9.3, 0.42, "#6a5236")
	_box(0.22, 8.74, 0.71, 9.26, 0.02, "#241c14", 0.41)
	_ob(Vector3(1.0, 0.03, 9.6), Vector3(0.1, 0.03, 0.6), Vector3(0, 0.7, 0), "#6a5236")
	_ob(Vector3(1.25, 0.03, 9.2), Vector3(0.1, 0.03, 0.5), Vector3(0, -0.3, 0), "#6a5236")
	_collide(0.15, 8.65, 0.8, 9.35, 0.45)
	_ob(Vector3(1.4, 0.08, 14.2), Vector3(0.16, 0.16, 0.14), Vector3(0, 0.4, PI / 2.0), "#3a3a36")
	_ob(Vector3(1.4, 0.08, 14.2), Vector3(0.1, 0.12, 0.1), Vector3(0, 0.4, PI / 2.0), "#5a6058")
	for k in 5:
		_ob(Vector3(1.0 + rng.randf_range(-0.08, 0.08), 0.015, 4.6 + k * 0.05), Vector3(0.015, 0.015, 0.09), Vector3(0, rng.randf() * PI, 0), BONE)
	_box(0.1, 16.8, 0.16, 17.1, 0.02, "#2a241e", 1.4)
	_round(0.13, 16.95, 0.025, 0.06, "#d8ceb2", 1.42)
	_box(0.6, 23.6, 1.9, 25.2, 0.004, "#2c3236", 0.031)
	for k in 3:
		_round(1.85, 11.6, 0.22 - k * 0.04, 0.04, "#8a7a5a", k * 0.04)


func _cask(c: Vector3, yaw: float, length: float, r: float, col: String, tap := false) -> void:
	for k in 4:
		_ob(c, Vector3(2.0 * r, 0.83 * r, length), Vector3(0, yaw, PI / 4.0 * k), col)
	var ax := Basis(Vector3.UP, yaw)
	for f: float in [-0.4, -0.14, 0.14, 0.4]:
		for k in 4:
			_ob(c + ax * Vector3(0, 0, f * length), Vector3(2.1 * r, 0.87 * r, 0.04), Vector3(0, yaw, PI / 4.0 * k), IRON)
	if tap:
		_ob(c + ax * Vector3(0, -r * 0.45, length / 2.0 + 0.06), Vector3(0.05, 0.05, 0.12), Vector3(0, yaw, 0), BRASS)
		_ob(c + ax * Vector3(0, -r * 0.45 + 0.06, length / 2.0 + 0.1), Vector3(0.02, 0.09, 0.02), Vector3(0, yaw, 0), BRASS)


func _barrel(x: float, z: float, r: float, h: float, col := "#5a4430", y0 := 0.0) -> void:
	_round(x, z, r, h, col, y0)
	for hy: float in [0.18, h - 0.22]:
		_round(x, z, r + 0.012, 0.045, IRON, y0 + hy)
	_round(x, z, r - 0.03, 0.02, "#4a3626", y0 + h)


func _plate(x: float, z: float, y: float, col := PEWTER) -> void:
	_round(x, z, 0.12, 0.015, col, y)


func _tankard(x: float, z: float, y: float, col := PEWTER) -> void:
	_round(x, z, 0.05, 0.13, col, y)
	_ob(Vector3(x + 0.065, y + 0.07, z), Vector3(0.02, 0.08, 0.02), Vector3.ZERO, col)


func _spilt(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.05, z), Vector3(0.13, 0.1, 0.1), Vector3(0, yaw, 0), PEWTER)
	_ob(Vector3(x + cos(yaw) * 0.22, y + 0.002, z - sin(yaw) * 0.22), Vector3(0.32, 0.004, 0.2), Vector3(0, yaw + 0.3, 0), "#2a1e14")


func _bottle(x: float, z: float, y: float, h: float, col: String) -> void:
	_round(x, z, 0.045, h * 0.68, col, y)
	_round(x, z, 0.018, h * 0.32, col, y + h * 0.68)


func _jug(x: float, z: float, y: float, col := CLAY) -> void:
	_round(x, z, 0.08, 0.2, col, y)
	_round(x, z, 0.045, 0.07, col, y + 0.2)
	_ob(Vector3(x + 0.09, y + 0.14, z), Vector3(0.025, 0.12, 0.03), Vector3.ZERO, col)


func _bottle_candle(x: float, z: float, y: float) -> void:
	_bottle(x, z, y, 0.24, BOTTLES[0])
	_round(x, z, 0.022, 0.07, WAX[0], y + 0.24)
	_round(x, z, 0.05, 0.012, WAX[1], y + 0.16)
	_flame(x, z, y + 0.31, 0.022)


func _bread(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.055, z), Vector3(0.26, 0.11, 0.15), Vector3(0, yaw, 0), BREAD)
	for k in 3:
		_ob(Vector3(x, y + 0.11, z) + Basis(Vector3.UP, yaw) * Vector3(-0.07 + 0.07 * k, 0, 0), Vector3(0.02, 0.006, 0.13),
			Vector3(0, yaw + 0.25, 0), "#c8925a")


func _cheese(x: float, z: float, y: float) -> void:
	_round(x, z, 0.15, 0.1, "#d8b048", y)
	_ob(Vector3(x + 0.24, y + 0.04, z + 0.05), Vector3(0.14, 0.08, 0.07), Vector3(0, 0.4, 0), "#e2c060")


func _joint(x: float, z: float, y: float, yaw: float) -> void:
	_ob(Vector3(x, y + 0.012, z), Vector3(0.42, 0.024, 0.28), Vector3(0, yaw, 0), OAK_PALE)
	_ob(Vector3(x, y + 0.1, z), Vector3(0.28, 0.15, 0.19), Vector3(0, yaw, 0), "#7a3424")
	_ob(Vector3(x, y + 0.11, z) + Basis(Vector3.UP, yaw) * Vector3(0.2, 0, 0), Vector3(0.14, 0.035, 0.035), Vector3(0, yaw, 0.2), BONE)


func _pie(x: float, z: float, y: float) -> void:
	_round(x, z, 0.13, 0.06, "#a8703a", y)
	_round(x, z, 0.1, 0.006, "#8a5a2a", y + 0.06)


func _bowl(x: float, z: float, y: float) -> void:
	_round(x, z, 0.09, 0.05, "#6a4a30", y)
	_round(x, z, 0.075, 0.006, "#4a3018", y + 0.044)


func _apples(x: float, z: float, y: float, n: int) -> void:
	for k in n:
		_round(x + rng.randf_range(-0.12, 0.12), z + rng.randf_range(-0.12, 0.12), 0.04, 0.07, ["#8a2a22", "#6a7a2a", "#a8402a"][k % 3], y)


func _table(cx: float, cz: float, l: float, n := 2) -> void:
	var top := 0.76
	_box(cx - l / 2.0, cz - 0.42, cx + l / 2.0, cz + 0.42, 0.07, OAK, top - 0.07)
	for s: float in [-1.0, 1.0]:
		_box(cx + s * (l / 2.0 - 0.35) - 0.05, cz - 0.32, cx + s * (l / 2.0 - 0.35) + 0.05, cz + 0.32, top - 0.07, WOOD)
		_box(cx + s * (l / 2.0 - 0.35) - 0.09, cz - 0.36, cx + s * (l / 2.0 - 0.35) + 0.09, cz + 0.36, 0.06, WOOD_DARK)
	_box(cx - l / 2.0 + 0.4, cz - 0.04, cx + l / 2.0 - 0.4, cz + 0.04, 0.07, WOOD_DARK, 0.18)
	_collide(cx - l / 2.0, cz - 0.42, cx + l / 2.0, cz + 0.42, top)
	for b in n:
		_bench(cx, cz + (-0.72 if b == 0 else 0.72), l - 0.2)


func _bench(cx: float, cz: float, l: float) -> void:
	_box(cx - l / 2.0, cz - 0.15, cx + l / 2.0, cz + 0.15, 0.05, OAK, 0.4)
	for s: float in [-1.0, 1.0]:
		_box(cx + s * (l / 2.0 - 0.2) - 0.04, cz - 0.12, cx + s * (l / 2.0 - 0.2) + 0.04, cz + 0.12, 0.4, WOOD)
	_collide(cx - l / 2.0, cz - 0.15, cx + l / 2.0, cz + 0.15, 0.45)


func _stool(x: float, z: float) -> void:
	_round(x, z, 0.19, 0.05, OAK, 0.42)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		_ob(Vector3(x + cos(a) * 0.11, 0.21, z + sin(a) * 0.11), Vector3(0.04, 0.42, 0.04), Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12), WOOD)


static func _chair_parts() -> Array:
	return [[Vector3(0, 0.44, 0), Vector3(0.42, 0.05, 0.42)], [Vector3(-0.18, 0.22, -0.18), Vector3(0.05, 0.44, 0.05)],
		[Vector3(0.18, 0.22, -0.18), Vector3(0.05, 0.44, 0.05)], [Vector3(-0.18, 0.22, 0.18), Vector3(0.05, 0.44, 0.05)],
		[Vector3(0.18, 0.22, 0.18), Vector3(0.05, 0.44, 0.05)], [Vector3(-0.18, 0.72, -0.19), Vector3(0.05, 0.56, 0.05)],
		[Vector3(0.18, 0.72, -0.19), Vector3(0.05, 0.56, 0.05)], [Vector3(0, 0.88, -0.19), Vector3(0.42, 0.16, 0.04)]]


func _post_at(corner: Vector2) -> Array:
	return [3.0, o.x + corner.x, o.y + corner.y]


func _block(x0: float, z0: float, x1: float, z1: float, h: float, col: String, y0: float, drops_past: Vector2) -> void:
	mb.piece("block", g, R(x0, z0, x1, z1), h, col, y0, { "line": _post_at(drops_past) })


func _chair(x: float, z: float, b: Basis) -> void:
	_pose(_chair_parts(), Vector3(x, 0, z), b, [OAK, WOOD, WOOD, WOOD, WOOD, WOOD, WOOD, OAK])


func _logs(x0: float, z0: float, n: int, rows: int, len_: float, y0 := 0.0) -> void:
	for j in rows:
		for k in n - (j % 2):
			var z := z0 + 0.09 + k * 0.17 + (0.085 if j % 2 == 1 else 0.0)
			_ob(Vector3(x0 + len_ / 2.0 + rng.randf_range(-0.04, 0.04), y0 + 0.08 + j * 0.145, z), Vector3(len_, 0.15, 0.15),
				Vector3(rng.randf_range(-0.6, 0.6), 0, 0), ["#5a4630", "#4e3c28", "#665036"][(j + k) % 3])
			_ob(Vector3(x0 + len_ + 0.002, y0 + 0.08 + j * 0.145, z), Vector3(0.004, 0.12, 0.12), Vector3.ZERO, "#a88a5a")


func _pipe_light(x: float, y: float, z: float, col: String, intensity: float, dist: float) -> void:
	mb._late_lights.append(Lamp.light(W(x, y, z), Cellar.PIPE, "still", intensity, dist, col, 1.4))


func _glow(x0: float, z0: float, x1: float, z1: float, h: float, y0: float, col := GLOW) -> void:
	if not mb.quest.has("pipe_glow"):
		mb.quest.pipe_glow = []
	mb.quest.pipe_glow.append({ "rect": R(x0, z0, x1, z1), "h": h, "color": col, "y0": y0 })


func _bar() -> void:
	var x0 := 3.2
	var x1 := 12.6
	_box(x0, 3.98, x1, 4.72, 1.02, "#4e3826")
	_box(x0 - 0.08, 3.9, x1 + 0.08, 4.84, 0.06, OAK_PALE, 1.02)
	var x := x0 + 0.4
	while x < x1 - 0.2:
		_box(x - 0.025, 4.72, x + 0.025, 4.75, 0.96, "#3a2a1c", 0.03)
		x += 0.7
	_box(x0, 4.7, x1, 4.8, 0.12, "#33261a")
	_ob(Vector3((x0 + x1) / 2.0, 0.2, 5.0), Vector3(x1 - x0 - 0.3, 0.04, 0.04), Vector3.ZERO, BRASS)
	for k in 6:
		_ob(Vector3(x0 + 0.6 + k * 1.65, 0.1, 4.9), Vector3(0.03, 0.2, 0.16), Vector3.ZERO, BRASS)
	_collide(x0 - 0.08, 3.9, x1 + 0.08, 4.84, 1.08)
	var y := 1.08
	for t: Array in [[3.8, 4.3], [4.5, 4.45], [7.9, 4.25], [8.15, 4.35], [11.6, 4.3]]:
		_tankard(float(t[0]), float(t[1]), y)
	_spilt(6.2, 4.35, y, 0.6)
	_jug(5.3, 4.3, y)
	_bottle_candle(9.6, 4.35, y)
	_plate(10.6, 4.4, y, OAK_PALE)
	_bread(10.6, 4.4, y + 0.015, 0.3)
	for k in 5:
		_round(7.0 + rng.randf_range(-0.15, 0.15), 4.4 + rng.randf_range(-0.1, 0.1), 0.02, 0.006, "#a8903a", y)
	for k in 3:
		_barrel(0.65 + k * 0.92, 4.35, 0.42, 0.95)
	for k in 2:
		_barrel(1.1 + k * 0.92, 4.35, 0.33, 0.62, "#4e3a28", 0.97)
	_collide(0.15, 3.85, x0, 4.85, 1.6)
	_box(0.4, 0.35, 5.8, 0.5, 0.32, WOOD_DARK)
	_box(0.4, 1.25, 5.8, 1.4, 0.32, WOOD_DARK)
	for k in 4:
		_cask(Vector3(1.0 + k * 1.3, 0.9, 0.9), 0.0, 1.1, 0.55, ["#5a4430", "#4e3a28", "#5e4632", "#523e2c"][k], true)
	_collide(0.15, 0.15, 5.9, 1.55, 1.45)
	_ob(Vector3(8.2, 0.035, 2.6), Vector3(0.4, 0.01, 0.3), Vector3(0, 0.7, 0), "#8a8270")
	_ob(Vector3(12.1, 0.8, 0.4), Vector3(0.03, 1.5, 0.03), Vector3(0.12, 0, 0.1), "#8a6a42")
	_ob(Vector3(12.2, 0.08, 0.5), Vector3(0.26, 0.16, 0.1), Vector3(0, 0.2, 0.1), "#a8925a")


func _back_shelf() -> void:
	var x0 := 6.2
	var x1 := 12.5
	for x: float in [x0, (x0 + x1) / 2.0, x1]:
		_box(x - 0.05, 0.15, x + 0.05, 0.58, 2.4, WOOD_DARK)
	var tops := [0.9, 1.43, 1.96]
	for y: float in tops:
		_box(x0 - 0.03, 0.15, x1 + 0.03, 0.6, 0.04, OAK, y - 0.04)
	_box(x0, 0.15, x1, 0.55, 0.5, "#3e2c1e")
	_collide(x0 - 0.05, 0.15, x1 + 0.05, 0.62, 2.4)
	var glass_x := 10.55
	for i in tops.size():
		var y: float = tops[i]
		var x := x0 + 0.18
		while x < x1 - 0.12:
			if i == 1 and absf(x - glass_x) < 0.16:
				x = glass_x + 0.17
				continue
			if x > (x0 + x1) / 2.0 - 0.1 and x < (x0 + x1) / 2.0 + 0.1:
				x += 0.16
				continue
			var z := 0.33 + rng.randf_range(-0.06, 0.06)
			var roll := rng.randf()
			if i == 2 and roll < 0.45:
				_ob(Vector3(x, y + 0.125, 0.24), Vector3(0.24, 0.24, 0.015), Vector3(-0.18, 0, 0), PEWTER)
				x += 0.28
				continue
			if roll < 0.55:
				_bottle(x, z, y, rng.randf_range(0.22, 0.3), BOTTLES[rng.randi() % BOTTLES.size()])
				x += rng.randf_range(0.11, 0.16)
			elif roll < 0.75:
				_jug(x, z, y, [CLAY, "#8a6a4a", "#a89878"][rng.randi() % 3])
				x += 0.22
			elif roll < 0.9:
				_round(x, z, 0.07, 0.16, ["#6a5a48", "#8a7a5a"][rng.randi() % 2], y)
				_round(x, z, 0.075, 0.02, "#3a2e22", y + 0.16)
				x += 0.19
			else:
				_tankard(x, z, y)
				x += 0.16
	for k in 7:
		var px := x0 + 0.5 + k * 0.85
		_ob(Vector3(px, 1.78, 0.3), Vector3(0.02, 0.02, 0.18), Vector3.ZERO, WOOD_DARK)
		_round(px, 0.38, 0.05, 0.13, PEWTER if k % 3 else "#6a4a30", 1.62)


func _tally() -> void:
	var x0 := 0.9
	var x1 := 4.9
	_box(x0 - 0.06, 0.15, x1 + 0.06, 0.2, 0.86, WOOD_DARK, 1.6)
	_box(x0, 0.2, x1, 0.21, 0.74, "#26282a", 1.66)
	for r in 6:
		var y := 2.3 - r * 0.12
		var n := rng.randi_range(4, 14)
		for k in n:
			var x := x0 + 0.85 + k * 0.08 + int(k / 5.0) * 0.06
			if k % 5 == 4:
				_ob(Vector3(x - 0.16, y - 0.03, 0.215), Vector3(0.36, 0.012, 0.004), Vector3(0, 0, 0.35), "#c8c4b8")
			else:
				_ob(Vector3(x, y - 0.03, 0.215), Vector3(0.012, 0.075, 0.004), Vector3.ZERO, "#c8c4b8")
		_ob(Vector3(x0 + 0.42, y - 0.03, 0.215), Vector3(0.5, 0.03, 0.004), Vector3.ZERO, "#a8a498")
		if r != 3:
			_ob(Vector3((x0 + x1) / 2.0, y - 0.03, 0.218), Vector3(x1 - x0 - 0.2, 0.014, 0.004), Vector3(0, 0, rng.randf_range(-0.04, 0.04)), "#e8e4d8")


func _hearth() -> void:
	var z0 := 8.4
	var z1 := 13.6
	_block(0.15, z0, 1.25, z1, 2.9, HEARTH_STONE, 0.0, Vector2(1.25, z1))
	_box(1.24, 9.5, 1.27, 12.5, 1.25, "#141210")
	_box(1.22, 9.3, 1.36, 12.7, 0.24, "#3e2a1c", 1.25)
	_box(1.25, z0, 1.5, z1, 0.08, OAK, 1.72)
	_box(1.25, 9.0, 2.35, 13.0, 0.06, "#5a554c")
	_ob(Vector3(1.22, 0.07, 11.0), Vector3(0.5, 0.02, 2.4), Vector3.ZERO, "#4a4642")
	for k in 3:
		_ob(Vector3(1.25, 0.12, 10.4 + k * 0.6), Vector3(0.55, 0.1, 0.1), Vector3(0, 0.3 * (k - 1), 0.1), "#1e1a16")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(1.4, 0.18, 11.0 + s * 0.9), Vector3(0.3, 0.04, 0.04), Vector3.ZERO, IRON)
		_ob(Vector3(1.52, 0.28, 11.0 + s * 0.9), Vector3(0.04, 0.28, 0.04), Vector3.ZERO, IRON)
	_round(1.85, 10.1, 0.24, 0.3, "#1e1e20", 0.06)
	_ob(Vector3(1.88, 0.38, 10.1), Vector3(0.4, 0.02, 0.4), Vector3(0.12, 0, 0.1), "#2a2a2c")
	_ob(Vector3(1.95, 0.42, 12.2), Vector3(0.03, 0.85, 0.03), Vector3(0.4, 0, 0.15), IRON)
	_ob(Vector3(1.7, 0.2, 12.6), Vector3(0.3, 0.06, 0.5), Vector3(0, 0.3, 0.2), "#5a3a26")
	for k in 2:
		_round(1.38, 9.0 + k * 4.0, 0.04, 0.05, BRASS, 1.8)
		_round(1.38, 9.0 + k * 4.0, 0.02, 0.14, WAX[k], 1.85)
	_jug(1.38, 11.6, 1.8, "#8a6a4a")
	_plate(1.36, 10.4, 1.8)
	_ob(Vector3(1.27, 2.3, 11.0), Vector3(0.04, 0.34, 0.28), Vector3.ZERO, OAK_PALE)
	for s: float in [-1.0, 1.0]:
		var base := Vector3(1.32, 2.38, 11.0 + s * 0.06)
		var beam := Vector3(0, 0.42, s * 0.3)
		_ob(base + beam * 0.5, Vector3(0.035, beam.length(), 0.035), Vector3(atan2(beam.z, beam.y), 0, 0), "#d8ccb0")
		for t: Array in [[0.3, Vector3(0, 0.12, s * 0.16)], [0.6, Vector3(0, 0.16, s * 0.06)], [0.95, Vector3(0, 0.14, -s * 0.05)],
				[0.95, Vector3(0, 0.08, s * 0.14)]]:
			var at: Vector3 = base + beam * float(t[0])
			var d: Vector3 = t[1]
			_ob(at + d * 0.5, Vector3(0.025, d.length(), 0.025), Vector3(atan2(d.z, d.y), 0, 0), "#d8ccb0")
	_collide(0.15, z0, 1.3, z1, 2.9, "stone")
	_logs(0.15, 13.7, 5, 5, 0.9)
	_collide(0.15, 13.65, 1.1, 14.6, 0.85)
	_rug(3.0, 11.0, 1.8, 2.8)
	for side: float in [-1.0, 1.0]:
		var z := 11.0 + side * 2.55
		_box(1.6, z - 0.22, 3.8, z + 0.22, 0.06, OAK, 0.42)
		_box(1.6, z + side * 0.22 - 0.04, 3.8, z + side * 0.22 + 0.04, 1.45, WOOD, 0.0)
		_box(1.56, z - 0.24, 1.64, z + 0.24, 0.75, WOOD)
		_box(3.76, z - 0.24, 3.84, z + 0.24, 0.75, WOOD)
		_collide(1.6, z - 0.26, 3.8, z + 0.26, 1.45)
	_round(3.0, 11.0, 0.42, 0.05, OAK, 0.6)
	_round(3.0, 11.0, 0.07, 0.6, WOOD)
	_round(3.0, 11.0, 0.25, 0.04, WOOD_DARK)
	_collide(2.6, 10.6, 3.4, 11.4, 0.65)
	_tankard(2.8, 10.85, 0.65)
	_tankard(3.25, 11.2, 0.65, "#6a4a30")
	for k in 3:
		_ob(Vector3(3.0 + k * 0.06, 0.67, 11.05 - k * 0.05), Vector3(0.03, 0.03, 0.03), Vector3(0, rng.randf() * TAU, 0), "#e0d8c0")


func _fire(at: Vector3, half: float, flames: Array, light: Vector3, power: float, reach: float) -> void:
	var fire := W(at.x, at.y + FLAME_HEART, at.z)
	mb.coals(g, R(at.x - 0.16, at.z - half, at.x + 0.16, at.z + half), 0.03, at.y, fire)
	for f: Vector2 in flames:
		_flame(at.x, at.z + f.x, at.y + 0.03, f.y, fire)
	_light(light.x, light.y, light.z, "hearth", FIRELIGHT, power, reach, fire)


func _fires() -> void:
	_fire(Vector3(1.42, 0.06, 11.0), 0.75, [Vector2(-0.42, 0.15), Vector2(0.02, 0.22), Vector2(0.45, 0.14)], Vector3(1.75, 0.55, 11.0), 3.0, 8.0)
	_fire(Vector3(18.3, 0.5, 15.1), 0.6, [Vector2(-0.55, 0.12), Vector2(0.1, 0.1), Vector2(0.6, 0.13)], Vector3(18.75, 0.8, 15.1), 2.2, 6.0)


func _inn_floors() -> void:
	FloorWear.rooms(self, mb.layout.buildings[g], {
		"Taproom": PackedVector2Array([Vector2(6.5, 19.8), Vector2(7.5, 12.0), Vector2(8.0, 5.4), Vector2(7.5, 12.0), Vector2(16.8, 11.4),
			Vector2(7.5, 12.0), Vector2(2.4, 11.0)]),
		"Wake room": PackedVector2Array([Vector2(17.2, 6.2), Vector2(22.0, 4.6)]),
		"Kitchen": PackedVector2Array([Vector2(17.2, 11.4), Vector2(22.6, 13.8), Vector2(26.6, 9.8), Vector2(22.6, 13.8), Vector2(19.2, 15.1)]),
	})
	for s: Rect2 in [Rect2(6.4, 5.0, 0.9, 0.6), Rect2(1.9, 5.05, 0.8, 0.5), Rect2(10.5, 10.45, 0.6, 0.45), Rect2(5.6, 9.2, 0.5, 0.4)]:
		FloorWear.stain(self, s.position, s.size, SPILT)


func _rug(cx: float, cz: float, w: float, l: float) -> void:
	_ob(Vector3(cx, 0.04, cz), Vector3(w, 0.012, l), Vector3(0, 0.04, 0), "#6a2e24")
	_ob(Vector3(cx, 0.047, cz), Vector3(w - 0.24, 0.004, l - 0.24), Vector3(0, 0.04, 0), "#7e4a2a")
	_ob(Vector3(cx, 0.05, cz), Vector3(w - 0.6, 0.004, l - 0.6), Vector3(0, 0.04, 0), "#5a2a22")


func _tables() -> void:
	var y := 0.76
	_table(6.0, 8.4, 2.6)
	_plate(5.2, 8.25, y)
	_joint(6.0, 8.45, y, 0.2)
	_bread(6.9, 8.6, y, -0.4)
	_tankard(5.0, 8.65, y)
	_tankard(7.1, 8.2, y)
	_bowl(5.6, 8.65, y)
	_apples(6.6, 8.2, y, 3)
	_table(11.2, 9.6, 2.6)
	_cheese(10.5, 9.5, y)
	_pie(11.5, 9.7, y)
	_plate(12.1, 9.4, y)
	_plate(12.1, 9.85, y)
	_bottle_candle(11.0, 9.3, y)
	_jug(12.35, 9.75, y + 0.015)
	_spilt(10.4, 9.85, y, 2.2)
	_table(7.2, 14.4, 2.6)
	_bread(6.4, 14.3, y, 0.2)
	_bowl(7.0, 14.6, y)
	_bowl(7.8, 14.2, y)
	_tankard(7.6, 14.65, y)
	_tankard(6.6, 14.6, y, "#6a4a30")
	_bottle_candle(7.4, 14.3, y)
	var b := Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, PI / 2.0)
	_pose([[Vector3(0, 0, 0), Vector3(2.4, 0.07, 0.84)], [Vector3(-0.85, 0.35, 0), Vector3(0.1, 0.7, 0.64)],
		[Vector3(0.85, 0.35, 0), Vector3(0.1, 0.7, 0.64)]], Vector3(12.6, 0, 15.6), b, [OAK, WOOD, WOOD])
	_collide_along(Vector2(12.6, 15.6), 0.25, 2.4, 0.5, 0.85)
	_ob(Vector3(13.4, 0.22, 14.6), Vector3(2.0, 0.05, 0.3), Vector3(0.0, 0.9, 1.1), OAK)
	_collide_along(Vector2(13.4, 14.6), 0.9, 2.0, 0.35, 0.45)
	_chair(11.0, 16.8, Basis(Vector3.UP, 1.2) * Basis(Vector3.FORWARD, PI / 2.0))
	_plate(11.6, 14.9, 0.035)
	_spilt(12.2, 17.0, 0.03, 0.9)
	_bread(13.9, 16.6, 0.035, 1.1)
	_apples(10.9, 15.3, 0.035, 2)
	_round(14.2, 15.9, 0.13, 0.015, PEWTER, 0.035)
	_barrel(3.0, 17.8, 0.4, 0.9)
	_round(3.0, 17.8, 0.5, 0.04, OAK, 0.92)
	_collide(2.55, 17.35, 3.45, 18.25, 0.96)
	_tankard(3.1, 17.7, 0.96)
	_stool(2.1, 18.4)
	_stool(3.9, 18.3)
	_stool(3.6, 16.9)
	_chair(4.4, 7.4, Basis(Vector3.UP, PI + 0.2))
	_chair(13.0, 7.9, Basis(Vector3.UP, PI - 0.4))
	_collide(4.15, 7.15, 4.65, 7.65, 0.9)
	_collide(12.75, 7.65, 13.25, 8.15, 0.9)


func _regular() -> void:
	var x := 7.9
	var bz := 15.12
	var shirt := "#4e4232"
	_ob(Vector3(x, 0.55, bz), Vector3(0.36, 0.2, 0.28), Vector3(-0.3, 0, 0), shirt)
	_ob(Vector3(x, 0.74, bz - 0.24), Vector3(0.38, 0.22, 0.5), Vector3(-1.05, 0, 0), shirt)
	_ob(Vector3(x - 0.02, 0.86, bz - 0.62), Vector3(0.2, 0.2, 0.22), Vector3(0.3, 0.5, 1.4), BONE)
	_ob(Vector3(x + 0.1, 0.82, bz - 0.74), Vector3(0.14, 0.04, 0.1), Vector3(0, 0.5, 1.2), BONE)
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(x + s * 0.24, 0.8, bz - 0.6), Vector3(0.06, 0.06, 0.4), Vector3(0, s * 0.3, 0), shirt)
		_ob(Vector3(x + s * 0.3, 0.79, bz - 0.86), Vector3(0.05, 0.04, 0.12), Vector3(0, s * 0.6, 0), BONE)
		_ob(Vector3(x + s * 0.11, 0.47, bz + 0.22), Vector3(0.12, 0.1, 0.42), Vector3.ZERO, "#3a3226")
		_ob(Vector3(x + s * 0.12, 0.24, bz + 0.42), Vector3(0.09, 0.44, 0.09), Vector3(0.1, 0, 0), "#3a3226")
		_ob(Vector3(x + s * 0.12, 0.05, bz + 0.5), Vector3(0.12, 0.09, 0.24), Vector3.ZERO, "#2a2018")
	_tankard(x + 0.42, bz - 0.78, 0.76)


func _taproom_odds() -> void:
	_bench(11.5, 19.45, 2.4)
	_ob(Vector3(11.0, 0.5, 19.4), Vector3(0.7, 0.06, 0.35), Vector3(0, 0.2, 0.05), "#3a4a3a")
	var south_wall := { "occ": g, "line": [2.0, o.y + 20.0] }
	for k in 3:
		_ob(Vector3(4.0 + k * 0.35, 1.7, 19.8), Vector3(0.03, 0.03, 0.12), Vector3.ZERO, WOOD_DARK, south_wall)
	_ob(Vector3(4.35, 1.3, 19.72), Vector3(0.36, 0.75, 0.08), Vector3.ZERO, "#4a3e2e", south_wall)
	for k in 4:
		_ob(Vector3(4.9, 1.2 + k * 0.17, 19.83), Vector3(0.06, 0.08, 0.01), Vector3(0, 0, 0.3 * (k - 1)), ["#9a9a92", "#a8903a"][k % 2])
	_ob(Vector3(16.6, 0.9, 14.0), Vector3(0.04, 1.8, 0.04), Vector3(0.1, 0, 0.08), "#7a5c3a")
	_ob(Vector3(16.55, 0.85, 14.3), Vector3(0.04, 1.7, 0.04), Vector3(-0.06, 0, 0.1), "#6a4a30")
	var kitchen_wall := { "occ": g, "line": [1.0, o.x + 17.0] }
	_ob(Vector3(16.79, 2.05, 8.9), Vector3(0.24, 0.03, 0.03), Vector3.ZERO, IRON, kitchen_wall)
	_ob(Vector3(16.68, 2.0, 8.9), Vector3(0.015, 0.09, 0.015), Vector3.ZERO, IRON, kitchen_wall)
	_ob(Vector3(16.68, 1.86, 8.9), Vector3(0.14, 0.2, 0.14), Vector3.ZERO, "#3a3a36", kitchen_wall)
	_ob(Vector3(16.68, 1.86, 8.9), Vector3(0.1, 0.14, 0.15), Vector3.ZERO, "#8a8a70", kitchen_wall)


func _room_list() -> void:
	var x := 13.45
	var north_wall := { "occ": g, "line": [2.0, o.y] }
	_ob(Vector3(x, 1.6, 0.18), Vector3(1.0, 1.1, 0.04), Vector3.ZERO, WOOD_DARK, north_wall)
	_ob(Vector3(x, 2.17, 0.2), Vector3(1.1, 0.06, 0.09), Vector3.ZERO, OAK, north_wall)
	_ob(Vector3(x - 0.13, 1.6, 0.205), Vector3(0.6, 0.94, 0.008), Vector3(0, 0, 0.015), "#d8cca8", north_wall)
	for k in ROOMS_LET:
		var y := 1.94 - k * 0.14
		var ink := 0.3 + 0.05 * (k * 2 % 3)
		_ob(Vector3(x - 0.36 + ink / 2.0, y, 0.212), Vector3(ink, 0.022, 0.004), Vector3.ZERO, "#2a2018", north_wall)
		_ob(Vector3(x - 0.39, y, 0.212), Vector3(0.02, 0.04, 0.004), Vector3.ZERO, "#7a2a22", north_wall)
		_ob(Vector3(x + 0.33, y, 0.22), Vector3(0.02, 0.02, 0.06), Vector3.ZERO, IRON, north_wall)
		if k in KEYS_LEFT_ON_THE_BOARD:
			_ob(Vector3(x + 0.33, y - 0.06, 0.235), Vector3(0.018, 0.1, 0.012), Vector3.ZERO, BRASS, north_wall)
	mb._journal("inn_rooms", Vector2(o.x + x, o.y + 0.25), R(x - 0.5, 0.15, x + 0.5, 0.3), "READ THE ROOM LIST")


func _wake_room() -> void:
	for k in 3:
		_bier(25.1, 2.5 + k * 2.2, k)
	for z: float in [0.9, 2.3]:
		_box(17.35, z - 0.05, 18.35, z + 0.05, 0.55, WOOD)
	_ob(Vector3(17.85, 0.72, 1.6), Vector3(0.62, 0.34, 1.95), Vector3.ZERO, "#4a3626")
	_ob(Vector3(17.85, 0.9, 1.6), Vector3(0.5, 0.02, 1.8), Vector3.ZERO, "#2a1e14")
	_ob(Vector3(19.0, 1.0, 0.3), Vector3(0.62, 1.95, 0.05), Vector3(-0.12, 0, 0), "#4e3a28")
	_collide(17.3, 0.5, 18.45, 2.7, 0.9)
	_collide(18.6, 0.15, 19.4, 0.5, 1.9)
	_round(26.9, 0.6, 0.06, 0.8, WOOD_DARK)
	_round(26.9, 0.6, 0.22, 0.08, "#8a8478", 0.8)
	_stool(26.6, 8.3)
	for k in 3:
		_ob(Vector3(26.6, 0.49 + k * 0.035, 8.3), Vector3(0.34, 0.03, 0.28), Vector3(0, 0.1 * k, 0), CLOTH)
	_ob(Vector3(25.0, 1.9, 0.18), Vector3(0.06, 0.7, 0.04), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(25.0, 2.05, 0.18), Vector3(0.36, 0.06, 0.04), Vector3.ZERO, WOOD_DARK)
	for k in 3:
		_ob(Vector3(19.0 + k * 0.5, 0.2, 8.5 - (k % 2) * 0.12), Vector3(0.45, 0.4, 0.38), Vector3(0, 0.2 * k, 0.05), "#c8c2b0")
	_collide(18.7, 8.2, 20.4, 8.85, 0.45)
	_box(20.3, 0.24, 23.2, 0.36, 0.012, "#dcd8cc", 0.03)
	for k in 8:
		_round(20.4 + k * 0.38, 0.3 + rng.randf_range(-0.05, 0.05), 0.04, 0.012, "#e8e4d8", 0.03)


func _bier(cx: float, cz: float, k: int) -> void:
	var l := 2.6
	_box(cx - l / 2.0, cz - 0.4, cx + l / 2.0, cz + 0.4, 0.06, WOOD, 0.62)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_box(cx + s * (l / 2.0 - 0.15) - 0.04, cz + t * 0.32 - 0.04, cx + s * (l / 2.0 - 0.15) + 0.04, cz + t * 0.32 + 0.04, 0.62, WOOD_DARK)
	_collide(cx - l / 2.0, cz - 0.4, cx + l / 2.0, cz + 0.4, 0.95)
	var shroud: String = [CLOTH, "#c2b89e", "#d6cdb8"][k]
	_ob(Vector3(cx - 0.15, 0.8, cz), Vector3(1.6, 0.24, 0.46), Vector3.ZERO, shroud)
	_ob(Vector3(cx + 0.82, 0.8, cz), Vector3(0.26, 0.22, 0.24), Vector3.ZERO, shroud)
	_ob(Vector3(cx - 0.95, 0.83, cz), Vector3(0.12, 0.2, 0.36), Vector3.ZERO, shroud)
	_ob(Vector3(cx + 0.55, 0.81, cz), Vector3(0.06, 0.25, 0.5), Vector3.ZERO, "#8a8270")
	_ob(Vector3(cx - 0.85, 0.81, cz), Vector3(0.06, 0.25, 0.5), Vector3.ZERO, "#8a8270")
	if k == 1:
		_ob(Vector3(cx + 0.1, 0.925, cz + 0.05), Vector3(0.5, 0.004, 0.25), Vector3(0, 0.3, 0), "#6a5a3a")
	var hx := cx + l / 2.0 + 0.35
	_round(hx, cz, 0.18, 0.04, IRON)
	_round(hx, cz, 0.03, 1.1, IRON)
	_round(hx, cz, 0.08, 0.03, IRON, 1.1)
	_round(hx, cz, 0.04, 0.12 + 0.06 * k, WAX[k], 1.13)
	_round(hx, cz, 0.07, 0.01, WAX[(k + 1) % 3], 1.13)
	_flame(hx, cz, 1.13 + 0.12 + 0.06 * k, 0.03)


func _kitchen() -> void:
	_block(17.15, 13.6, 18.55, 16.6, 0.5, HEARTH_STONE, 0.0, KITCHEN_STACK_CORNER)
	_box(17.9, 13.9, 17.96, 16.3, 0.45, "#1a1612", 0.5)
	for cheek: Array in [[13.6, 13.9], [16.3, 16.6]]:
		_block(17.15, cheek[0], 18.55, cheek[1], 0.45, HEARTH_STONE, 0.5, KITCHEN_STACK_CORNER)
	_block(17.15, 13.5, 18.9, 16.7, 0.9, "#8a7c62", 1.95, KITCHEN_STACK_CORNER)
	_block(17.15, 13.6, 18.55, 16.6, 1.0, HEARTH_STONE, 0.95, KITCHEN_STACK_CORNER)
	_block(17.15, 16.7, 18.6, 18.8, 1.3, "#7a6650", 0.0, KITCHEN_STACK_CORNER)
	_round(17.9, 17.75, 0.7, 0.35, "#7a6650", 1.3, "block")
	mb.pieces[-1].line = _post_at(KITCHEN_STACK_CORNER)
	_box(18.58, 17.3, 18.62, 18.2, 0.5, IRON, 0.55)
	_ob(Vector3(18.64, 0.8, 17.75), Vector3(0.04, 0.05, 0.14), Vector3.ZERO, IRON)
	_collide(17.15, 13.5, 18.9, 18.8, 2.85, "stone")
	_ob(Vector3(18.3, 1.3, 15.1), Vector3(0.03, 1.0, 0.03), Vector3.ZERO, IRON)
	_round(18.2, 15.1, 0.2, 0.24, "#1e1e20", 0.55)
	_ob(Vector3(18.3, 0.75, 14.4), Vector3(0.03, 0.03, 0.9), Vector3.ZERO, IRON)
	_ob(Vector3(18.3, 0.75, 14.35), Vector3(0.18, 0.14, 0.24), Vector3(0, 0, 0.3), "#8a4a2a")
	for sz: float in [13.97, 14.83]:
		_ob(Vector3(18.3, 0.39, sz), Vector3(0.04, 0.78, 0.04), Vector3.ZERO, IRON)
	_logs(17.2, 18.9, 5, 4, 0.8)
	_collide(17.15, 18.85, 18.05, 19.85, 0.75)
	var cx := 22.6
	var cz := 14.9
	_box(cx - 1.3, cz - 0.5, cx + 1.3, cz + 0.5, 0.1, "#8a6e4a", 0.78)
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			_box(cx + s * 1.18 - 0.06, cz + t * 0.4 - 0.06, cx + s * 1.18 + 0.06, cz + t * 0.4 + 0.06, 0.78, WOOD)
	_box(cx - 1.2, cz - 0.42, cx + 1.2, cz + 0.42, 0.04, WOOD_DARK, 0.2)
	_collide(cx - 1.3, cz - 0.5, cx + 1.3, cz + 0.5, 0.88)
	var y := 0.88
	_ob(Vector3(cx - 0.7, y + 0.06, cz - 0.1), Vector3(0.7, 0.12, 0.4), Vector3(0, 0.1, 0), "#7a5c3a")
	_ob(Vector3(cx - 0.7, y + 0.11, cz - 0.1), Vector3(0.6, 0.02, 0.3), Vector3(0, 0.1, 0), "#d8ccb0")
	_ob(Vector3(cx - 0.4, y + 0.005, cz + 0.3), Vector3(0.5, 0.004, 0.3), Vector3(0, 0.6, 0), "#d8d2c0")
	_ob(Vector3(cx - 0.3, y + 0.03, cz + 0.3), Vector3(0.4, 0.05, 0.05), Vector3(0, 0.4, 0), "#a8885a")
	_ob(Vector3(cx + 0.4, y + 0.04, cz - 0.15), Vector3(0.36, 0.08, 0.24), Vector3(0, -0.2, 0), "#7a5c3a")
	_ob(Vector3(cx + 0.42, y + 0.15, cz - 0.15), Vector3(0.2, 0.12, 0.02), Vector3(0, -0.2, 0.2), "#8a8c92")
	_ob(Vector3(cx + 0.58, y + 0.2, cz - 0.17), Vector3(0.12, 0.03, 0.03), Vector3(0, -0.2, 0.2), WOOD_DARK)
	_ob(Vector3(cx + 0.9, y + 0.07, cz + 0.2), Vector3(0.3, 0.14, 0.2), Vector3(0, 0.5, 0), "#e8d8c0")
	_round(cx + 0.1, cz + 0.25, 0.12, 0.14, "#4a6a32", y)
	for k in 5:
		_round(cx + 0.3 + rng.randf_range(-0.2, 0.3), cz + 0.3 + rng.randf_range(-0.1, 0.1), 0.045, 0.07, ["#d8c8b0", "#a8784a", "#c8b088"][k % 3], y)
	_bowl(cx + 1.0, cz - 0.25, y)
	_round(cx - 1.05, cz + 0.28, 0.08, 0.09, "#8a8478", y)
	_ob(Vector3(cx - 1.02, y + 0.12, cz + 0.3), Vector3(0.03, 0.16, 0.03), Vector3(0.4, 0, 0.2), "#a8a090")
	_box(19.4, 19.3, 23.8, 19.85, 0.92, "#4e3826")
	_box(19.35, 19.25, 23.85, 19.85, 0.04, OAK, 0.92)
	_collide(19.35, 19.25, 23.85, 19.85, 0.96)
	for k in 8:
		_ob(Vector3(19.7 + k * 0.52, 1.08, 19.65), Vector3(0.24, 0.24, 0.015), Vector3(0.15, 0, 0), [PEWTER, CLAY][k % 2])
	_barrel(27.3, 13.9, 0.4, 0.9, "#6a5440")
	_barrel(27.3, 14.8, 0.4, 0.9, "#5e4a38")
	_round(27.3, 13.9, 0.36, 0.006, "#e0d8c8", 0.92)
	_collide(26.85, 13.45, 27.85, 15.25, 0.95)
	for k in 4:
		_ob(Vector3(27.2 - (k % 2) * 0.4, 0.22 + int(k / 2.0) * 0.36, 18.9 + (k % 2) * 0.3), Vector3(0.55, 0.42, 0.45),
			Vector3(0, 0.3 * k, 0.05), "#a89a72")
	_collide(26.5, 18.4, 27.85, 19.85, 0.8)
	_round(26.0, 19.4, 0.2, 0.75, "#6a5440")
	_ob(Vector3(26.0, 0.95, 19.4), Vector3(0.03, 0.5, 0.03), Vector3(0.1, 0, 0), "#8a6a42")
	_collide(25.75, 19.15, 26.25, 19.65, 0.8)
	_barrel(27.3, 16.0, 0.45, 1.0, "#4e3a28")
	_round(27.3, 16.0, 0.41, 0.006, "#28363a", 0.94)
	_collide(26.8, 15.5, 27.85, 16.5, 1.0)
	_round(26.6, 16.9, 0.14, 0.28, "#6a5a48")
	_ob(Vector3(25.2, 0.12, 17.4), Vector3(0.3, 0.22, 0.3), Vector3(PI / 2.0, 0.4, 0), "#6a5a48")
	for k in 6:
		_ob(Vector3(19.8 + k * 0.7, 2.25, 19.815), Vector3(0.12, 0.34, 0.08), Vector3(0, 0, rng.randf_range(-0.1, 0.1)),
			["#5a6a3a", "#6a6a42", "#4a5a32"][k % 3], { "occ": g, "line": [2.0, o.y + 20.0] })


func _stair() -> void:
	var foot := 26.6
	var run := 0.43
	var rise := 0.205
	var n := 14
	for k in n:
		var x1 := foot - k * run
		_box(x1 - run, 9.15, x1, 10.3, (k + 1) * rise, "#5a4030" if k % 2 == 0 else "#543c2c")
		_box(x1 - run - 0.02, 9.15, x1 - run + 0.04, 10.32, 0.03, "#3e2a1c", (k + 1) * rise - 0.022)
	var top := foot - n * run
	var b := Basis(Vector3.FORWARD, atan2(rise, run))
	var mid := Vector3((top + foot) / 2.0, n * rise / 2.0 + 0.85, 10.32)
	_ob(mid, Vector3(n * run * 1.08, 0.06, 0.06), b.get_euler(), WOOD_DARK)
	for k in range(1, n, 3):
		var x := foot - k * run - run / 2.0
		_ob(Vector3(x, (k + 1) * rise + 0.42, 10.3), Vector3(0.05, 0.85, 0.05), Vector3.ZERO, WOOD_DARK)
	_box(top + 0.3, 10.3, top + 1.3, 10.33, 1.4, "#3a2a1c", 0.1)
	_ob(Vector3(top + 1.1, 0.8, 10.36), Vector3(0.04, 0.08, 0.04), Vector3.ZERO, IRON)
	_collide(top, 9.15, foot, 10.35, 1.2)


const SIGN_LIT_LANTERN := [
	[0.39, 0.29, 0.018, 0.06, 0.0, "#b8943a", 0.09],
	[0.39, 0.25, 0.1, 0.025, 0.0, "#b8943a", 0.09],
	[0.39, 0.13, 0.17, 0.2, 0.0, "#ffe9a8", 0.08],
	[0.31, 0.13, 0.02, 0.22, 0.0, "#b8943a", 0.09],
	[0.47, 0.13, 0.02, 0.22, 0.0, "#b8943a", 0.09],
	[0.39, 0.02, 0.12, 0.025, 0.0, "#b8943a", 0.09],
]

const SIGN_LANTERN_FLAME := [0.39, 0.13, 0.04, 0.08, "#ffd890", 0.1]


func _sign() -> void:
	var door := Vector2(o.x + 9.2, o.y + 20.0)
	var wh := 2.9
	var ln := { "occ": g, "line": [2.0, door.y] }
	var base := Vector3(door.x, 0, door.y)
	var out := Vector3(0, 0, 1)
	var yaw := -PI / 2.0
	var put := func(u: float, y: float, size: Vector3, roll: float, col: String, fat := 0.0) -> void:
		mb.obox(g, base + out * u + Vector3(0, y, 0), Vector3(size.x, size.y, size.z + fat), Vector3(0, yaw, roll), col, ln)
	var iron := "#2a2b2f"
	var bw := 1.15
	var bh := 0.8
	var bu := 0.3 + bw / 2.0
	var by := wh - 0.25 - bh / 2.0
	put.call((bu + bw / 2.0 + 0.2) / 2.0, wh - 0.1, Vector3(bu + bw / 2.0 + 0.2, 0.06, 0.06), 0.0, iron)
	put.call(0.12, wh - 0.35, Vector3(0.06, 0.5, 0.06), 0.0, iron)
	put.call(0.34, wh - 0.3, Vector3(0.5, 0.04, 0.04), 0.78, iron)
	for u: float in [bu - bw / 2.0 + 0.1, bu + bw / 2.0 - 0.1]:
		put.call(u, wh - 0.17, Vector3(0.025, 0.12, 0.025), 0.0, iron)
	put.call(bu, by, Vector3(bw, bh, 0.05), 0.0, "#24302e")
	for e: float in [1.0, -1.0]:
		put.call(bu, by + e * bh / 2.0, Vector3(bw + 0.04, 0.04, 0.0), 0.0, "#5a4430", 0.07)
		put.call(bu + e * bw / 2.0, by, Vector3(0.04, bh + 0.04, 0.0), 0.0, "#5a4430", 0.07)
	var mark := func(du: float, dy: float, w: float, h: float, roll: float, col: String) -> void:
		put.call(bu + du, by + dy, Vector3(w, h, 0.0), roll, col, 0.07)
	mark.call(0.0, 0.3, 0.07, 0.07, 0.785, "#b8943a")
	mark.call(0.0, 0.22, 0.26, 0.06, 0.0, "#b8943a")
	mark.call(0.0, 0.03, 0.2, 0.3, 0.0, "#e8c870")
	for s: float in [-1.0, 1.0]:
		mark.call(s * 0.12, 0.03, 0.035, 0.36, 0.0, "#b8943a")
	mark.call(0.0, -0.16, 0.28, 0.05, 0.0, "#b8943a")
	for k in 4:
		mark.call(-0.42 + k * 0.28, -0.12, 0.3, 0.035, 0.35 if k % 2 == 0 else -0.35, "#6a9a98")
	mark.call(0.0, -0.26, 1.0, 0.16, 0.0, "#2e5a5a")
	mark.call(0.0, -0.24, 0.18, 0.08, 0.0, "#6fbfb0")
	mb.in_era(Era.AFTER, func() -> void:
		for m: Array in SIGN_LIT_LANTERN:
			put.call(bu + float(m[0]), by + float(m[1]), Vector3(float(m[2]), float(m[3]), 0.0), float(m[4]), String(m[5]), float(m[6]))
		var f := SIGN_LANTERN_FLAME
		var at := base + out * (bu + float(f[0]))
		var half := Vector2(float(f[5]), float(f[2])) / 2.0
		mb.piece("glow", g, [at.x - half.x, at.z - half.y, at.x + half.x, at.z + half.y], float(f[3]), String(f[4]),
			by + float(f[1]) - float(f[3]) / 2.0))


func _yard() -> void:
	_box(4.8, 20.15, 8.2, 20.85, 0.1, "#6e6a62")
	_barrel(4.2, 20.65, 0.38, 0.9)
	_barrel(3.4, 20.75, 0.34, 0.8, "#4e3a28")
	_collide(2.95, 20.2, 4.65, 21.15, 0.95)
	_bench(12.0, 20.55, 2.4)
	_box(14.0, 22.1, 16.2, 22.8, 0.55, "#5a5650")
	_box(14.1, 22.2, 16.1, 22.7, 0.005, "#24302e", 0.5)
	_collide(14.0, 22.1, 16.2, 22.8, 0.6)
	for x: float in [17.0, 20.0]:
		_round(x, 22.45, 0.08, 1.0, WOOD_DARK)
	_ob(Vector3(18.5, 0.95, 22.45), Vector3(3.2, 0.08, 0.08), Vector3.ZERO, WOOD)
	_collide(16.9, 22.35, 20.1, 22.55, 1.0)
	_table(10.0, 26.5, 2.4)
	_tankard(9.4, 26.4, 0.76)
	_tankard(10.6, 26.6, 0.76, "#6a4a30")
	_table(16.5, 28.2, 2.4, 1)
	_stool(17.0, 29.0)
	_bottle(16.2, 28.1, 0.76, 0.28, BOTTLES[1])
	var c := Vector3(23.6, 0.0, 25.8)
	var b := Basis(Vector3.UP, 0.35) * Basis(Vector3.FORWARD, 0.1)
	_pose([[Vector3(0, 0.62, 0), Vector3(2.8, 0.1, 1.4)], [Vector3(-1.9, 0.62, 0.35), Vector3(1.4, 0.07, 0.07)],
		[Vector3(-1.9, 0.62, -0.35), Vector3(1.4, 0.07, 0.07)], [Vector3(0.3, 0.42, 0), Vector3(0.1, 0.1, 1.7)]], c, b,
		[OAK, WOOD_DARK, WOOD_DARK, IRON], false)
	_wheel(c + b * Vector3(0.3, 0.45, 0.82), 0.35 + PI / 2.0, 0.45)
	_ob(c + Vector3(0.6, 0.04, -1.25), Vector3(0.9, 0.9, 0.08), Vector3(PI / 2.0, 0.4, 0), "#4a3626")
	for k in 3:
		_cask(c + b * Vector3(-0.85 + k * 0.85, 1.0, 0.0), 0.35, 0.95, 0.36, "#5a4430")
	_collide_along(Vector2(c.x - 0.3, c.z - 0.1), 0.35, 3.4, 1.4, 1.3)
	for k in 4:
		_barrel(26.0 + (k % 2) * 0.85, 21.0 + int(k / 2.0) * 0.85, 0.38, 0.85, ["#5a4430", "#4e3a28"][k % 2])
	_barrel(26.45, 21.4, 0.34, 0.7, "#5e4632", 0.86)
	_collide(25.55, 20.55, 27.3, 22.3, 1.6)
	_logs(22.0, 20.2, 5, 5, 3.0)
	_collide(22.0, 20.15, 25.0, 21.05, 0.8)
	_round(26.2, 30.6, 1.0, 0.35, "#3a3226")
	_round(26.0, 30.5, 0.6, 0.55, "#4a3e2c")


func _wheel(c: Vector3, yaw: float, r: float) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		_ob(c + Basis(Vector3.UP, yaw) * Vector3(cos(a) * r, sin(a) * r, 0), Vector3(r * 0.8, 0.07, 0.06), Vector3(0, yaw, a + PI / 2.0), WOOD_DARK)
	for k in 4:
		_ob(c, Vector3(r * 1.9, 0.04, 0.04), Vector3(0, yaw, PI / 4.0 * k), WOOD)
	_ob(c, Vector3(0.12, 0.12, 0.18), Vector3(0, yaw, 0), IRON)


func _round_back() -> void:
	var hatch: Array = mb.layout.data.get("cellar", {}).get("hatch", [])
	if not hatch.is_empty():
		var x0 := float(hatch[0]) - o.x
		var z0 := float(hatch[1]) - o.y
		var x1 := float(hatch[2]) - o.x
		var z1 := float(hatch[3]) - o.y
		_box(x0 - 0.12, z0 - 0.12, x1, z0, 0.3, "#6e6a62")
		_box(x0 - 0.12, z1, x1, z1 + 0.12, 0.3, "#6e6a62")
		_box(x0 - 0.12, z0, x0, z1, 0.22, "#6e6a62")
	_logs(-1.0, 4.0, 20, 7, 0.85)
	_collide(-1.05, 3.95, -0.15, 7.6, 1.1)
	_round(-2.2, 6.7, 0.3, 0.45, "#5a4630")
	_ob(Vector3(-2.2, 0.62, 6.7), Vector3(0.05, 0.4, 0.04), Vector3(0, 0.3, 0.5), "#8a6a42")
	_ob(Vector3(-2.12, 0.48, 6.66), Vector3(0.18, 0.1, 0.02), Vector3(0, 0.3, 0.5), "#8a8c92")
	_collide(-2.5, 6.4, -1.9, 7.0, 0.5)
	_ob(Vector3(-0.32, 0.5, 3.75), Vector3(0.9, 0.9, 0.08), Vector3(0, PI / 2.0, 0.15), WOOD_DARK)
	_barrel(-0.5, 0.45, 0.28, 0.55, "#4e3a28")
	_collide(-0.8, 0.15, -0.15, 0.75, 0.6)


func _cellar_stair() -> void:
	var foot := 5.2
	var run := 0.35
	var rise := 0.21
	var n := 14
	for k in n:
		var x1 := foot - k * run
		_box(x1 - run, 0.15, x1, 2.0, (k + 1) * rise, "#5e564c" if k % 2 == 0 else "#56504a")
	_box(0.15, 2.0, foot, 2.12, 0.7, "#4c3c2e", n * rise - 0.4)
	_collide(0.15, 0.15, foot + 0.02, 2.1, 1.2, "stone")
	_light(1.0, 3.4, 1.1, "still", "c8d8e0", 3.5, 6.0)
	var rail_foot := 0.85
	var rail_top := 2.9
	var rail_run := (rail_top - rail_foot) * run / rise
	var pitch := atan2(rise, run)
	_ob(Vector3(foot - rail_run / 2.0, (rail_foot + rail_top) / 2.0, 0.2), Vector3(rail_run / cos(pitch), 0.03, 0.03),
		Vector3(0, 0, -pitch), "#8a7a5a")
	_ob(Vector3(foot + 0.2, 1.7, 0.2), Vector3(0.14, 0.2, 0.14), Vector3.ZERO, "#3a3a36")


func _cellar_casks() -> void:
	_box(0.3, 3.1, 2.0, 3.25, 0.3, WOOD_DARK)
	_box(0.3, 3.1, 0.45, 11.6, 0.3, WOOD_DARK)
	_box(1.85, 3.1, 2.0, 11.6, 0.3, WOOD_DARK)
	for k in 5:
		_cask(Vector3(1.15, 0.95, 3.85 + k * 1.6), PI / 2.0, 1.3, 0.66, ["#5a4430", "#4e3a28", "#5e4632", "#523e2c", "#584230"][k], true)
	_collide(0.15, 3.0, 2.1, 11.75, 1.6)
	for j in 3:
		for k in 3 - j:
			_cask(Vector3(6.4 + k * 0.62 + j * 0.31, 0.28 + j * 0.5, 6.9), 0.0, 0.6, 0.28, ["#5a4430", "#4e3a28"][(j + k) % 2])
	_collide(5.95, 6.5, 8.35, 7.3, 1.3)
	for k in 7:
		_ob(Vector3(8.8 + rng.randf_range(-0.5, 0.6), 0.22 + (0.3 if k > 4 else 0.0), 10.6 + rng.randf_range(-0.5, 0.6)),
			Vector3(0.6, 0.42, 0.45), Vector3(0, rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), ["#a89a72", "#9a8c66"][k % 2])
	_collide(8.0, 9.8, 9.7, 11.5, 0.7)
	_ob(Vector3(4.2, 0.03, 9.8), Vector3(1.6, 0.004, 1.1), Vector3(0, 0.3, 0), "#2a2218")
	for k in 9:
		var a := TAU * k / 9.0
		_ob(Vector3(4.2 + cos(a) * rng.randf_range(0.2, 0.7), 0.05, 9.8 + sin(a) * rng.randf_range(0.2, 0.6)), Vector3(0.9, 0.03, 0.12),
			Vector3(0, a + rng.randf_range(-0.4, 0.4), 0.05), "#5a4430")
	_ob(Vector3(4.3, 0.2, 9.7), Vector3(0.7, 0.04, 0.7), Vector3(0.4, 0.2, 0), IRON)


func _cellar_stores() -> void:
	var x0 := 5.4
	var x1 := 7.3
	for x: float in [x0, (x0 + x1) / 2.0, x1]:
		_box(x - 0.04, 0.15, x + 0.04, 0.62, 2.3, WOOD_DARK)
	for y: float in [0.6, 1.2, 1.8]:
		_box(x0, 0.15, x1, 0.6, 0.04, OAK, y - 0.04)
		var x := x0 + 0.2
		while x < x1 - 0.15:
			var roll := rng.randf()
			if roll < 0.35:
				_round(x, 0.38, 0.1, 0.22, ["#6a5a48", "#8a7a5a", "#5a4a3a"][rng.randi() % 3], y)
				_round(x, 0.38, 0.105, 0.02, "#3a2e22", y + 0.22)
				x += 0.26
			elif roll < 0.55:
				_round(x + 0.05, 0.38, 0.15, 0.1, "#c8a040", y)
				_round(x + 0.05, 0.38, 0.13, 0.08, "#b89038", y + 0.1)
				x += 0.36
			elif roll < 0.8:
				_bottle(x, 0.36, y, 0.26, BOTTLES[rng.randi() % BOTTLES.size()])
				x += 0.13
			else:
				_jug(x, 0.36, y)
				x += 0.22
	_collide(x0 - 0.05, 0.15, x1 + 0.05, 0.65, 2.3)
	_box(x0, 0.95, x1, 1.05, 0.08, WOOD_DARK, 2.55)
	for bx: float in [x0 + 0.05, x1 - 0.05]:
		_box(bx - 0.03, 0.12, bx + 0.03, 1.05, 0.06, WOOD_DARK, 2.63)
	for k in 2:
		var hx := x0 + 0.5 + k * 0.9
		_ob(Vector3(hx, 2.42, 1.0), Vector3(0.02, 0.22, 0.02), Vector3.ZERO, IRON)
		_ob(Vector3(hx, 2.05, 1.0), Vector3(0.24, 0.5, 0.2), Vector3(0, 0.3 * k, 0.08), ["#7a3a2a", "#8a4a30"][k % 2])


func _brewhouse() -> void:
	var cp := Vector2(13.4, 2.0)
	_round(cp.x, cp.y, 1.05, 0.55, "#6a4a3a")
	_box(cp.x - 0.3, cp.y + 0.95, cp.x + 0.3, cp.y + 1.08, 0.35, "#141210", 0.06)
	_round(cp.x, cp.y, 0.92, 0.75, "#8a5530", 0.55)
	_round(cp.x, cp.y, 0.97, 0.06, "#6a4022", 1.28)
	_round(cp.x, cp.y, 0.84, 0.006, "#20261e", 1.3)
	mb.circle(o.x + cp.x, o.y + cp.y, 1.05, 1.35, "stone")
	for v: Array in [[16.6, 1.5, 0.95, 2.3], [16.6, 4.3, 0.85, 2.0]]:
		_barrel(float(v[0]), float(v[1]), float(v[2]), float(v[3]), "#5a4030")
		_round(float(v[0]), float(v[1]), float(v[2]) + 0.012, 0.05, IRON, float(v[3]) * 0.5)
		mb.circle(o.x + float(v[0]), o.y + float(v[1]), float(v[2]), float(v[3]), "prop", { "surface": "wood" })
	_ob(Vector3(15.5, 1.15, 2.6), Vector3(0.06, 2.4, 0.4), Vector3(0, 0, -0.32), WOOD)
	for k in 5:
		_ob(Vector3(15.5 + 0.38 * (k - 2) * 0.32, 0.3 + k * 0.45, 2.6), Vector3(0.06, 0.04, 0.42), Vector3.ZERO, WOOD)
	for k in 2:
		_ob(Vector3(12.25 + k * 0.15, 0.9, 1.0), Vector3(0.05, 1.7, 0.05), Vector3(0.15, 0, 0.3 - 0.15 * k), "#8a6a42")
		_ob(Vector3(12.0 + k * 0.15, 0.15, 0.95), Vector3(0.2, 0.3, 0.03), Vector3(0.15, 0, 0.3 - 0.15 * k), "#8a6a42")
	for k in 5:
		_ob(Vector3(12.3 + k * 0.7, 0.24, 11.5), Vector3(0.6, 0.46, 0.5), Vector3(0, 0.15 * k, 0.04), "#a89a72")
	_collide(11.9, 11.15, 15.7, 11.85, 0.6)
	mb.in_era(Era.PRESENT, _pipe_from_the_lake)
	var p := Vector3(15.65, 0, 4.3)
	_ob(p + Vector3(0.1, 0.32, 0), Vector3(0.4, 0.6, 0.55), Vector3(0, 0, 0.25), "#4a3a2a")
	_ob(p + Vector3(-0.05, 0.35, 0), Vector3(0.05, 0.55, 0.45), Vector3(0, 0, 0.25), "#6a5a40")
	_ob(p + Vector3(-0.0, 0.72, 0.02), Vector3(0.2, 0.22, 0.22), Vector3(0.2, 0.4, 0.45), BONE)
	for s: float in [-1.0, 1.0]:
		_ob(p + Vector3(-0.42, 0.1, s * 0.13), Vector3(0.45, 0.08, 0.08), Vector3(0, s * 0.15, 0), BONE)
		_ob(p + Vector3(-0.68, 0.05, s * 0.15), Vector3(0.2, 0.08, 0.12), Vector3(0, s * 0.2, 0), "#2a2018")
	_ob(p + Vector3(-0.15, 0.3, 0.32), Vector3(0.3, 0.05, 0.05), Vector3(0, 0.4, 0.3), BONE)
	_tankard(p.x - 0.45, p.z + 0.5, 0.0)
	_collide(p.x - 0.8, p.z - 0.35, p.x + 0.3, p.z + 0.55, 0.6)


func _pipe_from_the_lake() -> void:
	const LEAD := "#55595e"
	var px := 13.8
	_ob(Vector3(px, 2.45, 0.7), Vector3(0.13, 0.13, 1.1), Vector3.ZERO, LEAD)
	_ob(Vector3(px, 1.85, 1.25), Vector3(0.13, 1.2, 0.13), Vector3.ZERO, LEAD)
	_ob(Vector3(15.0, 1.1, 1.85), Vector3(1.4, 0.11, 0.11), Vector3.ZERO, LEAD)
	_ob(Vector3(px, 2.45, 0.18), Vector3(0.3, 0.3, 0.05), Vector3.ZERO, "#3a3d40")
	for j: Vector3 in [Vector3(px, 2.45, 0.24), Vector3(px, 2.45, 1.25), Vector3(14.32, 1.1, 1.85), Vector3(15.7, 1.1, 1.85)]:
		_glow(j.x - 0.1, j.z - 0.1, j.x + 0.1, j.z + 0.1, 0.06, j.y - 0.03)
	for k in 4:
		_glow(14.88 + k * 0.01, 1.83, 14.92 + k * 0.01, 1.87, 0.05, 0.95 - k * 0.24, "#4fb8aa")
	_glow(14.45, 1.55, 15.4, 2.35, 0.004, 0.035, "#2a6a62")
	_glow(14.65, 1.7, 15.2, 2.15, 0.004, 0.04, "#3f9a8e")
	_pipe_light(14.4, 1.9, 1.5, "8ffff0", 3.0, 7.0)
	_pipe_light(14.9, 0.4, 2.0, "6fe8d8", 1.2, 3.5)
