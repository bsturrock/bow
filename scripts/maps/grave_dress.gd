class_name GraveDress
extends ChapelDress

const EARTH := ["#3a3428", "#342e23", "#41392b", "#2e2920"]
const OVERGROWN := ["#3c4530", "#37402b", "#424a33"]
const SUNKEN := "#26221b"
const STONES := ["#8f8a9c", "#7d7a88", "#9a96a6", "#858378", "#7b8272", "#6f6c74", "#a39e92"]
const MOSS := ["#4e5a36", "#58643e", "#44502f"]
const KERB := "#8a867a"
const GRAVEL := "#5c5850"
const STEM := "#3e5a2c"
const PETALS := ["#a8222a", "#e6dec6", "#c89a2e", "#7a2a6e"]
const LAMP := "#ffb45a"
const LAMP_LIGHT := "ffb46a"
const ANGEL := "#b8b2a2"
const ANGEL_SHADE := "#a49e8e"
const PLINTH := ["#7e7a70", "#8c887c", "#6a665c"]
const IRON_POST := "#1f2023"
const JITTER := Vector2(0.22, 0.18)
const LEAN := 0.2
const LIT_APART := 11.0
const ANGEL_AT := Vector2(42.65, -23.0)
const ANGEL_YAW := 0.35
const LEDGER := ["#6f6c66", "#77736a", "#65645c", "#706e74"]
const CHEST_TOMBS := [[Vector2(34.6, -26.95), 0.0], [Vector2(39.2, -26.95), 0.32]]
const GLASS_GLOW := { "C": 1.25, "K": 1.0 }
const LEAN_MODELS := ["headstone_round", "headstone_peak"]


static func graves(mb_: MapBuilder, g_: String, d: Dictionary) -> void:
	var gd := GraveDress.new()
	gd.mb = mb_
	gd.g = g_
	gd.o = Vector2.ZERO
	gd.rng.seed = hash(Vector2i(int(float(d.rect[0]) * 10.0) + 7, int(float(d.rect[1]) * 10.0) - 3))
	var r2 := RandomNumberGenerator.new()
	r2.seed = hash(Vector2i(int(float(d.rect[0]) * 10.0), int(float(d.rect[1]) * 10.0)))
	var w := float(d.size[0])
	var len_ := float(d.size[1])
	for p: Vector2 in MapBuilder.grid_cells(d):
		if mb_.rect_path_dist([p.x, p.y, p.x + w, p.y + len_]) < MapBuilder.PATH_CLEAR:
			continue
		gd._grave(d, p, w, len_, r2)


static func dress(mb_: MapBuilder) -> void:
	var gd := GraveDress.new()
	gd.mb = mb_
	gd.g = "G"
	gd.o = Vector2.ZERO
	gd.rng.seed = 131
	gd._angel(ANGEL_AT, ANGEL_YAW)
	for t: Array in CHEST_TOMBS:
		gd._chest_tomb(t[0], float(t[1]))
	gd._porch_lanterns()
	gd._lift_house()
	for p: Dictionary in mb_.pieces:
		if p.kind == "glass" and GLASS_GLOW.has(String(p.group)):
			p.glow = GLASS_GLOW[p.group]


func _grave(d: Dictionary, p: Vector2, w: float, len_: float, r2: RandomNumberGenerator) -> void:
	var dug := r2.randf() < float(d.get("open", 0.0))
	var shift := Vector2(rng.randf_range(-JITTER.x, JITTER.x), rng.randf_range(-JITTER.y, JITTER.y))
	if mb.rect_path_dist([p.x + shift.x, p.y + shift.y, p.x + w + shift.x, p.y + len_ + shift.y]) < MapBuilder.PATH_CLEAR:
		shift = Vector2.ZERO
	var yaw := rng.randf_range(-0.09, 0.09)
	p += shift
	var mid := Vector2(p.x + w / 2.0, p.y + 0.25 + (len_ - 0.25) / 2.0)
	var mound_h := 0.0
	if dug:
		mb._open_grave(g, p, w, len_, r2)
		mb.lairs.append({ "kind": "grave", "at": mid, "area": g })
	else:
		mound_h = _mound(mid, w - 0.1, len_ - 0.25, yaw)
		if r2.randf() < float(d.get("restless", 0.12)):
			mb.lairs.append({ "kind": "grave", "at": mid, "area": g })
			for k in 3:
				mb.obox(g, Vector3(mid.x + r2.randf_range(-0.3, 0.3), mound_h + 0.01, mid.y + r2.randf_range(-0.6, 0.6)), Vector3(0.5, 0.02, 0.06),
					Vector3(0, r2.randf_range(-0.6, 0.6), 0), "#1e1a14")
	var head := Vector2(mid.x, mid.y) + Vector2(0, 0.12 - 0.25 - (len_ - 0.25) / 2.0).rotated(-yaw)
	if bool(d.get("cross", false)):
		var c := Vector3(head.x, 0, head.y)
		var lean := Vector3(r2.randf_range(-0.12, 0.12), 0, r2.randf_range(-0.15, 0.15))
		lean.y = yaw
		var wood: String = ["#4a3c2c", "#3e3224", "#54442f"][rng.randi() % 3]
		mb.obox(g, c + Basis.from_euler(lean) * Vector3(0, 0.5, 0), Vector3(0.08, 1.0, 0.06), lean, wood)
		mb.obox(g, c + Basis.from_euler(lean) * Vector3(0, 0.72, 0), Vector3(0.5, 0.08, 0.06), lean, wood)
		mb.circle(c.x, c.z, 0.12, 1.0, "prop", { "surface": "wood" })
		_tribute(head + Vector2(0.28, 0.3).rotated(-yaw), yaw, dug)
		return
	var hh := mb.rng.randf_range(0.75, 1.05)
	var tint := mb.rng.randi()
	_headstone(head, w - 0.24, hh, yaw, String(STONES[tint % STONES.size()]))
	_tribute(head + Vector2(rng.randf_range(-0.25, 0.25), 0.34).rotated(-yaw), yaw, dug)


func _mound(c: Vector2, w: float, len_: float, yaw: float) -> float:
	var at := Vector3(c.x, 0, c.y)
	var rot := Vector3(0, yaw, 0)
	var b := Basis(Vector3.UP, yaw)
	var roll := rng.randf()
	if roll < 0.12:
		var col: String = LEDGER[rng.randi() % LEDGER.size()]
		if rng.randf() < 0.45:
			var half := len_ / 2.0 - 0.04
			_ob(at + b * Vector3(0, 0.07, -half / 2.0 - 0.04), Vector3(w, 0.14, half), rot, col)
			_ob(at + b * Vector3(0.03, 0.04, half / 2.0 + 0.06), Vector3(w - 0.04, 0.14, half), Vector3(0.12, yaw + 0.06, -0.05), col)
		else:
			_ob(at + Vector3(0, 0.07, 0), Vector3(w, 0.14, len_), rot, col)
		_ob(at + b * Vector3(0, 0.145, -len_ * 0.15), Vector3(w * 0.45, 0.012, 0.05), rot, "#5e5a54")
		return 0.14
	if roll < 0.3:
		var fill: String = GRAVEL if rng.randf() < 0.5 else OVERGROWN[rng.randi() % OVERGROWN.size()]
		for s: float in [-1.0, 1.0]:
			_ob(at + b * Vector3(s * (w / 2.0 - 0.05), 0.08, 0), Vector3(0.1, 0.16, len_), rot, KERB)
			_ob(at + b * Vector3(0, 0.075, s * (len_ / 2.0 - 0.05)), Vector3(w - 0.2, 0.15, 0.1), rot, KERB)
		_ob(at + Vector3(0, 0.05, 0), Vector3(w - 0.2, 0.1, len_ - 0.2), rot, fill)
		return 0.16
	if roll < 0.46:
		_ob(at + Vector3(0, 0.01, 0), Vector3(w - 0.1, 0.03, len_ - 0.15), rot, SUNKEN)
		return 0.03
	var col: String = OVERGROWN[rng.randi() % OVERGROWN.size()] if rng.randf() < 0.3 else EARTH[rng.randi() % EARTH.size()]
	var h := rng.randf_range(0.1, 0.2)
	_ob(at + Vector3(0, h / 2.0 - 0.02, 0), Vector3(w, h, len_), rot, col)
	_ob(at + Vector3(0, h - 0.02, 0), Vector3(w * 0.62, 0.1, len_ * 0.72), rot, "#" + Color(col).lightened(0.06).to_html(false))
	return h + 0.03


func _headstone(at: Vector2, w: float, hh: float, yaw: float, col: String) -> void:
	var b := Basis(Vector3.UP, yaw)
	var base := Vector3(at.x, 0, at.y)
	var roll := rng.randf()
	var top := hh
	if roll < 0.28:
		mb.piece("headstone", g, [at.x - w / 2.0, at.y - 0.12, at.x + w / 2.0, at.y + 0.12], hh, col)
	elif roll < 0.62:
		var lean := Vector3(rng.randf_range(-LEAN, LEAN * 0.6), yaw, rng.randf_range(-0.08, 0.08))
		if rng.randf() < 0.18:
			lean.x = -LEAN * 2.2
		var name: String = LEAN_MODELS[rng.randi() % LEAN_MODELS.size()]
		var box: AABB = MapMeshes.model(name).box
		mb.model(g, name, base - Vector3(0, rng.randf_range(0.03, 0.09), 0), lean,
			Vector3(w / box.size.x, hh / box.size.y, 0.24 / box.size.z), col)
	elif roll < 0.74:
		var stub := hh * rng.randf_range(0.35, 0.5)
		_ob(base + Vector3(0, stub / 2.0 - 0.03, 0), Vector3(w, stub, 0.22), Vector3(0, yaw, 0), col)
		for k in 2:
			_ob(base + b * Vector3((k - 0.5) * w * 0.5, stub - 0.03, 0), Vector3(w * 0.42, 0.14, 0.2), Vector3(0, yaw, (0.5 - k) * 0.5), col)
		_ob(base + b * Vector3(rng.randf_range(-0.2, 0.2), 0.2, 0.75), Vector3(w * 0.9, 0.1, hh * 0.5), Vector3(0.06, yaw + rng.randf_range(-0.5, 0.5), 0.1), col)
		top = stub
	elif roll < 0.86:
		top = hh + 0.7
		_ob(base + b * Vector3(0, 0.12, -0.08), Vector3(0.7, 0.24, 0.5), Vector3(0, yaw, 0), col)
		_ob(base + b * Vector3(0, 0.46, -0.08), Vector3(0.48, 0.44, 0.38), Vector3(0, yaw, 0), col)
		_ob(base + b * Vector3(0, 0.95, -0.08), Vector3(0.3, 0.56, 0.24), Vector3(0, yaw, 0), col)
		_ob(base + b * Vector3(0, 1.42, -0.08), Vector3(0.22, 0.4, 0.17), Vector3(0, yaw, 0), col)
		_ob(base + b * Vector3(0, top - 0.06, -0.08), Vector3(0.14, 0.14, 0.14), Vector3(0.785, yaw + 0.785, 0), col)
	else:
		var lean := Vector3(rng.randf_range(-0.1, 0.06), yaw, rng.randf_range(-0.06, 0.06))
		var lb := Basis.from_euler(lean)
		top = hh + 0.2
		_ob(base + Vector3(0, 0.1, 0), Vector3(0.6, 0.2, 0.34), Vector3(0, yaw, 0), col)
		_ob(base + lb * Vector3(0, 0.1 + top / 2.0, 0), Vector3(0.13, top, 0.11), lean, col)
		_ob(base + lb * Vector3(0, top * 0.74, 0), Vector3(0.56, 0.12, 0.11), lean, col)
	mb.box([at.x - w / 2.0, at.y - 0.12, at.x + w / 2.0, at.y + 0.12], top, "stone")
	if rng.randf() < 0.45:
		_ob(base + b * Vector3(rng.randf_range(-0.1, 0.1), 0.02, 0.04), Vector3(w * rng.randf_range(0.6, 1.1), 0.06, 0.4), Vector3(0, yaw, 0),
			MOSS[rng.randi() % MOSS.size()])


func _tribute(at: Vector2, yaw: float, dug: bool) -> void:
	var roll := rng.randf()
	if dug or roll > 0.24:
		return
	if roll < 0.12:
		_flowers(at, yaw)
	elif roll < 0.18:
		_votives(at)
	else:
		_grave_lantern(at, yaw)


func _flowers(at: Vector2, yaw: float) -> void:
	var col: String = PETALS[rng.randi() % PETALS.size()]
	for k in rng.randi_range(3, 5):
		var p := at + Vector2(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.06, 0.06)).rotated(-yaw)
		var tip := Vector3(p.x, 0, p.y)
		var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var tall := rng.randf_range(0.14, 0.24)
		_ob(tip + Basis.from_euler(lean) * Vector3(0, tall / 2.0, 0), Vector3(0.018, tall, 0.018), lean, STEM)
		_ob(tip + Basis.from_euler(lean) * Vector3(0, tall, 0), Vector3(0.07, 0.05, 0.07), Vector3(0, rng.randf_range(0, 1.5), 0), col)


func _votives(at: Vector2) -> void:
	for k in 3:
		var p := at + Vector2(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.08, 0.08))
		var h := rng.randf_range(0.06, 0.16)
		_round(p.x, p.y, 0.035, h, WAX[k], 0.0, "candle")
		_flame(p.x, p.y, h, 0.025)


func _grave_lantern(at: Vector2, yaw: float) -> void:
	_lantern(Vector3(at.x, 0.0, at.y), yaw, 0.7)
	if _far_from_lights(at):
		_light(Vector3(at.x, 0.5, at.y), 2.0, 5.5)


func _lantern(at: Vector3, yaw: float, k: float) -> void:
	var s := 0.26 * k
	var h := 0.42 * k
	_ob(at + Vector3(0, 0.02 * k, 0), Vector3(s + 0.04, 0.04 * k, s + 0.04), Vector3(0, yaw, 0), IRON)
	var b := Basis(Vector3.UP, yaw)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			_ob(at + b * Vector3(cx * s / 2.0, h / 2.0, cz * s / 2.0), Vector3(0.025 * k, h, 0.025 * k), Vector3(0, yaw, 0), IRON)
	mb.pieces.append({ "kind": "glow", "group": g, "rect": [at.x - s * 0.3, at.z - s * 0.3, at.x + s * 0.3, at.z + s * 0.3],
		"h": h * 0.55, "color": LAMP, "y0": at.y + 0.06 * k })
	_ob(at + Vector3(0, h + 0.03 * k, 0), Vector3(s + 0.06, 0.05 * k, s + 0.06), Vector3(0, yaw, 0), IRON)
	_ob(at + Vector3(0, h + 0.1 * k, 0), Vector3(s * 0.6, s * 0.6, s * 0.6), Vector3(0.785, yaw + 0.785, 0), IRON)
	_ob(at + Vector3(0, h + 0.22 * k, 0), Vector3(0.03, 0.1 * k, 0.1 * k), Vector3(0, yaw, 0), IRON)


func _far_from_lights(p: Vector2) -> bool:
	for lt: Dictionary in mb._late_lights:
		if Vector2(float(lt.pos[0]), float(lt.pos[2])).distance_to(p) < LIT_APART:
			return false
	return true


func _light(at: Vector3, intensity: float, reach: float, area := "") -> void:
	mb._late_lights.append({ "type": "point", "pos": [at.x, at.y, at.z], "color": LAMP_LIGHT, "intensity": intensity,
		"distance": reach, "decay": 1.4, "area": area if area != "" else g })


func _part(at: Vector3, b: Basis, c: Vector3, size: Vector3, rot: Vector3, col: String) -> void:
	_ob(at + b * c, size, (b * Basis.from_euler(rot)).get_euler(), col)


func _angel(p: Vector2, yaw: float) -> void:
	var at := Vector3(p.x, 0, p.y)
	var b := Basis(Vector3.UP, yaw)
	_part(at, b, Vector3(0, 0.12, 0), Vector3(1.3, 0.24, 1.05), Vector3.ZERO, PLINTH[0])
	_part(at, b, Vector3(0, 0.6, 0), Vector3(0.9, 0.72, 0.72), Vector3.ZERO, PLINTH[1])
	_part(at, b, Vector3(0, 0.62, 0.365), Vector3(0.56, 0.32, 0.02), Vector3.ZERO, PLINTH[2])
	_part(at, b, Vector3(0, 1.01, 0), Vector3(1.02, 0.1, 0.84), Vector3.ZERO, PLINTH[0])
	_part(at, b, Vector3(0, 1.4, 0), Vector3(0.64, 0.68, 0.5), Vector3.ZERO, ANGEL)
	_part(at, b, Vector3(0, 1.94, 0.02), Vector3(0.52, 0.44, 0.38), Vector3.ZERO, ANGEL)
	_part(at, b, Vector3(0, 2.3, 0.04), Vector3(0.46, 0.32, 0.32), Vector3.ZERO, ANGEL)
	_part(at, b, Vector3(0, 2.58, 0.14), Vector3(0.22, 0.26, 0.24), Vector3(0.55, 0, 0), ANGEL)
	_part(at, b, Vector3(0, 2.62, 0.08), Vector3(0.27, 0.24, 0.24), Vector3(0.45, 0, 0), ANGEL_SHADE)
	for s: float in [-1.0, 1.0]:
		_part(at, b, Vector3(s * 0.24, 2.32, 0.16), Vector3(0.11, 0.34, 0.11), Vector3(-0.7, 0, s * 0.25), ANGEL)
		_part(at, b, Vector3(s * 0.09, 2.5, 0.3), Vector3(0.1, 0.3, 0.1), Vector3(-0.35, 0, -s * 0.6), ANGEL)
		_part(at, b, Vector3(s * 0.36, 2.2, -0.3), Vector3(0.07, 1.4, 0.56), Vector3(0.22, s * 0.45, s * 0.12), ANGEL_SHADE)
		_part(at, b, Vector3(s * 0.52, 2.95, -0.46), Vector3(0.06, 0.62, 0.34), Vector3(0.42, s * 0.5, s * 0.38), ANGEL)
		_part(at, b, Vector3(s * 0.3, 0.3, 0.42), Vector3(0.36, 0.05, 0.22), Vector3(0, s * 0.3, 0), MOSS[0])
	_part(at, b, Vector3(0, 2.62, 0.28), Vector3(0.22, 0.13, 0.08), Vector3(0.3, 0, 0), ANGEL)
	_part(at, b, Vector3(0.12, 0.5, 0.362), Vector3(0.3, 0.45, 0.01), Vector3(0, 0, 0.1), MOSS[2])
	_part(at, b, Vector3(-0.45, 1.065, 0.2), Vector3(0.12, 0.02, 0.4), Vector3.ZERO, MOSS[1])
	var wreath := at + b * Vector3(0, 0.25, 0.4)
	for k in 10:
		var a := TAU * k / 10.0
		_ob(wreath + b * Vector3(cos(a) * 0.17, 0.02, sin(a) * 0.1), Vector3(0.09, 0.05, 0.07), Vector3(0, yaw - a, 0),
			[STEM, PETALS[0]][k % 2])
	for s: float in [-1.0, 1.0]:
		var c := at + b * Vector3(s * 0.52, 0.24, 0.4)
		_round(c.x, c.z, 0.04, 0.14, WAX[0], 0.24, "candle")
		_flame(c.x, c.z, 0.38, 0.03)
	mb.circle(p.x, p.y, 0.68, 3.2, "stone")
	var lp := at + b * Vector3(0, 0.9, 1.0)
	_light(lp, 2.4, 6.5)


func _chest_tomb(c: Vector2, askew: float) -> void:
	var at := Vector3(c.x, 0, c.y)
	var col: String = LEDGER[rng.randi() % LEDGER.size()]
	_ob(at + Vector3(0, 0.07, 0), Vector3(2.0, 0.14, 0.95), Vector3.ZERO, PLINTH[2])
	_ob(at + Vector3(0, 0.42, 0), Vector3(1.7, 0.56, 0.74), Vector3.ZERO, col)
	for s: float in [-1.0, 1.0]:
		_ob(at + Vector3(s * 0.42, 0.42, 0.375), Vector3(0.6, 0.34, 0.02), Vector3.ZERO, PLINTH[2])
		_ob(at + Vector3(s * 0.88, 0.42, 0.0), Vector3(0.12, 0.66, 0.84), Vector3.ZERO, PLINTH[1])
	if askew > 0.0:
		_ob(at + Vector3(0, 0.709, 0), Vector3(1.56, 0.01, 0.6), Vector3.ZERO, "#0e0c0a")
		_ob(at + Vector3(0.35, 0.78, 0.22), Vector3(1.95, 0.1, 0.96), Vector3(0.0, askew, -0.06), PLINTH[1])
		for k in 3:
			_ob(at + Vector3(-1.2 + k * 0.25, 0.04, 0.6 + k * 0.08), Vector3(0.18, 0.08, 0.14), Vector3(0.2, k * 1.3, 0.1), col)
	else:
		_ob(at + Vector3(0, 0.75, 0), Vector3(1.95, 0.1, 0.96), Vector3.ZERO, PLINTH[1])
		_ob(at + Vector3(0, 0.8, 0), Vector3(0.12, 0.012, 0.6), Vector3.ZERO, PLINTH[2])
		_ob(at + Vector3(0, 0.8, 0), Vector3(0.42, 0.012, 0.12), Vector3(0, 0, 0), PLINTH[2])
	_ob(at + Vector3(-0.5, 0.81, -0.2), Vector3(0.7, 0.03, 0.4), Vector3(0, 0.3, 0), MOSS[1])
	_ob(at + Vector3(0.7, 0.16, 0.42), Vector3(0.5, 0.06, 0.2), Vector3(0, -0.2, 0), MOSS[0])
	mb.box([c.x - 1.0, c.y - 0.48, c.x + 1.0, c.y + 0.48], 0.85, "stone")


func _porch_lanterns() -> void:
	for spot: Array in [[Vector2(26.1, -27.1), 1.0, "G"], [Vector2(30.9, -27.1), -1.0, "G"],
			[Vector2(11.1, -42.0), 1.0, "L"], [Vector2(11.1, -37.0), -1.0, "L"]]:
		var p: Vector2 = spot[0]
		var toward := Vector2(spot[1], 0) if p.y > -30.0 else Vector2(0, spot[1])
		_lamp_post(p, toward, String(spot[2]))


func _lamp_post(p: Vector2, toward: Vector2, area: String) -> void:
	var keep := g
	g = area
	var at := Vector3(p.x, 0, p.y)
	var yaw := atan2(toward.x, toward.y)
	var b := Basis(Vector3.UP, yaw)
	_ob(at + Vector3(0, 0.1, 0), Vector3(0.3, 0.2, 0.3), Vector3(0, yaw, 0), PLINTH[1])
	_ob(at + Vector3(0, 1.3, 0), Vector3(0.09, 2.4, 0.09), Vector3(0, yaw, 0), IRON_POST)
	_ob(at + b * Vector3(0, 2.45, 0.24), Vector3(0.05, 0.05, 0.56), Vector3(0, yaw, 0), IRON_POST)
	_ob(at + b * Vector3(0, 2.25, 0.12), Vector3(0.04, 0.04, 0.34), Vector3(-0.8, yaw, 0), IRON_POST)
	_ob(at + b * Vector3(0, 2.35, 0.48), Vector3(0.02, 0.18, 0.02), Vector3(0, yaw, 0), IRON_POST)
	_lantern(at + b * Vector3(0, 1.84, 0.48), yaw, 1.0)
	mb.circle(p.x, p.y, 0.16, 2.6, "prop", { "surface": "metal" })
	_light(at + b * Vector3(0, 2.0, 0.48), 3.2, 8.0, area)
	g = keep


func _lift_house() -> void:
	var keep := g
	g = "K"
	var beam_x := 45.1
	var beam_z := -37.5
	for k in 9:
		var y := 4.42 - k * 0.2
		_ob(Vector3(beam_x, y, beam_z), Vector3(0.05 if k % 2 == 0 else 0.015, 0.2, 0.015 if k % 2 == 0 else 0.05), Vector3.ZERO, IRON)
	_lantern(Vector3(beam_x, 2.08, beam_z), 0.3, 1.1)
	_light(Vector3(beam_x, 2.3, beam_z), 3.4, 9.0, "K")
	_crates(Vector2(45.0, -33.0))
	_rope(Vector2(49.0, -33.2))
	_shackles(45.0, 46.8)
	_drag(Vector2(44.4, -41.0), Vector2(46.9, -39.3))
	g = keep


func _crates(c: Vector2) -> void:
	var wood := ["#5a4430", "#4e3a28", "#634c34"]
	_ob(Vector3(c.x, 0.4, c.y), Vector3(0.8, 0.8, 0.8), Vector3(0, 0.12, 0), wood[0])
	_ob(Vector3(c.x + 0.95, 0.3, c.y + 0.1), Vector3(0.62, 0.6, 0.62), Vector3(0, -0.2, 0), wood[1])
	_ob(Vector3(c.x + 0.1, 1.1, c.y - 0.05), Vector3(0.6, 0.6, 0.6), Vector3(0, 0.5, 0), wood[2])
	for k in 3:
		_ob(Vector3(c.x - 0.1 + k * 0.5, 0.2, c.y - 0.75), Vector3(0.44, 0.4, 0.34), Vector3(0.15, k * 0.6, 0.1), ["#8a7a58", "#7e6e4e"][k % 2])
	mb.box([c.x - 0.5, c.y - 1.0, c.x + 1.35, c.y + 0.5], 1.4, "prop", { "surface": "wood" })


func _rope(c: Vector2) -> void:
	for k in 4:
		_round(c.x, c.y, 0.36 - k * 0.04, 0.05, ["#8a7448", "#7a6640"][k % 2], k * 0.05)
	_round(c.x, c.y, 0.14, 0.205, "#2a241a", 0.0)
	_ob(Vector3(c.x + 0.5, 0.025, c.y + 0.1), Vector3(0.6, 0.04, 0.05), Vector3(0, 0.4, 0), "#8a7448")
	for k in 6:
		_ob(Vector3(c.x - 0.6 - k * 0.09, 0.03, c.y + 0.25 + (k % 2) * 0.03), Vector3(0.1, 0.04, 0.06), Vector3(0, 0.3 + (k % 2) * 1.2, 0), IRON)
	mb.circle(c.x, c.y, 0.38, 0.25, "prop", { "surface": "wood" })


func _shackles(x0: float, x1: float) -> void:
	var wall := -43.85
	for x: float in [x0, (x0 + x1) / 2.0, x1]:
		_ob(Vector3(x, 2.0, wall + 0.02), Vector3(0.12, 0.12, 0.06), Vector3.ZERO, IRON)
		for k in 5:
			_ob(Vector3(x, 1.88 - k * 0.11, wall + 0.06), Vector3(0.04 if k % 2 == 0 else 0.012, 0.11, 0.012 if k % 2 == 0 else 0.04), Vector3.ZERO, IRON)
		_ob(Vector3(x, 1.28, wall + 0.08), Vector3(0.16, 0.05, 0.1), Vector3(0, 0, 0.2), IRON)


func _drag(a: Vector2, b: Vector2) -> void:
	var n := 7
	for k in n:
		var t := (k + 0.5) / n
		var p := a.lerp(b, t) + Vector2(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
		_ob(Vector3(p.x, 0.04, p.y), Vector3(a.distance_to(b) / n + 0.08, 0.01, rng.randf_range(0.12, 0.3)),
			Vector3(0, -(b - a).angle() + rng.randf_range(-0.2, 0.2), 0), ["#3a1612", "#2e120e"][k % 2])
