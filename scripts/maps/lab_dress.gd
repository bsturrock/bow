class_name LabDress
extends ChapelDress

const FONT := Vector2(14.0, 14.5)
const FONT_R := 2.25
const PYLONS := [Vector2(7.5, 11.5), Vector2(20.5, 11.5), Vector2(14.0, 21.5)]
const PYLON_R := 0.6
const CAP_Y := 2.75
const CAGE := Vector2(14.0, 3.8)
const CAGE_HALF := Vector2(3.6, 1.9)
const TANKS := [Vector2(1.0, 8.5), Vector2(1.0, 12.0), Vector2(1.0, 15.5), Vector2(1.0, 19.0)]
const PIERS := [Vector2(6.0, 6.0), Vector2(22.0, 6.0), Vector2(6.0, 22.0), Vector2(22.0, 22.0)]
const DESK := Vector2(24.6, 1.0)
const BOARD := Vector2(27.6, 17.0)
const BREAKERS := [15.95, 16.65, 17.35, 18.05]
const HUB := Vector2(25.0, 10.6)
const TABLE := Vector2(23.4, 17.6)
const DOOR_Z := 13.0
const METAL := "#22242a"
const METAL_LIGHT := "#34373e"
const COPPER := "#7a4a2e"
const PORCELAIN := "#d8d4c8"
const PIER := "#4a4743"
const PAINT := "#5a1a16"
const ROBE := "#1c1a1e"


static func dress(mb_: MapBuilder, key: String, o_: Vector2) -> void:
	var d := LabDress.new()
	d.mb = mb_
	d.g = key
	d.o = o_
	d.rng.seed = 121
	d._font()
	d._pylons()
	d._channels()
	d._cage()
	d._tanks()
	d._piers()
	d._desk()
	d._table()
	d._anselm()
	d._scripture()
	d._visitors()
	d._stores()
	d._lamps()
	d._cables()
	d._odds()
	d._fills()
	d._board()
	FloorWear.rooms(d, mb_.layout.buildings[key], {}, 0.35, [Rect2(FONT - Vector2.ONE * (FONT_R + 0.4), Vector2.ONE * (FONT_R + 0.4) * 2.0)])
	var w := func(p: Vector2) -> Vector3: return Vector3(o_.x + p.x, 0, o_.y + p.y)
	mb_.quest.lab = {
		"room": key, "rect": [o_.x, o_.y, o_.x + 28.0, o_.y + 26.0],
		"door": MapBuilder.LAB_DOOR, "cage_gate": MapBuilder.LAB_CAGE,
		"door_at": Vector3(o_.x + 28.0, 0, o_.y + DOOR_Z),
		"font": w.call(FONT), "font_r": FONT_R,
		"pylons": PYLONS.map(func(p: Vector2) -> Vector3: return w.call(p)), "cap_y": CAP_Y,
		"cage": w.call(CAGE), "cage_half": CAGE_HALF,
		"tanks": TANKS.map(func(p: Vector2) -> Vector3: return w.call(p)),
		"piers": PIERS.map(func(p: Vector2) -> Vector3: return w.call(p)),
		"channels": d._channel_lines().map(func(s: Array) -> Array: return [o_ + s[0], o_ + s[1]]),
		"desk": w.call(DESK),
		"board": w.call(BOARD),
		"breakers": BREAKERS.map(func(z: float) -> Vector3: return w.call(Vector2(BOARD.x, z))),
		"loads": {
			"cage": [w.call(Vector2(17.2, 1.2)), 3.7], "tanks": [w.call(Vector2(1.2, 8.0)), 3.0],
			"font": [w.call(FONT), 3.4], "hub": [w.call(HUB), 4.95] },
	}


func _font() -> void:
	mb.model(g, "lab_font", W(FONT.x, 0, FONT.y))
	mb.circle(o.x + FONT.x, o.y + FONT.y, FONT_R, 1.0, "stone")
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var c := FONT + Vector2(cos(a), sin(a)) * 3.5
		_ob(Vector3(c.x, 0.032, c.y), Vector3(1.1, 0.02, 1.25), Vector3(0, -a, 0), METAL if k % 2 == 0 else "#26282e")
		for s: float in [-0.4, 0.4]:
			var b := c + Vector2(cos(a), sin(a)) * s
			_ob(Vector3(b.x, 0.05, b.y), Vector3(0.06, 0.02, 0.06), Vector3.ZERO, METAL_LIGHT)


func _pylons() -> void:
	var hub := HUB
	for i in PYLONS.size():
		var p: Vector2 = PYLONS[i]
		mb.model(g, "lab_pylon", W(p.x, 0, p.y), Vector3(0, 0.3 * i, 0))
		mb.circle(o.x + p.x, o.y + p.y, PYLON_R, 3.2, "stone")
		_ob(Vector3(p.x, 4.15, p.y), Vector3(0.07, 1.7, 0.07), Vector3.ZERO, COPPER)
		_run(Vector3(p.x, 4.95, p.y), Vector3(hub.x, 4.95, hub.y))
	_round(hub.x, hub.y, 0.2, 0.3, "#26282e", 4.8)
	var n: Vector2 = PYLONS[0]
	_ob(Vector3(n.x, 1.55, n.y + 0.29), Vector3(0.06, 0.55, 0.03), Vector3(0.12, 0, 0), "#6a5236")
	_ob(Vector3(n.x, 1.68, n.y + 0.3), Vector3(0.3, 0.06, 0.03), Vector3(0.12, 0, 0), "#6a5236")


func _run(a: Vector3, b: Vector3) -> void:
	var d := b - a
	_ob((a + b) / 2.0, Vector3(d.length() + 0.07, 0.07, 0.07), Vector3(0, -atan2(d.z, d.x), 0), COPPER)


func _channel_lines() -> Array:
	var out: Array = []
	for t: Vector2 in PYLONS + [CAGE]:
		var dir := (t - FONT).normalized()
		var far := (PYLON_R + 0.25) if t != CAGE else 2.1
		out.append([FONT + dir * (FONT_R + 0.15), t - dir * far])
	return out


func _channels() -> void:
	for s: Array in _channel_lines():
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var d := b - a
		var m := (a + b) / 2.0
		_ob(Vector3(m.x, 0.029, m.y), Vector3(d.length(), 0.012, 0.34), Vector3(0, -atan2(d.y, d.x), 0), "#141518")
		for side: float in [-1.0, 1.0]:
			var n := Vector2(-d.y, d.x).normalized() * side * 0.23
			_ob(Vector3(m.x + n.x, 0.036, m.y + n.y), Vector3(d.length(), 0.026, 0.1), Vector3(0, -atan2(d.y, d.x), 0), METAL_LIGHT)


func _cage() -> void:
	var c := CAGE
	var hx := CAGE_HALF.x
	var hz := CAGE_HALF.y
	_box(c.x - hx - 0.6, c.y - hz - 0.3, c.x + hx + 0.6, c.y + hz + 0.5, 0.18, METAL)
	_box(c.x - hx - 0.15, c.y - hz - 0.15, c.x + hx + 0.15, c.y + hz + 0.15, 0.18, "#2a2c32", 0.18)
	_box(c.x - hx + 0.2, c.y - hz + 0.2, c.x + hx - 0.2, c.y + hz - 0.2, 0.04, "#1a1b1f", 0.36)
	var bx := c.x - hx - 0.45
	while bx <= c.x + hx + 0.45:
		_ob(Vector3(bx, 0.19, c.y + hz + 0.35), Vector3(0.07, 0.03, 0.07), Vector3.ZERO, METAL_LIGHT)
		bx += 0.8
	for j in 7:
		_ob(Vector3(c.x - hx + 0.7 + rng.randf_range(-0.3, 0.5), 0.42, c.y - hz + 0.6 + rng.randf_range(0.0, 0.8)), Vector3(0.6, 0.04, 0.05), Vector3(0, rng.randf() * TAU, 0), "#8a7a4a")
	_round(c.x + hx - 0.6, c.y - hz + 0.55, 0.2, 0.32, "#4a3a2a", 0.38)
	for j in 11:
		_candle(c.x - hx + 0.2 + j * (2.0 * hx - 0.4) / 10.0, c.y + hz + 0.75 + rng.randf_range(-0.05, 0.1), 0.0, 0.045, rng.randf_range(0.1, 0.26), true)
	_light(c.x, 0.7, c.y + hz + 1.0, "ffb46a", 1.6, 6.5)
	var mx := CAGE.x
	_box(mx - 3.6, 0.15, mx + 3.6, 0.75, 3.4, "#1e2026", 0.0, "furn")
	for k in 7:
		var x := mx - 3.3 + k * 1.1
		_box(x - 0.09, 0.72, x + 0.09, 0.86, 3.3, METAL_LIGHT, 0.05)
	for k in 6:
		var x := mx - 2.75 + k * 1.1
		_box(x - 0.3, 0.76, x + 0.3, 0.8, 0.14, ["#5ff2e0", "#9a7dff", "#6fe8a0"][k % 3], 2.2 + 0.3 * (k % 2), "glow")
	for s: float in [-1.0, 1.0]:
		for k in 5:
			_round(mx + s * 3.0, 1.05, 0.38, 0.1, COPPER, 0.5 + k * 0.45, "furn")
		_round(mx + s * 3.0, 1.05, 0.22, 2.7, "#1a1b1f", 0.3, "furn")
	_box(mx - 3.8, 0.1, mx + 3.8, 0.9, 0.3, METAL, 3.4)
	_collide(mx - 3.8, 0.1, mx + 3.8, 1.5, 3.7)
	for s: float in [-0.7, 0.0, 0.7]:
		_ob(Vector3(mx + s, 3.35, 1.6), Vector3(0.09, 0.09, 1.9), Vector3(0.6, 0, 0), COPPER)
	_light(mx, 2.6, 1.6, "9a7dff", 2.0, 6.0)
	var r := R(CAGE.x - CAGE_HALF.x - 0.1, CAGE.y - CAGE_HALF.y - 0.1, CAGE.x + CAGE_HALF.x + 0.1, CAGE.y + CAGE_HALF.y + 0.1)
	mb._late_gates.append({ "id": MapBuilder.LAB_CAGE, "between": [g, g], "name": "The cage", "style": "cage", "cost": 0, "lock": "cage",
		"at": Vector2(o.x + CAGE.x, o.y + CAGE.y), "axis": "x", "width": CAGE_HALF.x * 2.0, "building": "", "rect": r,
		"collider": { "type": "box", "min": [r[0], r[1]], "max": [r[2], r[3]], "h": 3.0, "kind": "prop", "surface": "metal" } })


func _tanks() -> void:
	for t: Vector2 in TANKS:
		_round(t.x, t.y, 0.62, 0.32, METAL, 0.0, "furn")
		_round(t.x, t.y, 0.62, 0.18, METAL, 2.28, "furn")
		for k in 3:
			var ang := TAU * k / 3.0 + 0.5
			_ob(Vector3(t.x + cos(ang) * 0.58, 1.3, t.y + sin(ang) * 0.58), Vector3(0.06, 1.96, 0.06), Vector3.ZERO, METAL_LIGHT)
		_ob(Vector3(t.x, 2.72, t.y), Vector3(0.07, 0.56, 0.07), Vector3.ZERO, COPPER)
		_ob(Vector3((t.x + 0.2) / 2.0, 3.0, t.y), Vector3(t.x - 0.2 + 0.07, 0.07, 0.07), Vector3.ZERO, COPPER)
		mb.circle(o.x + t.x, o.y + t.y, 0.65, 2.5, "prop", { "surface": "metal" })
	_run(Vector3(0.22, 3.0, TANKS[0].y - 0.5), Vector3(0.22, 3.0, TANKS[-1].y + 0.5))


func _piers() -> void:
	for p: Vector2 in PIERS:
		_box(p.x - 0.55, p.y - 0.55, p.x + 0.55, p.y + 0.55, 5.0, PIER, 0.0, "wall")
		_box(p.x - 0.68, p.y - 0.68, p.x + 0.68, p.y + 0.68, 0.3, "#3a3834", 0.0, "plinth")
		_collide(p.x - 0.68, p.y - 0.68, p.x + 0.68, p.y + 0.68, 5.0, "stone")


func _desk() -> void:
	var c := DESK
	_box(c.x - 1.2, c.y - 0.42, c.x + 1.2, c.y + 0.42, 0.06, "#3e2c1e", 0.74)
	for sx: float in [-1.1, 1.1]:
		for sz: float in [-0.34, 0.34]:
			_box(c.x + sx - 0.04, c.y + sz - 0.04, c.x + sx + 0.04, c.y + sz + 0.04, 0.74, "#2e2016")
	_collide(c.x - 1.2, c.y - 0.42, c.x + 1.2, c.y + 0.42, 0.85)
	_ob(Vector3(c.x - 0.2, 0.815, c.y + 0.05), Vector3(0.5, 0.03, 0.34), Vector3(0, 0.1, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(c.x - 0.2 + s * 0.11, 0.835, c.y + 0.05), Vector3(0.21, 0.012, 0.3), Vector3(0, 0.1, -s * 0.05), "#ded4ba")
	for k in 5:
		_ob(Vector3(c.x + 0.5 + rng.randf_range(-0.2, 0.4), 0.802 + 0.002 * k, c.y + rng.randf_range(-0.25, 0.2)), Vector3(0.21, 0.003, 0.29),
			Vector3(0, rng.randf_range(-0.6, 0.6), 0), "#d8ccae")
	_candle(c.x - 0.95, c.y - 0.15, 0.8, 0.045, 0.12, true)
	_light(c.x - 0.9, 1.3, c.y + 0.4, "ffb46a", 1.2, 4.5)
	for k in 3:
		_round(c.x + 0.8 + k * 0.14, c.y - 0.25, 0.05, 0.16, ["#3f6a64", "#5a7a4a", "#3a5a6a"][k], 0.8)
	mb._journal("notes_anselm", Vector2(o.x + c.x - 0.2, o.y + c.y + 0.05), R(c.x - 0.5, c.y - 0.3, c.x + 0.1, c.y + 0.4), "READ HIS NOTES")
	var s0 := 19.0
	var s1 := 22.6
	for x: float in [s0 + 0.04, (s0 + s1) / 2.0, s1 - 0.04]:
		_box(x - 0.03, 0.2, x + 0.03, 0.62, 2.1, "#2e2016")
	for y: float in [0.5, 1.15, 1.8]:
		_box(s0, 0.18, s1, 0.64, 0.04, "#3e2c1e", y)
		var x := s0 + 0.2
		while x < s1 - 0.2:
			if rng.randf() < 0.75:
				var h := rng.randf_range(0.14, 0.32)
				_round(x, 0.42, rng.randf_range(0.06, 0.1), h, ["#3f6a64", "#4a6a5a", "#5a6a3a", "#3a4a5a", "#6a7a6a"][rng.randi() % 5], y + 0.04)
			x += rng.randf_range(0.22, 0.34)
	_collide(s0, 0.15, s1, 0.68, 2.2)


func _table() -> void:
	var c := TABLE
	_box(c.x - 1.15, c.y - 0.45, c.x + 1.15, c.y + 0.45, 0.14, "#5a5650", 0.78)
	for sx: float in [-0.7, 0.7]:
		_box(c.x + sx - 0.2, c.y - 0.25, c.x + sx + 0.2, c.y + 0.25, 0.78, "#4a4743")
	for sx: float in [-0.75, -0.1, 0.55]:
		_ob(Vector3(c.x + sx, 0.93, c.y), Vector3(0.08, 0.02, 0.96), Vector3.ZERO, "#2a1a10")
		_ob(Vector3(c.x + sx, 0.94, c.y + 0.3), Vector3(0.1, 0.03, 0.06), Vector3.ZERO, "#8a7444")
	_collide(c.x - 1.15, c.y - 0.45, c.x + 1.15, c.y + 0.45, 0.92)
	_box(c.x - 1.7, c.y + 0.7, c.x - 1.0, c.y + 1.1, 0.04, "#2e2f33", 0.85)
	_box(c.x - 1.38, c.y + 0.86, c.x - 1.32, c.y + 0.94, 0.85, "#2e2f33")
	for k in 5:
		_ob(Vector3(c.x - 1.6 + k * 0.12, 0.9, c.y + 0.9), Vector3(0.015, 0.01, 0.22), Vector3(0, 0.1 * (k - 2), 0), "#a8a8a0")
	for k in 6:
		_ob(Vector3(c.x + rng.randf_range(-1.4, 1.4), 0.0, c.y + rng.randf_range(-1.0, 1.0)), Vector3(rng.randf_range(0.3, 0.8), 0.006, rng.randf_range(0.2, 0.6)),
			Vector3(0, rng.randf() * TAU, 0), "#2a1210")


func _anselm() -> void:
	var p := Vector2(27.35, 10.3)
	_ob(Vector3(p.x, 0.32, p.y), Vector3(0.42, 0.62, 0.58), Vector3(0, 0, 0.28), ROBE)
	_ob(Vector3(p.x - 0.55, 0.12, p.y + 0.05), Vector3(0.75, 0.22, 0.5), Vector3.ZERO, ROBE)
	_ob(Vector3(p.x + 0.05, 0.72, p.y - 0.02), Vector3(0.2, 0.22, 0.2), Vector3(0.3, 0, 0.4), "#e8e0cc")
	_ob(Vector3(p.x - 0.1, 0.66, p.y), Vector3(0.36, 0.2, 0.36), Vector3(0, 0, 0.35), "#141216")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(p.x - 0.3, 0.14, p.y + s * 0.32), Vector3(0.16, 0.05, 0.08), Vector3(0, 0.3 * s, 0), "#e0d8c4")
	_ob(Vector3(p.x - 0.95, 0.06, p.y + 0.15), Vector3(0.18, 0.12, 0.3), Vector3(0, 0.4, 0), "#1a1410")
	_collide(p.x - 0.4, p.y - 0.35, p.x + 0.4, p.y + 0.35, 0.6)
	_ob(Vector3(26.9, 0.08, DOOR_Z - 1.15), Vector3(0.16, 0.16, 1.6), Vector3(0, 0.25, 0.1), "#2e2f33")
	_ob(Vector3(26.7, 0.08, DOOR_Z + 1.25), Vector3(0.16, 0.16, 1.4), Vector3(0, -0.35, -0.1), "#2e2f33")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(27.75, 1.4, DOOR_Z + s * 1.85), Vector3(0.18, 0.3, 0.2), Vector3.ZERO, "#2e2f33", _east_wall())


func _scripture() -> void:
	for wall: Array in [[0.17, 0.0, {}], [25.83, 1.0, _south_wall()]]:
		var z: float = wall[0]
		for row in 3:
			var x: float = wall[1] + rng.randf_range(0.0, 0.6)
			var y := 2.6 + row * 0.24
			while x < 27.0:
				var w := rng.randf_range(0.08, 0.32)
				if rng.randf() < 0.85:
					_ob(Vector3(x + w / 2.0, y + rng.randf_range(-0.02, 0.02), z), Vector3(w, 0.05, 0.01), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), PAINT,
						wall[2])
				x += w + rng.randf_range(0.06, 0.14)
	for row in 3:
		var zz := 1.0 + rng.randf_range(0.0, 0.6)
		var y := 2.75 + row * 0.24
		while zz < 25.0:
			var w := rng.randf_range(0.08, 0.32)
			if rng.randf() < 0.85:
				_ob(Vector3(0.17, y, zz + w / 2.0), Vector3(0.01, 0.05, w), Vector3.ZERO, PAINT)
			zz += w + rng.randf_range(0.06, 0.14)
	for k in 24:
		var a := TAU * k / 24.0
		_ob(Vector3(0.17, 3.9 + sin(a) * 0.7, FONT.y + cos(a) * 0.7), Vector3(0.01, 0.2, 0.06), Vector3(a, 0, 0), PAINT)
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2.0
		_ob(Vector3(0.17, 3.9 + sin(a) * 1.0, FONT.y + cos(a) * 1.0), Vector3(0.01, 0.06, 0.6), Vector3(a, 0, 0), PAINT)


func _odds() -> void:
	_box(16.0, 24.6, 19.0, 25.1, 0.08, "#3e2c1e", 0.45)
	for sx: float in [16.3, 18.7]:
		_box(sx - 0.05, 24.65, sx + 0.05, 25.05, 0.45, "#2e2016")
	_collide(16.0, 24.6, 19.0, 25.1, 0.55)
	for k in 12:
		var p := Vector3(rng.randf_range(2.0, 26.0), 0.0, rng.randf_range(2.0, 24.0))
		if p.distance_to(Vector3(FONT.x, 0, FONT.y)) < 4.8 or p.distance_to(Vector3(CAGE.x, 0, CAGE.y)) < 3.0:
			continue
		var sz := rng.randf_range(0.12, 0.3)
		_ob(p + Vector3(0, sz * 0.35, 0), Vector3(sz, sz * 0.7, sz * 0.9), Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), [PIER, "#3a3834", METAL][k % 3])


func _visitors() -> void:
	_box(1.2, 0.35, 8.6, 1.25, 0.06, "#2a2c32", 0.82)
	for x: float in [1.4, 4.9, 8.4]:
		_box(x - 0.06, 0.5, x + 0.06, 1.1, 0.82, METAL)
	_collide(1.2, 0.35, 8.6, 1.25, 0.95)
	var cols := ["#5ff2e0", "#c86aff", "#6fe8a0", "#ff6ad0", "#8fb0ff"]
	for k in 9:
		var x := 1.7 + k * 0.78
		var h := rng.randf_range(0.12, 0.42)
		_ob(Vector3(x, 0.88 + h / 2.0, 0.8 + rng.randf_range(-0.15, 0.15)), Vector3(rng.randf_range(0.08, 0.18), h, rng.randf_range(0.08, 0.16)),
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), cols[k % cols.size()])
	for k in 3:
		_round(2.2 + k * 2.4, 0.6, 0.22, 0.02, "#8a8c96", 0.88, "furn")
	_ob(Vector3(6.2, 0.895, 0.95), Vector3(0.44, 0.03, 0.32), Vector3(0, 0.1, 0), "#3a2418")
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(6.2 + s * 0.1, 0.915, 0.95), Vector3(0.19, 0.012, 0.28), Vector3(0, 0.1, -s * 0.05), "#e8dfc6")
	mb._journal("notes_anselm_works", Vector2(o.x + 6.2, o.y + 0.95), R(5.8, 0.35, 6.6, 1.35), "READ HIS LEDGER")
	_light(4.8, 1.6, 1.8, "c86aff", 2.2, 6.0)
	var c := Vector2(3.4, 4.2)
	var yaw := 0.6
	_ob(Vector3(c.x, 0.35, c.y), Vector3(2.4, 0.5, 0.9), Vector3(0, yaw, 0), "#3a3e48")
	_ob(Vector3(c.x, 0.62, c.y), Vector3(2.0, 0.06, 0.6), Vector3(0, yaw, 0), "#5ff2e0")
	_ob(Vector3(c.x + 0.6, 0.3, c.y + 0.9), Vector3(2.3, 0.12, 0.85), Vector3(0.3, yaw, 0.15), "#4a4e58")
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(cos(yaw), -sin(yaw)) * s * 1.2
		_round(e.x, e.y, 0.45, 0.6, "#3a3e48", 0.05, "furn")
	_collide_along(c, yaw, 3.2, 1.0, 0.7)
	_light(c.x, 1.0, c.y, "5ff2e0", 1.4, 4.0)


func _stores() -> void:
	for p: Array in [[2.2, 23.6, 0.8, 0.2], [3.2, 24.5, 0.7, -0.3], [2.4, 24.6, 0.6, 0.6], [4.4, 23.8, 0.75, 0.1]]:
		mb._crate(g, W(float(p[0]), 0, float(p[1])), float(p[2]), float(p[3]))
	_collide(1.6, 23.0, 5.0, 25.2, 0.9)
	for p: Vector2 in [Vector2(1.2, 21.4), Vector2(2.1, 21.6)]:
		_round(p.x, p.y, 0.36, 0.9, "#4e3a28", 0.0, "barrel")
	_collide(0.8, 21.0, 2.6, 22.0, 0.95)
	for k in 3:
		_ob(Vector3(5.4 + k * 0.4, 0.2, 24.9), Vector3(0.5, 0.4, 0.4), Vector3(0, 0.3 * k, 0), "#9a8a62")
	_box(8.4, 24.4, 10.6, 25.4, 0.32, "#3e2c1e")
	_box(8.5, 24.5, 10.5, 25.3, 0.1, "#9a8a62", 0.32)
	_ob(Vector3(9.8, 0.45, 24.9), Vector3(1.0, 0.05, 0.85), Vector3(0, 0.1, 0.05), "#5a5c5e")
	_collide(8.4, 24.4, 10.6, 25.4, 0.45)
	_box(11.4, 24.9, 12.0, 25.3, 0.18, "#3e2c1e")
	_ob(Vector3(11.7, 1.9, 25.835), Vector3(0.08, 0.8, 0.04), Vector3.ZERO, "#6a5236", _south_wall())
	_ob(Vector3(11.7, 2.05, 25.835), Vector3(0.45, 0.08, 0.04), Vector3.ZERO, "#6a5236", _south_wall())
	_light(9.5, 1.4, 23.6, "ffb46a", 1.4, 5.0)


func _lamps() -> void:
	for p: Vector2 in [Vector2(9.5, 8.0), Vector2(18.5, 8.0), Vector2(9.5, 20.5), Vector2(18.5, 20.5)]:
		_ob(Vector3(p.x, 4.2, p.y), Vector3(0.03, 1.6, 0.03), Vector3.ZERO, "#2e2f33")
		_ob(Vector3(p.x, 3.3, p.y), Vector3(0.26, 0.28, 0.26), Vector3.ZERO, "#2e2f33")
		_box(p.x - 0.09, p.y - 0.09, p.x + 0.09, p.y + 0.09, 0.2, "#ffd08a", 3.18, "glow")
		_light(p.x, 3.1, p.y, "ffc27a", 2.0, 8.0)


func _cables() -> void:
	for p: Vector2 in PYLONS:
		var to := Vector2(0.4 if p.x < 14.0 else (27.6 if p.x > 14.0 else p.x), p.y if p.x != 14.0 else 25.6)
		for k in 3:
			var off := Vector2(0, (k - 1) * 0.14) if p.x != 14.0 else Vector2((k - 1) * 0.14, 0)
			var a := p + off + (to - p).normalized() * 0.65
			var b := to + off
			var d := b - a
			_ob(Vector3((a.x + b.x) / 2.0, 0.045, (a.y + b.y) / 2.0), Vector3(d.length(), 0.09, 0.09), Vector3(0, -atan2(d.y, d.x), 0), ["#1a1b1f", COPPER, "#2a2c32"][k])


func _board() -> void:
	var c := BOARD
	var z0: float = BREAKERS[0] - 0.4
	var z1: float = BREAKERS[-1] + 0.4
	_box(c.x + 0.1, z0, c.x + 0.25, z1, 2.05, "#26282e")
	for z: float in BREAKERS:
		_box(c.x + 0.04, z - 0.12, c.x + 0.1, z + 0.12, 0.7, "#1a1b1f", 0.95)
		for y: float in [1.05, 1.5]:
			_box(c.x + 0.0, z - 0.04, c.x + 0.1, z + 0.04, 0.1, PORCELAIN, y)
	_ob(Vector3(c.x + 0.2, 1.1, z0 - 0.25), Vector3(0.1, 0.5, 0.25), Vector3.ZERO, "#3a2a1e", _east_wall())
	_ob(Vector3(c.x + 0.215, 3.0, z0 - 0.25), Vector3(0.07, 3.6, 0.07), Vector3.ZERO, COPPER, _east_wall())
	_box(c.x - 0.3, z0 - 0.2, c.x + 0.25, z1 + 0.2, 0.004, "#3a1a10", 0.0, "inlay")
	_collide(c.x - 0.05, z0, c.x + 0.25, z1, 2.0)
	_light(c.x - 0.6, 2.2, c.y, "ffd08a", 1.4, 4.5)


func _fills() -> void:
	for p: Array in [[2.5, 2.5, "9a7dff"], [25.5, 23.5, "9a7dff"], [2.5, 23.5, "b07dff"], [25.5, 4.5, "7d9aff"]]:
		_light(float(p[0]), 3.6, float(p[1]), String(p[2]), 2.6, 12.0)
	_light(2.2, 2.4, 13.8, "4fd8c0", 2.4, 9.0)
	_light(TABLE.x, 2.2, TABLE.y + 0.4, "ff9a6a", 1.8, 6.0)


func _east_wall() -> Dictionary:
	return { "occ": g, "line": [1.0, o.x + 28.0] }


func _south_wall() -> Dictionary:
	return { "occ": g, "line": [2.0, o.y + 26.0] }


func _light(x: float, y: float, z: float, col: String, intensity: float, dist: float) -> void:
	mb._late_lights.append({ "type": "point", "pos": [o.x + x, y, o.y + z], "color": col, "intensity": intensity,
		"distance": dist, "decay": 1.4, "area": g })


static func items(mb: MapBuilder) -> void:
	var it: Dictionary = mb.layout.data.get("lab", {}).get("items", {})
	if it.is_empty() or not mb.quest.has("lab"):
		return
	var out := {}
	for id: String in it:
		var a: Array = it[id].at
		var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
		out[id] = { "name": String(it[id].name), "at": p, "rect": [p.x - 0.4, p.z - 0.4, p.x + 0.4, p.z + 0.4], "hidden": bool(it[id].get("hidden", false)) }
	if out.has("stout"):
		var p: Vector3 = out.stout.at
		var g := "D"
		mb.circle(p.x, p.z, 0.5, 1.1, "prop", { "surface": "wood" })
		mb.round_piece("barrel", g, p.x, p.z, 0.48, 1.05, "#3e2a1c")
		for hy: float in [0.15, 0.85]:
			mb.round_piece("hoop", g, p.x, p.z, 0.495, 0.06, "#3a3b40")
			mb.pieces[-1].y0 = hy
		mb.round_piece("lid", g, p.x, p.z, 0.46, 0.03, "#4a3626")
		mb.pieces[-1].y0 = 1.05
		mb.obox(g, Vector3(p.x - 0.5, 0.45, p.z), Vector3(0.1, 0.06, 0.06), Vector3.ZERO, "#8a7444")
		mb.obox(g, Vector3(p.x - 0.56, 0.42, p.z), Vector3(0.03, 0.08, 0.03), Vector3.ZERO, "#8a7444")
		mb.obox(g, Vector3(p.x - 0.482, 0.72, p.z), Vector3(0.01, 0.18, 0.12), Vector3.ZERO, "#c8a040")
		mb.obox(g, Vector3(p.x - 0.483, 0.83, p.z), Vector3(0.01, 0.04, 0.06), Vector3.ZERO, "#c8a040")
		out.stout.rect = [p.x - 1.2, p.z - 0.5, p.x - 0.4, p.z + 0.5]
	mb.quest.lab.items = out
	StudyDress.lady_stair(mb)
