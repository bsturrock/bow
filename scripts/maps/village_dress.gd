class_name VillageDress
extends ChapelDress

const SETTS := ["#5e5a52", "#57534b", "#635e54", "#4f4b44", "#5a5449"]
const SETTS_WORN := ["#6e6a60", "#68645a"]
const SETT_MISSING := 0.1
const SETT := Vector2(0.38, 0.3)
const SETT_GAP := 0.07
const SETT_TURN := 0.35
const LAMP := "#ffb45a"
const BLOOMS := ["#c8bca0", "#8a2a3a", "#6a4a7a", "#d8d0b8"]


static func dress(mb_: MapBuilder) -> void:
	var d := VillageDress.new()
	d.mb = mb_
	d.o = Vector2.ZERO
	d.rng.seed = 71
	d.g = "V"
	d._apron([[Vector2(-4.0, 22.0), 3.5], [Vector2(0.0, 16.5), 3.1], [Vector2(-2.0, 19.3), 2.6], [Vector2(-1.0, 24.2), 2.3]],
		[[Vector2(-4.0, 22.0), 1.35], [Vector2(0.0, 16.5), 1.55], [Vector2(0.5, 13.2), 1.0]], [[-2.15, 24.45, 0.35, 25.45]])
	d._vigil(Vector2(0.0, 16.5))
	d._lantern(Vector3(-5.0, 1.95, 22.08), Vector3(0, 0, 1), 2.5)
	d._lamp_post(Vector2(-13.7, 23.3), 2.1, Vector3(0, 0, 1))
	d.g = "O"
	d._scarecrow(Vector2(-38.5, 29.9))
	d._lamp_post(Vector2(-36.4, 35.4), 1.8, Vector3(1, 0, 0))
	d._lantern(Vector3(-41.54, 1.9, 45.4), Vector3(1, 0, 0), 3.0)
	d.g = "S"
	d._crown_wall()


func _blob_edge(p: Vector2, blobs: Array) -> float:
	var e := -INF
	for b: Array in blobs:
		e = maxf(e, 1.0 - p.distance_to(b[0]) / float(b[1]))
	return e + sin(p.x * 1.7 + p.y * 0.4) * 0.07 + cos(p.y * 2.3 - p.x * 0.9) * 0.07


func _kept_out(p: Vector2, rings: Array, rects: Array) -> bool:
	for k: Array in rings:
		if p.distance_to(k[0]) < float(k[1]):
			return true
	for r: Array in rects:
		if p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]:
			return true
	return mb.path_dist(p.x, p.y) < 1.4


func _apron(blobs: Array, rings: Array, rects: Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for b: Array in blobs:
		var c: Vector2 = b[0]
		var r := float(b[1]) + 0.3
		lo = Vector2(minf(lo.x, c.x - r), minf(lo.y, c.y - r))
		hi = Vector2(maxf(hi.x, c.x + r), maxf(hi.y, c.y + r))
	mb.pieces = mb.pieces.filter(func(p: Dictionary) -> bool:
		return not (p.kind == "tuft" and _blob_edge(Vector2(float(p.at[0]), float(p.at[1])), blobs) > -0.05))
	var ax := Vector2.from_angle(SETT_TURN)
	var ay := Vector2(-ax.y, ax.x)
	var mid := (lo + hi) / 2.0
	var reach := ceili(lo.distance_to(hi) / 2.0 / SETT.y)
	for j in range(-reach, reach + 1):
		for i in range(-reach, reach + 1):
			var p := mid + ax * (i + (0.5 if j % 2 else 0.0)) * (SETT.x + SETT_GAP) + ay * j * (SETT.y + SETT_GAP)
			var e := _blob_edge(p, blobs)
			if e <= 0.0 or rng.randf() > smoothstep(0.0, 0.3, e) - SETT_MISSING or _kept_out(p, rings, rects):
				continue
			var h := rng.randf_range(0.03, 0.05)
			var worn := e > 0.55 and rng.randf() < 0.5
			var col: String = SETTS_WORN[rng.randi() % SETTS_WORN.size()] if worn else SETTS[rng.randi() % SETTS.size()]
			_ob(Vector3(p.x, h / 2.0 - 0.012, p.y), Vector3(SETT.x - rng.randf_range(0.0, 0.05), h, SETT.y - rng.randf_range(0.0, 0.04)),
				Vector3(0, -SETT_TURN + rng.randf_range(-0.05, 0.05), 0), col)


func _vigil(c: Vector2) -> void:
	var lit := [[0.15, 0.95, 0.05, 0.26], [0.55, 1.0, 0.045, 0.16], [0.95, 0.9, 0.05, 0.3], [1.3, 1.02, 0.04, 0.2],
		[-0.35, 1.0, 0.045, 0.22], [2.1, 0.98, 0.05, 0.18], [-0.9, 0.97, 0.04, 0.12]]
	for s: Array in lit:
		var a := float(s[0])
		var rad := float(s[1])
		_candle(c.x + cos(a) * rad, c.y + sin(a) * rad, 0.25, float(s[2]), float(s[3]), true)
	for s: Array in [[0.4, 0.62, 0.045, 0.2], [0.05, 0.6, 0.04, 0.32]]:
		var a := float(s[0])
		_candle(c.x + cos(a) * float(s[1]), c.y + sin(a) * float(s[1]), 0.5, float(s[2]), float(s[3]), true)
	for s: Array in [[0.3, 1.38, 0.06, 0.14], [0.75, 1.42, 0.05, 0.24], [1.15, 1.36, 0.055, 0.1]]:
		var a := float(s[0])
		_candle(c.x + cos(a) * float(s[1]), c.y + sin(a) * float(s[1]), 0.0, float(s[2]), float(s[3]), false)
	for k in 3:
		var a := 0.75 + k * 0.42 + rng.randf_range(-0.1, 0.1)
		var at := Vector3(c.x + cos(a) * 1.02, 0.258, c.y + sin(a) * 1.02)
		var yaw := -a + PI / 2.0 + rng.randf_range(-0.3, 0.3)
		var along := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		_ob(at, Vector3(0.34, 0.018, 0.05), Vector3(0, yaw, 0), "#4a5a32")
		for f in 3:
			var tip := at + along * (0.17 + f * 0.035) + along.cross(Vector3.UP) * (f - 1) * 0.045
			_ob(tip + Vector3(0, 0.02, 0), Vector3(0.07, 0.045, 0.07), Vector3(0, yaw + f, 0), BLOOMS[(k + f) % BLOOMS.size()])
	_ob(Vector3(c.x - 0.75, 0.255, c.y + 0.62), Vector3(0.22, 0.012, 0.16), Vector3(0, 0.5, 0), "#d8d0bc")
	mb._late_lights.append({ "type": "point", "pos": [c.x + 0.8, 0.7, c.y + 0.8], "color": "ffb45a", "intensity": 2.5,
		"distance": 6.0, "decay": 1.3, "area": g })


func _lantern(hook: Vector3, out: Vector3, power: float) -> void:
	var at := hook + out * 0.28
	_ob(hook + out * 0.15 + Vector3(0, 0.06, 0), Vector3(0.03 + absf(out.x) * 0.3, 0.03, 0.03 + absf(out.z) * 0.3), Vector3.ZERO, IRON)
	_ob(at + Vector3(0, -0.02, 0), Vector3(0.012, 0.16, 0.012), Vector3.ZERO, IRON)
	_ob(at + Vector3(0, -0.12, 0), Vector3(0.17, 0.05, 0.17), Vector3(0, 0.785, 0), IRON)
	mb.pieces.append({ "kind": "glow", "group": g, "rect": [at.x - 0.065, at.z - 0.065, at.x + 0.065, at.z + 0.065], "h": 0.215,
		"color": LAMP, "y0": at.y - 0.355 })
	_ob(at + Vector3(0, -0.36, 0), Vector3(0.16, 0.03, 0.16), Vector3.ZERO, IRON)
	for k in 4:
		_ob(at + Vector3(0.06 if k & 1 else -0.06, -0.24, 0.06 if k & 2 else -0.06), Vector3(0.015, 0.24, 0.015), Vector3.ZERO, IRON)
	mb._late_lights.append({ "type": "point", "pos": [at.x + out.x * 0.3, at.y - 0.3, at.z + out.z * 0.3], "color": "ffb45a",
		"intensity": power, "distance": 7.0, "decay": 1.3, "area": g })


func _lamp_post(p: Vector2, h: float, out: Vector3) -> void:
	_ob(Vector3(p.x, h / 2.0, p.y), Vector3(0.09, h, 0.09), Vector3.ZERO, WOOD_DARK)
	_ob(Vector3(p.x, 0.12, p.y), Vector3(0.2, 0.24, 0.2), Vector3(0, 0.3, 0), "#5e5a52")
	mb.circle(p.x, p.y, 0.12, h, "prop", { "surface": "wood" })
	_lantern(Vector3(p.x, h - 0.08, p.y), out, 3.0)


const COAT := "#5a2a24"
const COAT_DARK := "#4a2220"
const SLEEVE := "#4a3a2e"
const STRAW := "#c8b070"
const BURLAP := "#a8945a"
const HAT := "#2a2420"
const CROW := "#121214"
const WINDFALL := ["#8a2a22", "#6a2a1e", "#9a4a2a"]


func _scarecrow(c: Vector2) -> void:
	var yaw := PI / 4.0 + 0.15
	var b := Basis(Vector3.UP, yaw)
	var base := Vector3(c.x, 0, c.y)
	var put := func(local: Vector3, size: Vector3, col: String, roll := 0.0) -> void:
		_ob(base + b * local, size, Vector3(0, yaw, roll), col)
	put.call(Vector3(0, 1.15, 0), Vector3(0.09, 2.3, 0.09), WOOD_DARK)
	put.call(Vector3(0, 1.74, -0.02), Vector3(1.7, 0.07, 0.07), WOOD_DARK, 0.04)
	put.call(Vector3(0, 1.42, 0), Vector3(0.52, 0.66, 0.27), COAT)
	for k in 4:
		put.call(Vector3(-0.19 + k * 0.125, 0.98 - (k % 2) * 0.06, 0.005), Vector3(0.11, 0.3 + (k % 2) * 0.12, 0.25), COAT_DARK, (k - 1.5) * 0.08)
	put.call(Vector3(0, 1.2, 0.137), Vector3(0.5, 0.05, 0.02), "#8a7450")
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(s * 0.5, 1.72, -0.02), Vector3(0.53, 0.2, 0.22), SLEEVE, s * 0.05)
		for k in 4:
			put.call(Vector3(s * (0.8 + k * 0.025), 1.68 + (k - 1.5) * 0.05, -0.04 + (k % 2) * 0.05), Vector3(0.16, 0.025, 0.03), STRAW, s * (k - 1.5) * 0.35)
	put.call(Vector3(0, 1.92, 0), Vector3(0.2, 0.06, 0.2), "#8a7450")
	put.call(Vector3(0, 2.11, 0), Vector3(0.3, 0.34, 0.28), BURLAP, 0.12)
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(s * 0.07, 2.15, 0.142), Vector3(0.05, 0.05, 0.02), "#141210")
	put.call(Vector3(0, 2.03, 0.142), Vector3(0.15, 0.018, 0.02), "#3a2a1c")
	put.call(Vector3(0, 2.3, 0), Vector3(0.62, 0.03, 0.56), HAT, 0.1)
	put.call(Vector3(0, 2.4, 0), Vector3(0.3, 0.2, 0.28), HAT, 0.1)
	put.call(Vector3(0, 2.33, 0), Vector3(0.32, 0.04, 0.3), COAT, 0.1)
	put.call(Vector3(-0.62, 1.875, -0.02), Vector3(0.2, 0.12, 0.1), CROW, -0.2)
	put.call(Vector3(-0.52, 1.95, -0.02), Vector3(0.08, 0.08, 0.08), CROW)
	put.call(Vector3(-0.47, 1.94, -0.02), Vector3(0.06, 0.02, 0.025), "#3a3430")
	put.call(Vector3(-0.76, 1.86, -0.02), Vector3(0.14, 0.025, 0.07), CROW, 0.35)
	mb.circle(c.x, c.y, 0.15, 2.3, "prop", { "surface": "wood" })
	for spot: Vector3 in [Vector3(0.9, 0.0, 0.6), Vector3(-0.7, 0.0, 1.2)]:
		var p := base + b * spot
		var turn := rng.randf() * TAU
		var fwd := Vector3.RIGHT.rotated(Vector3.UP, turn)
		_ob(p + Vector3(0, 0.075, 0), Vector3(0.18, 0.1, 0.09), Vector3(0, turn, -0.25), CROW)
		_ob(p + fwd * 0.1 + Vector3(0, 0.05, 0), Vector3(0.07, 0.07, 0.07), Vector3(0, turn, 0), CROW)
		_ob(p - fwd * 0.12 + Vector3(0, 0.1, 0), Vector3(0.12, 0.02, 0.06), Vector3(0, turn, 0.4), CROW)
		for k in 3:
			var a := rng.randf() * TAU
			_ob(p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.25, 0.5) + Vector3(0, 0.045, 0), Vector3(0.11, 0.1, 0.11),
				Vector3(0, a, 0), WINDFALL[k % WINDFALL.size()])


const COPE := ["#77756e", "#6c6a63", "#7e7b72", "#706d65"]
const COURSE := ["#74726b", "#666460", "#7a776e", "#5e5c57"]
const PIER := "#686660"
const MOSS := ["#34422a", "#3a4a2c", "#2e3a26"]
const IVY := ["#2e4426", "#36502a", "#283c22"]
const BONE := "#e4dcc4"
const ANTLER := "#c8b898"
const WALL_TOP := 1.2
const COPE_SINK := 0.02
const PIER_H := 1.55
const BUTTRESS_EVERY := 3.4


func _crown_wall() -> void:
	var cw: Dictionary = mb.layout.data.get("crown_wall", {})
	var front := float(cw.z) - 0.1
	var back := float(cw.z) - 0.9
	var spans: Array = cw.get("spans", [])
	for i in spans.size():
		var x0 := float(spans[i][0])
		var x1 := float(spans[i][1])
		var gate_end := x1 if i == 0 else x0
		for e: float in [x0 + 0.35, x1 - 0.35]:
			_pier(e, front, back, absf(e - gate_end) < 0.5)
		var n := maxi(1, roundi((x1 - x0) / BUTTRESS_EVERY))
		var buttresses: Array = []
		for k in range(1, n):
			buttresses.append(x0 + (x1 - x0) * k / n)
		for x: float in buttresses:
			_buttress(x, front)
		_coping(x0 + 0.78, x1 - 0.78, front, back)
		_courses(x0 + 0.8, x1 - 0.8, front, buttresses)
		_ivy(x0 + 1.0, x1 - 1.0, front, buttresses)


func _pier(x: float, front: float, back: float, trophy: bool) -> void:
	var z := (front + back) / 2.0
	var depth := front - back + 0.24
	_ob(Vector3(x, PIER_H / 2.0, z), Vector3(0.8, PIER_H, depth), Vector3.ZERO, PIER)
	_ob(Vector3(x, PIER_H + 0.06, z), Vector3(0.96, 0.12, depth + 0.16), Vector3.ZERO, COPE[2])
	mb.box([x - 0.4, back - 0.12, x + 0.4, front + 0.12], PIER_H + 0.12, "stone")
	var top := PIER_H + 0.12
	if not trophy:
		_ob(Vector3(x, top + 0.13, z), Vector3(0.28, 0.28, 0.28), Vector3(0.62, 0.785, 0.0), COPE[0])
		return
	_ob(Vector3(x, top + 0.055, z + 0.05), Vector3(0.16, 0.12, 0.34), Vector3(0.12, 0.2, 0), BONE)
	_ob(Vector3(x, top + 0.03, z + 0.25), Vector3(0.1, 0.07, 0.14), Vector3(0.12, 0.2, 0), "#d4ccb2")
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(x + s * 0.06, top + 0.1, z - 0.06)
		var tip := foot + Vector3(s * 0.28, 0.36, -0.12)
		_strut(foot, tip, 0.035, ANTLER)
		for t: float in [0.45, 0.8]:
			var at := foot.lerp(tip, t)
			_strut(at, at + Vector3(s * 0.04, 0.14, 0.1), 0.025, ANTLER)


func _strut(a: Vector3, b: Vector3, w: float, col: String) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length() < 0.01 else side.normalized()
	_ob((a + b) / 2.0, Vector3(w, a.distance_to(b) + w, w), Basis(side, dir, side.cross(dir)).get_euler(), col)


func _buttress(x: float, front: float) -> void:
	_ob(Vector3(x, 0.52, front + 0.13), Vector3(0.5, 1.04, 0.36), Vector3.ZERO, PIER)
	_ob(Vector3(x, 1.1, front + 0.07), Vector3(0.44, 0.16, 0.24), Vector3.ZERO, COPE[1])
	mb.box([x - 0.25, front, x + 0.25, front + 0.31], 1.2, "stone")


func _coping(x0: float, x1: float, front: float, back: float) -> void:
	var z := (front + back) / 2.0
	var x := x0
	while x < x1 - 0.2:
		var len_ := minf(rng.randf_range(0.45, 0.8), x1 - x)
		var mid := x + len_ / 2.0
		x += len_ + 0.04
		if rng.randf() < 0.08:
			var p := Vector2(mid + rng.randf_range(-0.3, 0.3), front + rng.randf_range(0.55, 1.2))
			if not mb._in_trail(p, 0.5):
				_ob(Vector3(p.x, 0.07, p.y), Vector3(len_, 0.14, 0.7), Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.6, 0.6), 0.06), COPE[rng.randi() % COPE.size()])
			continue
		var h := rng.randf_range(0.12, 0.17)
		var y := WALL_TOP - COPE_SINK + h / 2.0
		_ob(Vector3(mid, y, z), Vector3(len_, h, front - back + 0.15), Vector3(0, 0, rng.randf_range(-0.03, 0.03)), COPE[rng.randi() % COPE.size()])
		if rng.randf() < 0.3:
			_ob(Vector3(mid + rng.randf_range(-0.08, 0.08), y + h / 2.0 + 0.01, z + rng.randf_range(-0.15, 0.15)), Vector3(len_ * 0.45, 0.025, 0.35),
				Vector3(0, rng.randf_range(-0.5, 0.5), 0), MOSS[rng.randi() % MOSS.size()])


func _clear_of(x: float, half: float, posts: Array, pad: float) -> bool:
	for b: float in posts:
		if absf(x - b) < half + pad:
			return false
	return true


func _courses(x0: float, x1: float, front: float, buttresses: Array) -> void:
	var x := x0
	while x < x1 - 0.3:
		var len_ := minf(rng.randf_range(0.6, 1.1), x1 - x)
		_ob(Vector3(x + len_ / 2.0, 0.065, front + 0.03), Vector3(len_, 0.15, 0.2), Vector3.ZERO, COURSE[3])
		x += len_ + 0.03
	for y: float in [0.36, 0.62, 0.9]:
		x = x0 + rng.randf_range(0.0, 0.3)
		while x < x1 - 0.3:
			var len_ := rng.randf_range(0.35, 0.65)
			var mid := x + len_ / 2.0
			x += len_ + 0.05
			if rng.randf() > 0.45 or not _clear_of(mid, len_ / 2.0, buttresses, 0.3):
				continue
			var out := rng.randf_range(0.03, 0.05)
			_ob(Vector3(mid, y + rng.randf_range(-0.02, 0.02), front + out - 0.05), Vector3(len_, rng.randf_range(0.17, 0.21), 0.1), Vector3.ZERO,
				COURSE[rng.randi() % COURSE.size()])


func _ivy(x0: float, x1: float, front: float, buttresses: Array) -> void:
	for k in 4:
		var x := rng.randf_range(x0, x1)
		if not _clear_of(x, 0.2, buttresses, 0.35):
			continue
		var len_ := rng.randf_range(0.5, 1.0)
		var w := rng.randf_range(0.22, 0.35)
		_ob(Vector3(x, WALL_TOP - len_ / 2.0 + 0.02, front + 0.075), Vector3(w, len_, 0.02), Vector3(0, 0, rng.randf_range(-0.08, 0.08)), IVY[k % IVY.size()])
		for j in 4:
			_ob(Vector3(x + rng.randf_range(-w, w) * 0.6, WALL_TOP - rng.randf_range(0.05, len_), front + 0.1), Vector3(0.12, 0.1, 0.05),
				Vector3(0, rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), IVY[(k + j) % IVY.size()])
