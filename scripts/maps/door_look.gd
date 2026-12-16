class_name DoorLook

const THICK := 0.08
const GAP := 0.012
const CLEAR := 0.03
const IRON := "#26272b"
const IRON_LIT := "#3c3d42"
const HANDLE_Y := 1.05
const STRAW := ["#b89a4e", "#a88a42", "#c4a85c"]
const THORN := ["#2c4a22", "#38592a", "#23401c", "#46682f", "#31521f"]
const CANE := ["#4a3426", "#5a3a2c", "#3e3a22"]
const BERRY := "#4a1c30"

const MAKES := {
	"tavern": { "leaves": 2, "wood": ["#8a5a30", "#7e5029", "#946338"], "trim": "#5c3a1e", "brace": "panel", "straps": 2, "panes": "#d8a450" },
	"wake": { "leaves": 2, "wood": ["#3a2e28", "#332823", "#41342d"], "trim": "#211a17", "brace": "panel", "straps": 2, "cross": IRON_LIT },
	"mill": { "leaves": 2, "wood": ["#9a8460", "#8c7753", "#a5906c"], "trim": "#6a5638", "brace": "z", "straps": 2 },
	"barn": { "leaves": 2, "wood": ["#7a4a36", "#6e4230", "#85543e"], "trim": "#b09a74", "brace": "x", "straps": 2 },
	"chapel": { "leaves": 2, "wood": ["#5e432c", "#543b26", "#684b32"], "trim": "#3c2a1b", "brace": "ledge", "straps": 3, "studs": true, "cross": "#a8873e" },
	"smithy": { "leaves": 2, "wood": ["#54402e", "#4a3827", "#5e4935"], "trim": "#34271b", "brace": "ledge", "straps": 4, "studs": true },
	"crypt": { "leaves": 2, "wood": ["#4e5044", "#45473c", "#57594c"], "trim": "#33352c", "brace": "ledge", "straps": 3, "bars": true },
	"plank": { "leaves": 1, "wood": ["#76583a", "#6a4e32", "#806243"], "trim": "#4c3622", "brace": "z", "straps": 2 },
	"shed": { "leaves": 1, "wood": ["#5e5a3e", "#545036", "#686446"], "trim": "#3e3a26", "brace": "z", "straps": 2 },
	"palisade": { "leaves": 2, "wood": ["#6e5236", "#62482e", "#7a5c3e"], "trim": "#46321f", "brace": "x", "straps": 2, "thick": 0.16, "points": 0.28, "plank": 0.25,
		"posts": true },
	"orchard": { "leaves": 2, "wood": ["#8a7a5c", "#7e6e50", "#968668"], "trim": "#6a5a40", "brace": "bars", "straps": 2, "posts": true },
}


static func part(at: Vector3, size: Vector3, color: String, tilt := 0.0) -> Dictionary:
	return { "at": at, "size": size, "rot": Vector3(0, 0, tilt), "color": color }


static func leaf(make: Dictionary, w: float, h: float) -> Array:
	var parts := []
	var t: float = make.get("thick", THICK)
	var wood: Array = make.wood
	var trim: String = make.trim
	if make.brace == "bars":
		_five_bars(parts, make, w, h, t)
		return parts
	var n := maxi(3, roundi(w / float(make.get("plank", 0.2))))
	var pw := w / n
	parts.append(part(Vector3(w / 2.0, h / 2.0, 0), Vector3(w - 0.02, h - 0.04, t * 0.5), trim))
	for k in n:
		var top := h + float(make.get("points", 0.0)) * (0.4 + 0.6 * float(k % 2))
		parts.append(part(Vector3((k + 0.5) * pw, (top + CLEAR) / 2.0, 0), Vector3(pw - GAP, top - CLEAR, t), wood[k % wood.size()]))
	for face: float in [-1.0, 1.0]:
		_face(parts, make, w, h, t, face)
	return parts


static func _face(parts: Array, make: Dictionary, w: float, h: float, t: float, face: float) -> void:
	var trim: String = make.trim
	var z := face * (t / 2.0 + 0.018)
	var low := 0.26
	var high := h - 0.26
	for y: float in [low, high]:
		parts.append(part(Vector3(w / 2.0, y, z), Vector3(w - 0.05, 0.15, 0.036), trim))
	var rise := high - low - 0.15
	var run := w - 0.2
	match String(make.brace):
		"z":
			parts.append(part(Vector3(w / 2.0, (low + high) / 2.0, z), Vector3(Vector2(run, rise).length(), 0.13, 0.03), trim, atan2(rise, run)))
		"x":
			for lean: float in [-1.0, 1.0]:
				parts.append(part(Vector3(w / 2.0, (low + high) / 2.0, z + face * 0.004 * lean), Vector3(Vector2(run, rise).length(), 0.13, 0.03), trim, lean * atan2(rise, run)))
		"panel":
			for x: float in [0.08, w - 0.08]:
				parts.append(part(Vector3(x, (low + high) / 2.0, z), Vector3(0.11, rise, 0.034), trim))
			parts.append(part(Vector3(w / 2.0, h * 0.5, z), Vector3(w - 0.28, 0.13, 0.034), trim))
	var proud := face * (t / 2.0 + 0.05)
	var straps := int(make.straps)
	for k in straps:
		var y := lerpf(low, high, float(k) / (straps - 1))
		parts.append(part(Vector3(w * 0.4, y, proud), Vector3(w * 0.8 - 0.02, 0.06, 0.03), IRON))
		for s in 3:
			parts.append(part(Vector3(w * (0.12 + 0.28 * s), y, proud + face * 0.02), Vector3(0.04, 0.04, 0.025), IRON_LIT))
	if make.get("studs", false):
		for row in 3:
			for col in 4:
				parts.append(part(Vector3(w * (0.14 + 0.24 * col), lerpf(low, high, (row + 0.5) / 3.0), face * (t / 2.0 + 0.015)), Vector3(0.05, 0.05, 0.03), IRON_LIT))
	if make.get("bars", false):
		for col in 4:
			parts.append(part(Vector3(w * (0.16 + 0.22 * col), h / 2.0, proud), Vector3(0.04, h - 0.3, 0.022), IRON))
	if make.has("panes"):
		for col in 2:
			parts.append(part(Vector3(w / 2.0 + (col - 0.5) * 0.3, h * 0.69, face * (t / 2.0 + 0.012)), Vector3(0.25, 0.42, 0.02), String(make.panes)))
		parts.append(part(Vector3(w / 2.0, h * 0.69, z), Vector3(0.6, 0.035, 0.03), trim))
	if make.has("cross"):
		var at := Vector3(w / 2.0, h * 0.7, face * (t / 2.0 + 0.03))
		parts.append(part(at, Vector3(0.055, 0.46, 0.04), String(make.cross)))
		parts.append(part(at + Vector3(0, 0.08, face * 0.003), Vector3(0.28, 0.055, 0.04), String(make.cross)))
	var grip := Vector3(w - 0.17, HANDLE_Y, proud)
	parts.append(part(grip + Vector3(0, 0.05, 0), Vector3(0.11, 0.2, 0.024), IRON))
	for side: float in [-1.0, 1.0]:
		parts.append(part(grip + Vector3(side * 0.06, -0.08, face * 0.035), Vector3(0.022, 0.15, 0.022), IRON_LIT))
	parts.append(part(grip + Vector3(0, -0.15, face * 0.035), Vector3(0.14, 0.024, 0.024), IRON_LIT))


static func _five_bars(parts: Array, make: Dictionary, w: float, h: float, t: float) -> void:
	var wood: Array = make.wood
	var top := minf(h, 1.35)
	for k in 5:
		parts.append(part(Vector3(w / 2.0, 0.22 + k * (top - 0.3) / 4.0, 0), Vector3(w - 0.04, 0.12, t * 0.6), wood[k % wood.size()]))
	for x: float in [0.07, w - 0.07]:
		parts.append(part(Vector3(x, top / 2.0 + 0.06, 0), Vector3(0.13, top + 0.06, t + 0.03), String(make.trim)))
	for face: float in [-1.0, 1.0]:
		parts.append(part(Vector3(w / 2.0, top / 2.0 + 0.04, face * (t / 2.0)), Vector3(Vector2(w - 0.2, top - 0.4).length(), 0.1, 0.03), String(make.trim), atan2(top - 0.4, w - 0.2)))
		for y: float in [0.22, top - 0.08]:
			parts.append(part(Vector3(0.35, y, face * (t / 2.0 + 0.03)), Vector3(0.66, 0.05, 0.025), IRON))


static func posts(w: float, h: float, color: String) -> Array:
	var parts := []
	for side: float in [-1.0, 1.0]:
		parts.append(part(Vector3(side * (w / 2.0 + 0.12), h / 2.0 + 0.1, 0), Vector3(0.3, h + 0.2, 0.32), color))
		parts.append(part(Vector3(side * (w / 2.0 + 0.12), h + 0.24, 0), Vector3(0.38, 0.1, 0.4), color))
	return parts


static func cartwheel(at: Vector3, r: float) -> Array:
	var parts := []
	for k in 12:
		var a := TAU * k / 12.0
		parts.append(part(at + Vector3(cos(a), sin(a), 0) * r, Vector3(0.11, TAU * r / 12.0 + 0.03, 0.09), "#5a4028", a))
	for k in 4:
		parts.append(part(at + Vector3(0, 0, 0.003 * k), Vector3(0.06, r * 2.0 - 0.06, 0.05), "#6e5236", PI * k / 4.0))
	parts.append(part(at, Vector3(0.2, 0.2, 0.18), "#3e2c1c"))
	return parts


static func nailed_across(w: float, h: float, rng: RandomNumberGenerator) -> Array:
	var chunks := []
	var boards := [[0.55, 0.1, 0.46], [1.0, -0.14, 0.53], [1.5, 0.2, 0.6], [1.95, -0.08, 0.67]]
	for b: Array in boards:
		for face: float in [-1.0, 1.0]:
			for half: float in [-1.0, 1.0]:
				var l := w * 0.42
				var tilt := float(b[1]) * face
				var out := Vector3(cos(tilt), sin(tilt), 0) * l * 0.5 * half
				chunks.append(chunk(Vector3(0, minf(float(b[0]), h - 0.2), face * (float(b[2]) - 0.28)) + out, Vector3(l, 0.2, 0.05), ["#8a6a44", "#7a5c3a", "#94744e"][chunks.size() % 3], tilt,
					Vector3(half * rng.randf_range(1.6, 2.8), rng.randf_range(1.2, 3.0), rng.randf_range(0.6, 2.4)), PI / 2.0, rng))
	return chunks


static func hay_bale(at: Vector3, rng: RandomNumberGenerator) -> Array:
	var chunks := []
	for k in 4:
		chunks.append(chunk(at + Vector3(rng.randf_range(-0.03, 0.03), 0.075 + k * 0.15, 0), Vector3(0.95, 0.145, 0.5), STRAW[k % 3], 0.0,
			Vector3(signf(at.x) * rng.randf_range(0.5, 1.9), rng.randf_range(0.4, 2.0), rng.randf_range(0.2, 1.4)), 0.0, rng))
	return chunks


static func chunk(at: Vector3, size: Vector3, color: String, tilt: float, fling: Vector3, lay: float, rng: RandomNumberGenerator) -> Dictionary:
	return { "p": at, "size": size, "c": color, "rot": Vector3(0, 0, tilt), "side": fling.x, "up": fling.y, "v": fling.z, "lay": lay,
		"ax": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), "spin": rng.randf_range(2.0, 6.0) }


static func thicket(w: float, deep: float, rng: RandomNumberGenerator) -> Array:
	var clumps := []
	var across := 9
	for k in across:
		for row in 3:
			var s := ((k + 0.5) / across - 0.5) * (w - 0.3)
			var n := (row - 1) * deep * 0.34
			var r := rng.randf_range(0.5, 0.72) * (1.0 if row == 1 else 0.82)
			clumps.append({ "at": Vector3(s + rng.randf_range(-0.1, 0.1), 0, n), "parts": _bush(r, 1.95 if row == 1 else 1.35, rng), "turn": rng.randf() * TAU,
				"to": Vector3(signf(s + 0.001) * (w / 2.0 + rng.randf_range(0.0, 0.5)), 0, n * 1.3 + rng.randf_range(-0.2, 0.2)), "lag": (1.0 - absf(s) / (w / 2.0)) * 0.35 })
	return clumps


static func _bush(r: float, h: float, rng: RandomNumberGenerator) -> Array:
	var parts := []
	for k in 16:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.12, h - 0.25)
		var out := r * rng.randf_range(0.15, 0.75) * (1.0 - 0.45 * y / h)
		var sz := rng.randf_range(0.2, 0.42)
		parts.append({ "at": Vector3(cos(a) * out, y, sin(a) * out), "size": Vector3(sz, sz * 0.6, sz * 0.85),
			"rot": Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)), "color": THORN[k % THORN.size()] })
	for k in 5:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var top := rng.randf_range(0.75, 1.1) * h
		var was := dir * 0.05
		for bend in 4:
			var u := (bend + 1) / 4.0
			var now := dir * r * 1.25 * u + Vector3(0, sin(u * PI * 0.72) * top, 0)
			var along := now - was
			var basis := Basis(Quaternion(Vector3.UP, along.normalized()))
			parts.append({ "at": (was + now) / 2.0, "size": Vector3(0.035, along.length() + 0.02, 0.035), "rot": basis.get_euler(), "color": CANE[k % CANE.size()] })
			if bend > 0:
				parts.append({ "at": now, "size": Vector3(0.16, 0.05, 0.13), "rot": Vector3(0.4, a + bend, 0.3), "color": THORN[(k + bend) % THORN.size()] })
			was = now
		if k < 2:
			parts.append({ "at": was + Vector3(0, 0.05, 0), "size": Vector3.ONE * 0.07, "rot": Vector3.ZERO, "color": BERRY })
	return parts


static func mesh(parts: Array, parent: Node3D) -> MeshInstance3D:
	var shapes := Shapes.new()
	var st := Shapes.begin()
	for p: Dictionary in parts:
		shapes.ob(st, p.at, p.size, p.rot, String(p.color))
	var mi := shapes.mesh(st, Grey.mat("#ffffff", "", true), parent)
	shapes.free_root()
	return mi
