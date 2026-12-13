class_name ShoreDress
extends ChapelDress

const TAR := "#2a221a"
const NET := "#4c4e46"
const CORK := "#a8844a"
const POST := "#3a2e22"
const PLANK := "#6b5536"
const PLANK_DARK := "#4a3a26"
const ROPE := "#8a7a56"


static func dress(mb_: MapBuilder) -> void:
	var d := ShoreDress.new()
	d.mb = mb_
	d.g = "L"
	d.o = Vector2.ZERO
	d.rng.seed = 53
	var boats := 0
	for e: Dictionary in mb_.layout.data.get("dressing", []):
		if String(e.get("area", "")) != "L":
			continue
		match String(e.kind):
			"boat":
				var r := MapBuilder._floats(e.rect)
				if boats == 0:
					d._beached(r)
				else:
					d._upturned(r)
				boats += 1
			"netrack":
				d._net_rack(MapBuilder._floats(e.rect))
			"jetty":
				d._jetty(MapBuilder._floats(e.rect))
			"ruin":
				d._hostel(MapBuilder._floats(e.rect), e.has("whole"))
	d._gear()


func _model(name: String, at: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE, col := "") -> void:
	mb.model(g, name, at, rot, scale, col)


func _beached(r: Array) -> void:
	var c := Vector3((r[0] + r[2]) / 2.0, 0.0, (r[1] + r[3]) / 2.0)
	_model("boat", c + Vector3(0, 0.02, 0), Vector3(0.1, 0.12, 0))
	for k in 2:
		_model("oar", c + Vector3(-0.2 + k * 0.25, 0.4, -0.15 + k * 0.3), Vector3(0.04, 0.12 + 0.16 * k, 0.03))
	for k in 4:
		_ob(Vector3(c.x + 0.2, 0.012, c.z - 1.4 - k * 0.9), Vector3(0.5, 0.012, 0.9), Vector3(0, 0.12, 0), "#3a362c")


func _upturned(r: Array) -> void:
	var c := Vector3((r[0] + r[2]) / 2.0, 0.0, (r[1] + r[3]) / 2.0)
	for sx: float in [-1.0, 1.0]:
		var t := c + Vector3(sx * 1.0, 0, 0)
		_ob(t + Vector3(0, 0.46, 0), Vector3(0.12, 0.08, 1.3), Vector3.ZERO, WOOD)
		for sz: float in [-1.0, 1.0]:
			for lx: float in [-1.0, 1.0]:
				_ob(t + Vector3(lx * 0.12, 0.23, sz * 0.5), Vector3(0.06, 0.5, 0.06), Vector3(0, 0, lx * 0.25), WOOD_DARK)
	_model("boat", c + Vector3(0, 1.14, 0), Vector3(PI, 0.05, 0))
	_model("bucket", c + Vector3(1.2, 0, 1.0), Vector3.ZERO, Vector3.ONE, TAR)
	_ob(c + Vector3(1.0, 0.03, 1.2), Vector3(0.35, 0.04, 0.08), Vector3(0, 0.6, 0), "#5a4a36")
	_ob(c + Vector3(0.3, 0.006, 0.4), Vector3(1.6, 0.008, 1.1), Vector3(0, 0.3, 0), "#1e1a15")


func _net_rack(r: Array) -> void:
	var x: float = (r[0] + r[2]) / 2.0
	var z0: float = r[1]
	var z1: float = r[3]
	var posts := int(round((z1 - z0) / 2.0))
	for k in posts + 1:
		_round(x, z0 + (z1 - z0) * k / posts, 0.06, 2.0, POST)
	_ob(Vector3(x, 1.95, (z0 + z1) / 2.0), Vector3(0.08, 0.08, z1 - z0 + 0.2), Vector3.ZERO, WOOD_DARK)
	var span := (z1 - z0) / posts
	var z := z0 + 0.1
	while z < z1 - 0.05:
		var u := fposmod(z - z0, span) / span
		var drop := 1.15 + sin(u * PI) * 0.3 + rng.randf_range(-0.05, 0.05)
		_ob(Vector3(x, 1.92 - drop / 2.0, z), Vector3(0.012, drop, 0.012), Vector3(rng.randf_range(-0.04, 0.04), 0, 0), NET)
		if rng.randf() < 0.5:
			_ob(Vector3(x - 0.02, 1.86, z), Vector3(0.05, 0.07, 0.09), Vector3.ZERO, CORK)
		_ob(Vector3(x, 1.92 - drop + 0.02, z), Vector3(0.035, 0.035, 0.05), Vector3.ZERO, "#3a3a3c")
		z += 0.2
	for k in 6:
		var y := 1.8 - k * 0.2
		for s in posts:
			var a := z0 + s * span
			var sag := 0.04 + k * 0.05
			_ob(Vector3(x, y - sag, a + span * 0.5), Vector3(0.01, 0.01, span - 0.1), Vector3.ZERO, NET)
	if r[0] < -33.0:
		for k in 5:
			_ob(Vector3(x + 0.7 + rng.randf_range(-0.2, 0.2), 0.08 + k * 0.03, z0 + 1.2 + rng.randf_range(-0.3, 0.3)),
				Vector3(rng.randf_range(0.6, 0.9), 0.1, rng.randf_range(0.5, 0.8)), Vector3(0, rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), NET)
		for k in 4:
			_ob(Vector3(x + 0.5 + rng.randf_range(-0.3, 0.4), 0.2, z0 + 1.0 + rng.randf_range(-0.4, 0.5)), Vector3(0.05, 0.07, 0.09),
				Vector3(0, rng.randf(), 0), CORK)


func _jetty(r: Array) -> void:
	var x0: float = r[0]
	var x1: float = r[2]
	var z0: float = r[1]
	var z1: float = r[3]
	var xc := (x0 + x1) / 2.0
	var z := z0 + 0.15
	while z < z1:
		_ob(Vector3(xc, 0.032, z), Vector3(x1 - x0 - 0.04, 0.006, 0.025), Vector3(0, rng.randf_range(-0.01, 0.01), 0), PLANK_DARK)
		z += rng.randf_range(0.26, 0.32)
	for sx: float in [x0, x1]:
		_ob(Vector3(sx, -0.08, (z0 + z1) / 2.0), Vector3(0.12, 0.2, z1 - z0), Vector3.ZERO, PLANK_DARK)
	var deep := float(MapMeshes.BED_DEPTH.lake)
	var k := 0
	z = z0 + 0.3
	while z < z1 + 0.1:
		for sx: float in [x0 - 0.08, x1 + 0.08]:
			var up := 0.6 if (k % 3 == 0 and sx > xc) or z < z0 + 1.0 else 0.1
			_round(sx, z, 0.12, deep + up, POST, -deep)
		z += 2.4
		k += 1
	for k2 in 4:
		_ob(Vector3(xc + 0.5, -0.18 - k2 * 0.3, z0 - 0.08), Vector3(0.5, 0.05, 0.05), Vector3.ZERO, WOOD)
	for sx: float in [-0.25, 0.25]:
		_ob(Vector3(xc + 0.5 + sx, -0.45, z0 - 0.1), Vector3(0.06, 1.2, 0.06), Vector3.ZERO, WOOD_DARK)
	var lp := Vector2(x1 - 0.15, z0 + 1.6)
	_round(lp.x, lp.y, 0.07, 2.2, POST)
	_ob(Vector3(lp.x - 0.2, 2.15, lp.y), Vector3(0.45, 0.05, 0.05), Vector3.ZERO, WOOD_DARK)
	mb.piece("glow", g, [lp.x - 0.47, lp.y - 0.1, lp.x - 0.27, lp.y + 0.1], 0.26, Lamp.GLOW, 1.82)
	mb._late_lights.append(Lamp.light(Vector3(lp.x - 0.37, 1.95, lp.y), g, 6.0, 14.0).merged({ "burn": "lantern" }))
	_model("rope", Vector3(x0 + 0.5, 0.035, z0 + 3.0))
	_model("rope", Vector3(x1 - 0.45, 0.035, z0 + 6.2), Vector3(0, 1.2, 0), Vector3(0.8, 1, 0.8))
	var bt := Vector3(x0 - 1.0, -0.3, z0 + 5.5)
	_model("boat", bt, Vector3(0.03, PI / 2.0 + 0.06, 0.02))
	_ob(Vector3(x0 - 0.5, 0.25, z0 + 3.95), Vector3(0.025, 0.025, 0.95), Vector3(0.35, 0.3, 0), ROPE)


func _hostel(r: Array, whole: bool) -> void:
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var heights := [2.6, 1.4, 2.1, 0.9, 1.8, 2.4]
	var spots := [Vector2(x0 + 0.2, z0 + 0.2), Vector2((x0 + x1) / 2.0, z0 + 0.2), Vector2(x1 - 0.2, z0 + 0.2),
		Vector2(x0 + 0.2, z1 - 0.2), Vector2(x0 + 3.0, z1 - 0.2), Vector2(x1 - 0.2, z1 - 0.2)]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var h: float = heights[i]
		_ob(Vector3(p.x, h / 2.0, p.y), Vector3(0.22, h, 0.22), Vector3(0, 0, rng.randf_range(-0.04, 0.04)), "#3e3226")
		_ob(Vector3(p.x, h + 0.06, p.y), Vector3(0.24, 0.12, 0.24), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)), "#2e2620")
	_ob(Vector3(x0 + 5.6, 0.32, z0 + 3.2), Vector3(4.6, 0.2, 0.22), Vector3(0, 0.35, 0.1), "#3a2e24")
	_ob(Vector3(x0 + 6.6, 0.45, z0 + 2.4), Vector3(0.14, 0.14, 2.6), Vector3(0.3, 0.2, 0), "#3e3228")
	for k in 14:
		_ob(Vector3(rng.randf_range(x0 + 3.0, x1 - 1.0), 0.03 + 0.02 * (k % 3), rng.randf_range(z0 + 0.8, z1 - 0.8)),
			Vector3(0.38, 0.02, 0.26), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), ["#3a3c40", "#45474a", "#2e3034"][k % 3])
	var st := Vector2(x1 - 0.75, (z0 + z1) / 2.0)
	if whole:
		mb.in_era(Era.BEFORE, _hearth.bind(st))
		mb.in_era(Era.PAST | Era.AFTER, _hearth.bind(st, x1 - MapBuilder.RUIN_T / 2.0))
		mb.in_era(Era.PAST | Era.AFTER, _chimney.bind(st, x1 - MapBuilder.RUIN_T / 2.0))
	else:
		_hearth(st)
	for k in 2:
		var bx := x0 + 5.0 + k * 2.2
		var sag := 0.0 if k == 0 else 0.25
		_ob(Vector3(bx, 0.35, z0 + 0.9), Vector3(1.9, 0.08, 0.8), Vector3(0, 0, sag), "#4a3a2a")
		for c: Vector2 in [Vector2(-0.9, -0.35), Vector2(0.9, -0.35), Vector2(-0.9, 0.35), Vector2(0.9, 0.35)]:
			var leg := 0.8 if sag == 0.0 or c.x > 0.0 else 0.12
			_ob(Vector3(bx + c.x, leg / 2.0, z0 + 0.9 + c.y), Vector3(0.07, leg, 0.07), Vector3.ZERO, "#3a2e22")
		_ob(Vector3(bx, 0.42, z0 + 0.9), Vector3(1.6, 0.08, 0.6), Vector3(0, 0.1, 0.05 + sag), "#5a5242")
	mb.box([x0 + 3.95, z0 + 0.45, x0 + 8.25, z0 + 1.35], 0.8, "prop", { "surface": "wood" })
	_fish_rack(Vector2(x1 + 2.2, z1 + 1.2))


func _hearth(st: Vector2, east_wall := INF) -> void:
	var drops_with_the_wall := _drops_with(east_wall)
	mb.box([st.x - 0.45, st.y - 0.7, st.x + 0.45, st.y + 0.7], 3.4, "stone")
	_ob(Vector3(st.x, 1.7, st.y), Vector3(0.9, 3.4, 1.4), Vector3.ZERO, "#5a5650", drops_with_the_wall)
	_ob(Vector3(st.x, 3.45, st.y), Vector3(1.0, 0.1, 1.5), Vector3.ZERO, "#4a4640", drops_with_the_wall)
	_ob(Vector3(st.x - 0.46, 0.45, st.y), Vector3(0.04, 0.8, 0.8), Vector3.ZERO, "#1a1816", drops_with_the_wall)
	_ob(Vector3(st.x - 0.9, 0.02, st.y), Vector3(0.9, 0.03, 1.2), Vector3.ZERO, "#3a3632")


static func _drops_with(east_wall: float) -> Dictionary:
	return {} if east_wall == INF else { "occ": "hostel", "line": [1.0, east_wall] }


func _chimney(st: Vector2, east_wall: float) -> void:
	var drops_with_the_wall := _drops_with(east_wall)
	_ob(Vector3(st.x, 4.36, st.y), Vector3(0.8, 1.84, 1.3), Vector3.ZERO, "#5a5650", drops_with_the_wall)
	_ob(Vector3(st.x, 5.32, st.y), Vector3(0.92, 0.1, 1.42), Vector3.ZERO, "#4a4640", drops_with_the_wall)


func _fish_rack(c: Vector2) -> void:
	var w := 2.4
	for sx: float in [-w / 2.0, w / 2.0]:
		for sz: float in [-1.0, 1.0]:
			_ob(Vector3(c.x + sx, 0.85, c.y + sz * 0.25), Vector3(0.06, 1.8, 0.06), Vector3(sz * 0.28, 0, 0), POST)
	for y: float in [1.6, 1.15]:
		_ob(Vector3(c.x, y, c.y), Vector3(w + 0.2, 0.05, 0.05), Vector3.ZERO, WOOD_DARK)
		var x := c.x - w / 2.0 + 0.2
		while x < c.x + w / 2.0 - 0.1:
			_ob(Vector3(x, y - 0.22, c.y + rng.randf_range(-0.02, 0.02)), Vector3(0.14, 0.4, 0.03), Vector3(0, rng.randf_range(-0.3, 0.3), rng.randf_range(-0.1, 0.1)),
				["#b8a882", "#a89870", "#c8b890"][rng.randi() % 3])
			_ob(Vector3(x, y - 0.46, c.y), Vector3(0.1, 0.08, 0.04), Vector3.ZERO, "#8a7a5a")
			x += rng.randf_range(0.17, 0.24)
	mb.box([c.x - w / 2.0 - 0.1, c.y - 0.45, c.x + w / 2.0 + 0.1, c.y + 0.45], 1.8, "prop", { "noRay": true, "surface": "wood" })


func _gear() -> void:
	var crates: Array = []
	for e: Dictionary in mb.layout.data.get("dressing", []):
		if String(e.get("area", "")) == "L" and String(e.kind) == "crate":
			crates.append(Vector2(float(e.at[0]), float(e.at[1])))
	for i in range(0, crates.size(), 2):
		var c: Vector2 = crates[i]
		var b := c + Vector2(1.0 if i == 0 else -1.1, 0.4)
		_model("barrel", Vector3(b.x, 0, b.y), Vector3(0, rng.randf() * TAU, 0))
		mb.circle(b.x, b.y, 0.32, 0.85, "prop", { "surface": "wood" })
		for k in 3:
			var t := c + Vector2(0.2 + k * 0.45 if k < 2 else 0.4, 1.0)
			_model("eeltrap", Vector3(t.x, 0.0 if k < 2 else 0.4, t.y), Vector3(0, PI / 2.0 + rng.randf_range(-0.2, 0.2) if k < 2 else 0.1, 0))
		_model("rope", Vector3(c.x - 0.3, 0, c.y + 1.8), Vector3(0, rng.randf() * TAU, 0))
	var w := Vector2(-21.5, -40.8)
	_model("capstan", Vector3(w.x, 0, w.y), Vector3(0, 0.3, 0))
	mb.circle(w.x, w.y, 0.55, 0.9, "prop", { "surface": "wood" })
	var tie := Vector2(-19.85, -43.0)
	var from := w + (tie - w).normalized() * 0.45
	_ob(Vector3((from.x + tie.x) / 2.0, 0.12, (from.y + tie.y) / 2.0), Vector3(0.03, 0.03, from.distance_to(tie)),
		Vector3(0, atan2(tie.x - from.x, tie.y - from.y), 0), ROPE)
	for p: Vector2 in [Vector2(-25.5, -47.2), Vector2(-3.0, -47.4)]:
		_round(p.x, p.y, 0.13, 0.9, POST)
		_ob(Vector3(p.x, 0.75, p.y), Vector3(0.3, 0.05, 0.3), Vector3(0, 0.4, 0), ROPE)
