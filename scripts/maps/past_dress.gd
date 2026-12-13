class_name PastDress
extends ChapelDress

const SIGHT_REACH := 4.0
const POLE := "#3a2a1c"
const POLE_TOP := 7.4
const CROWN := 7.0
const BANDS := ["#a8282a", "#e0d8c4", "#2a6a3a"]
const RIBBONS := ["#b8282a", "#2a4a9a", "#d8b028", "#2a7a3a", "#e8e0d0", "#c85a8a"]
const LEAVES := ["#2e5a26", "#3a6a2c", "#264a20"]
const FLOWERS := ["#e8e0d0", "#e0b830", "#c83a3a", "#d87aa0"]
const TRESTLE := "#6a5034"
const TRESTLE_TOP := "#7a5c3c"
const TABLES := [[Vector2(1.4, 20.6), 3.0], [Vector2(4.4, 24.2), 3.0]]
const TABLE_TOP := 0.74
const BENCH_TOP := 0.45
const BENCH_OUT := 0.62
const BARREL := Vector3(12.3, 0.8, 18.2)
const CROWD := Vector3(5.6, 1.3, 19.6)
const WELL_RIDGE := [Vector3(-2.8, 2.62, 22.0), Vector3(-5.2, 2.62, 22.0)]
const STALL_POLES := [Vector2(-2.5, 28.0), Vector2(-7.0, 28.0), Vector2(6.0, 28.0)]
const STALL_POLE_TOP := 3.05
const CROSS_TOP := Vector3(0.0, 3.3, 16.6)
const MAYPOLE_LINE := Vector3(8.65, 4.4, 16.0)
const SAG := 0.07
const FLAG_GAP := 0.34
const CORD := "#3a3226"
const PEWTER := "#8a8a82"
const BREAD := "#a8743a"
const SHELL := "#e8dcc0"
const SHELL_DARK := "#c8b490"
const SHELL_DROP := 0.2
const SHELL_PROUD := 0.068
const OAK := "#5a3e26"
const CLEAN_OAK := "#8a6a44"
const STRAW := ["#c8a858", "#b8983e", "#a88838"]
const CHAR := "#2a2018"
const GILT := ["#d8b040", "#b08a28"]
const STAND_REACH_HALF := Vector2(0.36, 0.23)
const BUNK_W := 0.85
const BUNK_L := 1.9
const BUNK_GAP := 0.3
const FLETCHER_BENCH := Vector2(2.0, 0.8)
const FLETCHER_FROM_THE_DOOR := 0.9
const FLETCHER_OFF_THE_WALL := 0.95


static func dress(mb_: MapBuilder) -> void:
	var d := PastDress.new()
	d.mb = mb_
	d.o = Vector2.ZERO
	d.rng.seed = 61
	var past: Dictionary = mb_.layout.data.get("past", {})
	var sights: Array = []
	for f: Dictionary in past.get("figures", []):
		if f.has("sight"):
			sights.append({ "cue": String(f.sight), "at": Figures._v3(f.at), "reach": SIGHT_REACH, "place": String(f.get("place", "above")) })
	var spots := {}
	for e: Dictionary in mb_.layout.data.get("dressing", []):
		d.g = String(e.get("area", "V"))
		match String(e.kind):
			"gibbet":
				var post := Vector2(float(e.at[0]) + MapBuilder.GIBBET_POST, float(e.at[1]))
				mb_.in_era(Era.PAST, d._maypole.bind(post))
				sights.append({ "cue": "lantern_maypole", "at": Vector3(post.x, 0, post.y), "reach": SIGHT_REACH, "place": "above" })
			"square":
				mb_.in_era(Era.PAST, d._feast)
				spots.crowd = CROWD
			"ruin":
				if not e.has("whole"):
					continue
				var r := MapBuilder._floats(e.rect)
				match String(e.name):
					"hostel":
						spots.stand = d._hostel(r)
					"the reeve's house":
						sights.append(d._reeves_house(r))
					"watch post":
						mb_.in_era(Era.PAST, d._guardroom.bind(r))
					"burnt house":
						mb_.in_era(Era.PAST, d._weaving_room.bind(r))
	var lantern: Dictionary = mb_.quest.get("lantern", {})
	if lantern.is_empty():
		return
	lantern.merge(spots)
	(lantern.sights as Array).append_array(sights)


func _ribbon_line(a: Vector3, b: Vector3, w: float, col: String) -> void:
	var dir := b - a
	var basis := Basis.looking_at(dir.normalized(), Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)
	_ob((a + b) / 2.0, Vector3(w, 0.008, dir.length()), basis.get_euler(), col)


func _maypole(post: Vector2) -> void:
	_ob(Vector3(post.x, (5.5 + POLE_TOP) / 2.0, post.y), Vector3(0.22, POLE_TOP - 5.5, 0.22), Vector3.ZERO, POLE)
	var y := 1.0
	var k := 0
	while y < CROWN - 0.3:
		var wide := 0.3 if y < 5.5 else 0.26
		_ob(Vector3(post.x, y, post.y), Vector3(wide, 0.1, wide), Vector3(0, k * 0.35, 0.22), BANDS[k % BANDS.size()])
		y += 0.42
		k += 1
	_ob(Vector3(post.x, POLE_TOP + 0.08, post.y), Vector3(0.18, 0.16, 0.18), Vector3(0, 0.785, 0), "#c8a040")
	var crown := CROWN + 0.28
	for i in 12:
		var a := TAU * i / 12.0
		var at := Vector3(post.x + cos(a) * 0.46, crown, post.y + sin(a) * 0.46)
		_ob(at, Vector3(0.28, 0.13, 0.16), Vector3(0.2 * (i % 2), -a + PI / 2.0, 0.15), LEAVES[i % LEAVES.size()])
		_ob(at + Vector3(0, 0.08, 0), Vector3(0.07, 0.06, 0.07), Vector3(0, a, 0), FLOWERS[i % FLOWERS.size()])
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_ob(Vector3(post.x + cos(a) * 0.24, crown - 0.02, post.y + sin(a) * 0.24), Vector3(0.42, 0.03, 0.03), Vector3(0, -a, 0), POLE)


func _feast() -> void:
	for t: Array in TABLES:
		_trestle(t[0], float(t[1]))
	_feast_board(Vector2(1.4, 20.6), 3.0)
	_feast_board(Vector2(4.4, 24.2), 3.0)
	_round(BARREL.x, BARREL.z, 0.34, BARREL.y - 0.04, "#5a4430")
	for hy: float in [0.16, BARREL.y - 0.22]:
		_round(BARREL.x, BARREL.z, 0.355, 0.05, "#3a3b40", hy)
	_round(BARREL.x, BARREL.z, 0.32, 0.04, "#4a3626", BARREL.y - 0.04)
	for p: Vector2 in STALL_POLES:
		_round(p.x, p.y, 0.035, STALL_POLE_TOP - 2.05, POLE, 2.05)
		_ob(Vector3(p.x + 0.12, STALL_POLE_TOP - 0.1, p.y), Vector3(0.22, 0.14, 0.008), Vector3(0, 0, -0.1), RIBBONS[0])
	var tops := STALL_POLES.map(func(p: Vector2) -> Vector3: return Vector3(p.x, STALL_POLE_TOP - 0.05, p.y))
	_bunting(WELL_RIDGE[0], tops[0])
	_bunting(WELL_RIDGE[1], tops[1])
	_bunting(WELL_RIDGE[0], tops[2])
	_bunting(WELL_RIDGE[0], CROSS_TOP)
	_bunting(CROSS_TOP + Vector3(0.12, 0, -0.1), MAYPOLE_LINE)


func _trestle(c: Vector2, len_: float) -> void:
	_ob(Vector3(c.x, TABLE_TOP - 0.025, c.y), Vector3(len_, 0.05, 0.78), Vector3.ZERO, TRESTLE_TOP)
	for sx: float in [-1.0, 1.0]:
		var x := c.x + sx * (len_ / 2.0 - 0.35)
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(x, (TABLE_TOP - 0.05) / 2.0, c.y + sz * 0.17), Vector3(0.06, TABLE_TOP - 0.02, 0.06), Vector3(sz * 0.32, 0, 0), TRESTLE)
		_ob(Vector3(x, 0.3, c.y), Vector3(0.05, 0.05, 0.34), Vector3.ZERO, TRESTLE)
	for sz: float in [-1.0, 1.0]:
		var z := c.y + sz * BENCH_OUT
		_ob(Vector3(c.x, BENCH_TOP - 0.025, z), Vector3(len_ - 0.1, 0.05, 0.28), Vector3.ZERO, TRESTLE_TOP)
		for sx: float in [-1.0, 1.0]:
			_ob(Vector3(c.x + sx * (len_ / 2.0 - 0.3), (BENCH_TOP - 0.05) / 2.0, z), Vector3(0.06, BENCH_TOP - 0.05, 0.24), Vector3.ZERO, TRESTLE)


func _feast_board(c: Vector2, len_: float) -> void:
	var y := TABLE_TOP
	for k in 2:
		var x := c.x - len_ * 0.3 + k * len_ * 0.6
		_ob(Vector3(x, y + 0.012, c.y), Vector3(0.42, 0.024, 0.3), Vector3(0, 0.1 * k, 0), PEWTER)
		_ob(Vector3(x, y + 0.08, c.y), Vector3(0.24, 0.11, 0.16), Vector3(0, 0.3 - 0.5 * k, 0), "#8a4a28")
		_ob(Vector3(x + 0.2, y + 0.1, c.y + 0.04), Vector3(0.06, 0.04, 0.04), Vector3(0, 0.4, 0.5), "#d8cfb8")
	for k in 3:
		_ob(Vector3(c.x - 0.25 + k * 0.28, y + 0.05, c.y + rng.randf_range(-0.15, 0.15)), Vector3(0.22, 0.1, 0.13),
			Vector3(0, rng.randf_range(-0.6, 0.6), 0), BREAD)
	for k in 2:
		var at := Vector3(c.x + (k - 0.5) * len_ * 0.42, y + 0.11, c.y + 0.08 * (1 - 2 * k))
		_ob(at, Vector3(0.13, 0.22, 0.13), Vector3(0, 0.4 * k, 0), "#9a6a42")
		_ob(at + Vector3(0, 0.13, 0), Vector3(0.07, 0.04, 0.07), Vector3.ZERO, "#7a5232")
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		var x := c.x - len_ * 0.4 + (k / 2) * len_ * 0.38 + rng.randf_range(-0.1, 0.1)
		_ob(Vector3(x, y + 0.055, c.y + side * 0.26), Vector3(0.08, 0.11, 0.08), Vector3(0, rng.randf() * TAU, 0), PEWTER)
	for k in 5:
		_ob(Vector3(c.x + rng.randf_range(-len_ * 0.45, len_ * 0.45), y + 0.03, c.y + rng.randf_range(-0.2, 0.2)),
			Vector3(0.07, 0.06, 0.07), Vector3(0, rng.randf() * TAU, 0), ["#8a2a1e", "#a8a040", "#6a8a3a"][k % 3])


func _bunting(a: Vector3, b: Vector3) -> void:
	var span := a.distance_to(b)
	var sag := SAG * pow(span, 0.8)
	var n := maxi(2, roundi(span / FLAG_GAP))
	var at := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var yaw := atan2(flat.x, flat.z)
	for i in n:
		var p0: Vector3 = at.call(float(i) / n)
		var p1: Vector3 = at.call(float(i + 1) / n)
		_ribbon_line(p0, p1, 0.012, CORD)
		var m: Vector3 = at.call((i + 0.5) / n)
		_ob(m + Vector3(0, -0.075, 0), Vector3(0.008, 0.11, 0.11), Vector3(0.785, yaw, 0), RIBBONS[i % RIBBONS.size()])


func _hostel(r: Array) -> Dictionary:
	var gap := MapBuilder.ruin_door(r, "s")
	var lintel_z: float = r[3]
	mb.in_era(Era.PAST | Era.AFTER, _lintel_shells.bind(gap, lintel_z))
	var stand := Vector2(r[0] + 3.0, r[3] - 0.95)
	mb.in_era(Era.PAST | Era.AFTER, _bunks.bind(r))
	mb.in_era(Era.PAST | Era.AFTER, _alms_stand.bind(stand))
	mb.in_era(Era.AFTER, mb._fletcher.bind(g, { "rect": _fletchers_bench(r, gap), "era": Era.AFTER }))
	mb.in_era(Era.PAST, _pilgrims_gear.bind(r, gap))
	mb.in_era(Era.PAST, _straw.bind(Vector2(r[2] + 0.7, r[1] + 0.7), 0.7))
	mb.in_era(Era.PAST, _straw.bind(Vector2(r[2] - 0.75, r[1] + 0.6), 0.3))
	return { "at": Vector3(stand.x, 0.83, stand.y),
		"rect": [stand.x - STAND_REACH_HALF.x, stand.y - STAND_REACH_HALF.y, stand.x + STAND_REACH_HALF.x, stand.y + STAND_REACH_HALF.y] }


func _lintel_shells(gap: Vector2, z: float) -> void:
	for k in 3:
		var x := lerpf(gap.x + 0.45, gap.y - 0.45, k / 2.0)
		var hinge := Vector3(x, MapBuilder.DOOR_H - SHELL_DROP, z + SHELL_PROUD)
		_ob(hinge, Vector3(0.08, 0.035, 0.016), Vector3.ZERO, SHELL_DARK)
		for i in 5:
			var a := (i - 2) * 0.32
			var up := Vector3(0, 0.07, 0).rotated(Vector3.BACK, a)
			_ob(hinge + up, Vector3(0.04, 0.14, 0.012 + 0.003 * (i % 2)), Vector3(0, 0, a), SHELL if i % 2 == 0 else SHELL_DARK)


func _bunks(r: Array) -> void:
	var z := _bunk(r, 0).y
	for k in 4:
		var x := _bunk(r, k).x
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_ob(Vector3(x + sx * (BUNK_L / 2.0 - 0.04), 0.3, z + sz * (BUNK_W / 2.0 - 0.04)), Vector3(0.07, 0.6, 0.07), Vector3.ZERO, WOOD_DARK)
			_ob(Vector3(x + sx * (BUNK_L / 2.0 - 0.04), 0.52, z), Vector3(0.05, 0.08, BUNK_W - 0.1), Vector3.ZERO, WOOD)
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(x, 0.36, z + sz * (BUNK_W / 2.0 - 0.04)), Vector3(BUNK_L - 0.12, 0.07, 0.05), Vector3.ZERO, WOOD)
		_ob(Vector3(x, 0.44, z), Vector3(BUNK_L - 0.16, 0.1, BUNK_W - 0.14), Vector3.ZERO, "#8a7a52")
		_ob(Vector3(x - BUNK_L / 2.0 + 0.3, 0.52, z), Vector3(0.36, 0.06, BUNK_W - 0.2), Vector3.ZERO, "#b8ac88")
		_ob(Vector3(x + BUNK_L / 2.0 - 0.28, 0.52, z), Vector3(0.3, 0.06, BUNK_W - 0.18), Vector3(0, 0.05, 0), ["#4a3a2a", "#5a4a3a", "#3e3a30", "#4e3e2a"][k])
		mb.box([x - BUNK_L / 2.0, z - BUNK_W / 2.0, x + BUNK_L / 2.0, z + BUNK_W / 2.0], 0.6, "prop", { "surface": "wood" })


static func _fletchers_bench(r: Array, gap: Vector2) -> Array:
	var x0 := gap.y + FLETCHER_FROM_THE_DOOR
	var z1: float = r[3] - MapBuilder.RUIN_T - FLETCHER_OFF_THE_WALL
	return [x0, z1 - FLETCHER_BENCH.y, x0 + FLETCHER_BENCH.x, z1]


static func _bunk(r: Array, k: int) -> Vector2:
	return Vector2(r[0] + MapBuilder.RUIN_T + 0.05 + BUNK_L / 2.0 + k * (BUNK_L + BUNK_GAP), r[1] + MapBuilder.RUIN_T + 0.05 + BUNK_W / 2.0)


func _alms_stand(at: Vector2) -> void:
	var top := 0.82
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(at.x + sx * 0.3, (top - 0.08) / 2.0, at.y + sz * 0.18), Vector3(0.1, top - 0.08, 0.1), Vector3.ZERO, OAK)
	_ob(Vector3(at.x, 0.16, at.y), Vector3(0.62, 0.06, 0.4), Vector3.ZERO, OAK)
	_ob(Vector3(at.x, top - 0.04, at.y), Vector3(0.74, 0.08, 0.48), Vector3.ZERO, OAK)
	_ob(Vector3(at.x, top + 0.003, at.y), Vector3(LanternLook.CHEST.x + 0.02, 0.006, LanternLook.CHEST.z + 0.02), Vector3.ZERO, CLEAN_OAK)
	var face := Vector3(at.x + 0.375, top - 0.2, at.y)
	_ob(face + Vector3(0.01, 0.06, 0), Vector3(0.02, 0.05, 0.04), Vector3.ZERO, IRON)
	for i in 8:
		var a := TAU * i / 8.0
		_ob(face + Vector3(0.022, -0.02 + sin(a) * 0.05, cos(a) * 0.05), Vector3(0.016, 0.02, 0.04), Vector3(a, 0, 0), IRON)
	mb.box([at.x - 0.37, at.y - 0.24, at.x + 0.37, at.y + 0.24], top + 0.04, "prop", { "surface": "wood" })


func _pilgrims_gear(r: Array, gap: Vector2) -> void:
	var wall: float = r[0] + MapBuilder.RUIN_T
	for k in 3:
		var z: float = r[3] - MapBuilder.RUIN_T - 1.6 - k * 0.2
		_ob(Vector3(wall + 0.2, 0.86, z), Vector3(0.045, 1.75, 0.045), Vector3(0, 0, 0.2 + 0.04 * (k - 1)), "#4a3a26")
	_ob(Vector3(wall + 0.1, 1.42, r[3] - MapBuilder.RUIN_T - 1.8), Vector3(0.09, 0.13, 0.09), Vector3(0, 0, 0.2), "#a8884a")
	for k in 2:
		var p := Vector3(wall + 0.04, 1.62, r[3] - MapBuilder.RUIN_T - 2.5 - k * 0.55)
		_ob(p, Vector3(0.08, 0.05, 0.05), Vector3.ZERO, WOOD_DARK)
		_ob(p + Vector3(0.07, -0.12, 0), Vector3(0.02, 0.38, 0.38), Vector3(0, 0, -0.12), "#3e3426")
		_ob(p + Vector3(0.1, -0.12, 0), Vector3(0.06, 0.22, 0.22), Vector3(0, 0, -0.12), "#4a3e2c")
		_ob(p + Vector3(0.135, -0.04, 0), Vector3(0.01, 0.05, 0.06), Vector3(0, 0, -0.12), SHELL)
	var empty := _bunk(r, 2)
	_ob(Vector3(empty.x + 0.45, 0.62, empty.y), Vector3(0.4, 0.26, 0.28), Vector3(0, 0.3, 0), "#5a4a32")
	_ob(Vector3(empty.x - 0.2, 0.58, empty.y + 0.05), Vector3(0.36, 0.03, 0.36), Vector3(0, 0.5, 0), "#3e3426")
	_ob(Vector3(empty.x - 0.2, 0.63, empty.y + 0.05), Vector3(0.21, 0.08, 0.21), Vector3(0, 0.5, 0), "#4a3e2c")


func _straw(c: Vector2, rad: float) -> void:
	for k in roundi(rad * 26.0):
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rad * sqrt(rng.randf())
		_ob(Vector3(p.x, 0.02 + rng.randf() * 0.05, p.y), Vector3(0.32, 0.025, 0.05), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0),
			CHAR if rng.randf() < 0.25 else STRAW[k % STRAW.size()])


func _table(c: Vector2, size: Vector2) -> void:
	_ob(Vector3(c.x, TABLE_TOP - 0.03, c.y), Vector3(size.x, 0.06, size.y), Vector3.ZERO, TRESTLE_TOP)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(c.x + sx * (size.x / 2.0 - 0.08), (TABLE_TOP - 0.06) / 2.0, c.y + sz * (size.y / 2.0 - 0.08)),
				Vector3(0.08, TABLE_TOP - 0.06, 0.08), Vector3.ZERO, TRESTLE)
	mb.box([c.x - size.x / 2.0, c.y - size.y / 2.0, c.x + size.x / 2.0, c.y + size.y / 2.0], TABLE_TOP, "prop", { "surface": "wood" })


func _pallet(c: Vector2, blanket: String) -> void:
	_ob(Vector3(c.x, 0.16, c.y), Vector3(BUNK_L, 0.28, BUNK_W), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(c.x, 0.34, c.y), Vector3(BUNK_L - 0.1, 0.1, BUNK_W - 0.1), Vector3.ZERO, "#b8ac88")
	_ob(Vector3(c.x + 0.25, 0.41, c.y), Vector3(1.2, 0.05, BUNK_W - 0.06), Vector3.ZERO, blanket)
	mb.box([c.x - BUNK_L / 2.0, c.y - BUNK_W / 2.0, c.x + BUNK_L / 2.0, c.y + BUNK_W / 2.0], 0.5, "prop", { "surface": "wood" })


func _guardroom(r: Array) -> void:
	var t := MapBuilder.RUIN_T
	for k in 2:
		_pallet(Vector2(r[0] + t + 1.05 + k * 2.6, r[1] + t + 0.5), ["#5a2424", "#3a4a5a"][k])
	_table(Vector2(r[2] - t - 0.7, r[1] + 3.2), Vector2(0.9, 1.5))
	_ob(Vector3(r[2] - t - 0.7, TABLE_TOP + 0.06, r[1] + 2.9), Vector3(0.09, 0.12, 0.09), Vector3.ZERO, PEWTER)
	_ob(Vector3(r[2] - t - 0.7, TABLE_TOP + 0.05, r[1] + 3.5), Vector3(0.28, 0.1, 0.18), Vector3(0, 0.4, 0), BREAD)
	for k in 4:
		var z: float = r[1] + 2.2 + k * 0.28
		_ob(Vector3(r[0] + t + 0.14, 1.05, z), Vector3(0.045, 2.1, 0.045), Vector3(0, 0, 0.07), WOOD)
		_ob(Vector3(r[0] + t + 0.07, 2.18, z), Vector3(0.03, 0.22, 0.08), Vector3(0, 0, 0.07), PEWTER)


func _weaving_room(r: Array) -> void:
	var t := MapBuilder.RUIN_T
	_pallet(Vector2(r[0] + t + 1.05, r[1] + t + 0.5), "#6a4a6a")
	var loom := Vector3(r[0] + t + 1.2, 0, r[3] - t - 0.9)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(loom + Vector3(sx * 0.8, 0.85, sz * 0.5), Vector3(0.09, 1.7, 0.09), Vector3.ZERO, WOOD_DARK)
		_ob(loom + Vector3(sx * 0.8, 1.66, 0), Vector3(0.09, 0.09, 1.1), Vector3.ZERO, WOOD_DARK)
	for sz: float in [-1.0, 1.0]:
		_ob(loom + Vector3(0, 0.8, sz * 0.5), Vector3(1.6, 0.1, 0.1), Vector3.ZERO, WOOD)
	_ob(loom + Vector3(0, 0.86, -0.12), Vector3(1.3, 0.015, 0.7), Vector3.ZERO, "#8a3a3a")
	_ob(loom + Vector3(0, 0.865, 0.36), Vector3(1.3, 0.012, 0.22), Vector3.ZERO, SHELL)
	mb.box([loom.x - 0.85, loom.z - 0.55, loom.x + 0.85, loom.z + 0.55], 1.7, "prop", { "surface": "wood" })
	for k in 4:
		_ob(Vector3(r[2] - t - 0.5 - (k % 2) * 0.35, 0.14 + int(k / 2) * 0.2, r[1] + t + 0.5), Vector3(0.3, 0.2, 0.6), Vector3(0, 0.08 * k, 0),
			["#8a3a3a", "#c8b890", "#4a5a7a", "#6a7a3a"][k])


func _reeves_house(r: Array) -> Dictionary:
	var inside := [r[0] + MapBuilder.RUIN_T, r[1] + MapBuilder.RUIN_T, r[2] - MapBuilder.RUIN_T, r[3] - MapBuilder.RUIN_T]
	mb.in_era(Era.PAST, _reeves_rooms.bind(inside))
	var peg := Vector3(float(inside[0]), 1.72, float(inside[1]) + 1.15)
	mb.in_era(Era.PAST, _chain_of_office.bind(peg))
	return { "cue": "lantern_chain", "at": Vector3(peg.x, 0, peg.z), "reach": SIGHT_REACH + 0.5, "place": "above", "rect": inside }


func _reeves_rooms(r: Array) -> void:
	var t := Vector2(r[0] + 1.8, r[3] - 0.9)
	_ob(Vector3(t.x, 0.74, t.y), Vector3(1.2, 0.06, 0.8), Vector3.ZERO, "#6a4a2e")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(t.x + sx * 0.5, 0.355, t.y + sz * 0.3), Vector3(0.07, 0.71, 0.07), Vector3.ZERO, "#4a3420")
	_ob(Vector3(t.x + 0.3, 0.783, t.y - 0.1), Vector3(0.3, 0.012, 0.3), Vector3.ZERO, PEWTER)
	_ob(Vector3(t.x + 0.3, 0.81, t.y - 0.1), Vector3(0.14, 0.04, 0.1), Vector3(0, 0.3, 0), "#8a4a28")
	_ob(Vector3(t.x + 0.3, 0.795, t.y + 0.1), Vector3(0.2, 0.01, 0.025), Vector3(0, 0.2, 0), "#a8a8a0")
	_ob(Vector3(t.x + 0.05, 0.83, t.y - 0.25), Vector3(0.08, 0.12, 0.08), Vector3.ZERO, "#a89a6a")
	_ob(Vector3(t.x - 0.35, 0.87, t.y + 0.2), Vector3(0.07, 0.2, 0.07), Vector3.ZERO, "#c8a040")
	_ob(Vector3(t.x - 0.35, 1.0, t.y + 0.2), Vector3(0.04, 0.07, 0.04), Vector3.ZERO, "#e8e0cc")
	_ob(Vector3(t.x - 0.1, 0.81, t.y + 0.15), Vector3(0.2, 0.08, 0.12), Vector3(0, 0.4, 0), BREAD)
	var sack := Vector3(t.x - 0.32, 0.77, t.y - 0.12)
	_ob(sack + Vector3(0, 0.08, 0), Vector3(0.24, 0.16, 0.2), Vector3(0, 0.25, 0), "#8a7a5a")
	_ob(sack + Vector3(0.01, 0.2, 0), Vector3(0.1, 0.08, 0.08), Vector3(0, 0.25, 0.1), "#7a6a4a")
	_ob(sack + Vector3(0.01, 0.25, 0), Vector3(0.12, 0.02, 0.1), Vector3(0, 0.25, 0), "#4a3a26")
	_ob(sack + Vector3(0.04, 0.09, 0.105), Vector3(0.09, 0.08, 0.01), Vector3(0, 0.25, 0), SHELL)
	for k in 4:
		_ob(sack + Vector3(0.18 + k * 0.05, 0.005, 0.06 - k * 0.04), Vector3(0.03, 0.006, 0.03), Vector3(0, k, 0), "#d8b040")
	mb.box([t.x - 0.62, t.y - 0.42, t.x + 0.62, t.y + 0.42], 0.78, "prop", { "surface": "wood" })
	var ch := Vector2(t.x + 0.95, t.y)
	_ob(Vector3(ch.x, 0.46, ch.y), Vector3(0.48, 0.06, 0.48), Vector3.ZERO, "#6a4a2e")
	_ob(Vector3(ch.x, 0.5, ch.y), Vector3(0.4, 0.04, 0.4), Vector3.ZERO, "#7a2a24")
	for sz: float in [-1.0, 1.0]:
		_ob(Vector3(ch.x - 0.2, 0.22, ch.y + sz * 0.2), Vector3(0.05, 0.44, 0.05), Vector3.ZERO, "#4a3420")
		_ob(Vector3(ch.x + 0.21, 0.78, ch.y + sz * 0.2), Vector3(0.06, 1.56, 0.06), Vector3.ZERO, "#4a3420")
	_ob(Vector3(ch.x + 0.21, 1.05, ch.y), Vector3(0.04, 0.7, 0.34), Vector3.ZERO, "#5a3c24")
	_ob(Vector3(ch.x + 0.21, 1.5, ch.y), Vector3(0.07, 0.1, 0.5), Vector3.ZERO, "#4a3420")
	var press := Vector3(r[0] + 3.9, 0, r[1] + 0.3)
	_ob(press + Vector3(0, 0.98, 0), Vector3(1.4, 1.8, 0.5), Vector3.ZERO, "#5a3c24")
	_ob(press + Vector3(0, 1.93, 0.02), Vector3(1.5, 0.1, 0.56), Vector3.ZERO, "#4a3020")
	_ob(press + Vector3(0, 0.04, 0.02), Vector3(1.46, 0.08, 0.54), Vector3.ZERO, "#4a3020")
	for sx: float in [-1.0, 1.0]:
		_ob(press + Vector3(sx * 0.34, 1.08, 0.255), Vector3(0.58, 1.4, 0.02), Vector3.ZERO, "#6a4a2e")
		_ob(press + Vector3(sx * 0.08, 1.08, 0.275), Vector3(0.03, 0.08, 0.02), Vector3.ZERO, IRON)
	_ob(press + Vector3(0.4, 2.08, 0), Vector3(0.07, 0.2, 0.07), Vector3.ZERO, "#c8a040")
	mb.box([press.x - 0.75, press.z - 0.28, press.x + 0.75, press.z + 0.3], 2.0, "prop", { "surface": "wood" })
	var bed := Vector2(r[2] - 0.95, r[1] + 0.55)
	_ob(Vector3(bed.x, 0.3, bed.y), Vector3(1.85, 0.16, 1.0), Vector3.ZERO, "#4a3420")
	_ob(Vector3(bed.x, 0.45, bed.y), Vector3(1.75, 0.14, 0.92), Vector3.ZERO, "#d8d0b8")
	_ob(Vector3(bed.x - 0.18, 0.54, bed.y), Vector3(1.38, 0.06, 0.96), Vector3.ZERO, "#7a2a24")
	_ob(Vector3(bed.x + 0.68, 0.58, bed.y), Vector3(0.3, 0.1, 0.8), Vector3.ZERO, "#e8e0cc")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(bed.x + sx * 0.9, 0.5 if sx < 0.0 else 0.75, bed.y + sz * 0.47), Vector3(0.08, 1.0 if sx < 0.0 else 1.5, 0.08), Vector3.ZERO, "#3e2a1c")
	_ob(Vector3(bed.x + 0.9, 0.95, bed.y), Vector3(0.05, 0.6, 0.86), Vector3.ZERO, "#5a3c24")
	mb.box([bed.x - 0.95, bed.y - 0.52, bed.x + 0.95, bed.y + 0.52], 0.7, "prop", { "surface": "wood" })
	var rug := Vector2(r[0] + 3.1, (r[1] + r[3]) / 2.0 + 0.35)
	_ob(Vector3(rug.x, 0.03, rug.y), Vector3(1.6, 0.012, 1.5), Vector3.ZERO, "#6a2a2a")
	_ob(Vector3(rug.x, 0.038, rug.y), Vector3(1.3, 0.006, 1.2), Vector3.ZERO, "#8a5a2a")
	_ob(Vector3(rug.x + 0.5, 0.05, rug.y), Vector3(0.6, 0.014, 1.5), Vector3.ZERO, "#5a2424")
	_ob(Vector3(rug.x + 0.82, 0.07, rug.y), Vector3(0.1, 0.08, 1.5), Vector3.ZERO, "#6a2a2a")
	_ob(Vector3(r[0] + 2.6, 1.55, r[1] + 0.02), Vector3(1.4, 1.0, 0.02), Vector3.ZERO, "#5a2a3a")
	_ob(Vector3(r[0] + 2.6, 1.55, r[1] + 0.033), Vector3(1.0, 0.7, 0.006), Vector3.ZERO, "#8a6a3a")


func _chain_of_office(peg: Vector3) -> void:
	_ob(peg + Vector3(0.07, 0, 0), Vector3(0.14, 0.04, 0.04), Vector3(0, 0, -0.2), WOOD_DARK)
	var hang := peg + Vector3(0.1, -0.02, 0)
	var badge := peg + Vector3(0.06, -0.58, 0)
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var t := (i + 0.5) / 9.0
			var p := hang.lerp(badge + Vector3(0, 0.08, side * 0.09), t) + Vector3(-0.03 * t, 0, side * 0.06 * sin(t * PI))
			var flat := i % 2 == 0
			_ob(p, Vector3(0.012 if flat else 0.03, 0.055, 0.03 if flat else 0.012), Vector3(0, 0, 0), GILT[i % 2])
	_ob(badge, Vector3(0.016, 0.13, 0.13), Vector3.ZERO, GILT[0])
	_ob(badge, Vector3(0.016, 0.13, 0.13), Vector3(PI / 4.0, 0, 0), GILT[0])
	_ob(badge + Vector3(0.012, 0, 0), Vector3(0.012, 0.07, 0.07), Vector3(PI / 4.0, 0, 0), GILT[1])
