class_name HunterLook
extends RefCounted

const SIDES := 8
const FLATS := TAU / SIDES
const PATCH := 0.16
const SPLIT := 0.07

const CLOTH := Color("#374935")
const LINING := Color("#262c1f")
const LEATHER := Color("#5e4029")
const DARK := Color("#452e1e")
const STRAP := Color("#6e4c30")
const SLEEVE := Color("#86694a")
const BOOT := Color("#4e3423")
const BRASS := Color("#a3895a")
const SKIN := Color("#c98e5e")
const BEARD := Color("#b4b5b4")
const HAIR := Color("#8c8d8e")
const WOOD := Color("#6b4527")
const EYE := Color("#17120e")
const EYE_WHITE := Color("#e6ddcc")
const FLETCH := Color("#c9cbcd")

const PARTS := ["torso", "head", "armUL", "armLL", "armUR", "armLR", "legUL", "legLL", "legUR", "legLR"]
const KEPT := ["slung", "bow", "machete"]
const SOLE := -0.46

const CHEST := [
	[-0.1, 0.185, 0.135], [0.02, 0.205, 0.145], [0.14, 0.2, 0.14], [0.27, 0.235, 0.155], [0.4, 0.262, 0.165],
	[0.51, 0.25, 0.15], [0.58, 0.17, 0.12], [0.66, 0.1, 0.1],
]
const SKULL := [[0.0, 0.085, 0.09, 0.0, 0.0], [0.07, 0.1, 0.105, 0.0, 0.01], [0.15, 0.122, 0.122, 0.0, 0.005], [0.24, 0.126, 0.122, 0.0, 0.0], [0.31, 0.1, 0.1, 0.0, -0.01]]
const WHISKERS := [[-0.17, 0.018, 0.014, 0.0, 0.135], [-0.12, 0.06, 0.04, 0.0, 0.13], [-0.05, 0.1, 0.066, 0.0, 0.105], [0.03, 0.124, 0.076, 0.0, 0.085], [0.1, 0.131, 0.066, 0.0, 0.07]]
const UPPER_ARM := [[0.045, 0.035, 0.045], [0.01, 0.08, 0.085], [-0.06, 0.1, 0.1], [-0.13, 0.088, 0.09], [-0.24, 0.078, 0.08], [-0.34, 0.07, 0.074]]
const FOREARM := [[0.03, 0.066, 0.07], [-0.04, 0.074, 0.078], [-0.1, 0.07, 0.072]]
const BRACER := [[-0.08, 0.086, 0.088], [-0.11, 0.084, 0.086], [-0.2, 0.074, 0.076], [-0.25, 0.08, 0.082], [-0.27, 0.07, 0.072]]
const FIST := [[0.065, 0.04, 0.046], [0.045, 0.056, 0.062], [-0.03, 0.058, 0.066], [-0.062, 0.044, 0.05]]
const THIGH := [[0.06, 0.09, 0.1], [0.0, 0.108, 0.118], [-0.12, 0.106, 0.114], [-0.26, 0.09, 0.096], [-0.35, 0.084, 0.09]]
const KNEE := [[-0.31, 0.088, 0.094], [-0.35, 0.1, 0.112], [-0.43, 0.102, 0.114], [-0.48, 0.084, 0.09]]
const SHIN := [[0.02, 0.082, 0.086], [-0.12, 0.084, 0.09], [-0.26, 0.076, 0.082], [-0.37, 0.07, 0.078], [-0.43, 0.074, 0.084]]
const CUFF := [[-0.07, 0.094, 0.1], [-0.085, 0.112, 0.118], [-0.17, 0.106, 0.112], [-0.185, 0.09, 0.096]]
const ANKLE := [[-0.3, 0.084, 0.09], [-0.315, 0.09, 0.096], [-0.35, 0.09, 0.096], [-0.365, 0.08, 0.086]]
const FOOT := [[-0.1, 0.066, 0.05], [-0.07, 0.084, 0.07], [0.03, 0.086, 0.074], [0.11, 0.084, 0.052], [0.17, 0.072, 0.036], [0.195, 0.05, 0.024]]
const BELT := [[0.012, 0.212, 0.152], [0.022, 0.224, 0.164], [0.088, 0.222, 0.162], [0.098, 0.208, 0.15]]
const QUIVER := [[-0.28, 0.056, 0.056], [-0.26, 0.068, 0.068], [0.16, 0.084, 0.084], [0.17, 0.096, 0.096], [0.235, 0.098, 0.098], [0.24, 0.084, 0.084]]

const QUIVER_AT := Vector3(0.13, 0.43, -0.3)
const QUIVER_TILT := Vector3(0.1, 0.0, -0.36)
const SLUNG_BEHIND_THE_QUIVER := -0.42

const HOOD_ARCH := [Vector2(-0.78, -1.0), Vector2(-0.98, -0.42), Vector2(-1.0, 0.2), Vector2(-0.7, 0.74), Vector2(0.0, 1.0),
	Vector2(0.7, 0.74), Vector2(1.0, 0.2), Vector2(0.98, -0.42), Vector2(0.78, -1.0)]
const HOOD := [
	{ "z": 0.1, "lean": -0.005, "rx": 0.176, "ry": 0.268, "cy": 0.15 },
	{ "z": 0.035, "lean": 0.0, "rx": 0.205, "ry": 0.3, "cy": 0.135 },
	{ "z": -0.07, "lean": -0.01, "rx": 0.218, "ry": 0.3, "cy": 0.125 },
	{ "z": -0.16, "lean": -0.03, "rx": 0.175, "ry": 0.262, "cy": 0.105 },
	{ "z": -0.225, "lean": -0.04, "rx": 0.11, "ry": 0.19, "cy": 0.07 },
]
const HOOD_THICK := 0.91

const STAVE := { "bow": Vector3(0.0, 0.24, 0.66), "slung": Vector3(0.0, 0.62, -0.13) }
const STAVE_STEPS := 5
const STAVE_GRIP := 0.034
const STAVE_TIP := 0.02
const STAVE_FLARE := 0.31

var _mm := MapMeshes.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_mm._role = MapMeshes.ROLE_FLOOR


static func dress(model: Node3D) -> void:
	var look := HunterLook.new()
	for part: String in PARTS:
		look._dress_part(model, part)
	look._dress_bow(model.find_child("bow", true, false), "bow")
	look._dress_bow(model.find_child("slung", true, false), "slung")
	look._mm.root.free()


func _dress_part(model: Node3D, part: String) -> void:
	var body := model.find_child("M_" + part, true, false) as MeshInstance3D
	if body == null:
		return
	_rng.seed = hash(part)
	var fist: MeshInstance3D = null
	for c in body.get_children():
		if c is MeshInstance3D and part == "armLR":
			fist = c
		elif not KEPT.has(String(c.name)):
			c.free()
	if fist:
		_wear(fist, func(st: SurfaceTool) -> void: _fist(st, Transform3D()))
	_wear(body, func(st: SurfaceTool) -> void: _part(st, part, Transform3D(Basis(), -body.position)))


func _wear(mi: MeshInstance3D, build: Callable) -> void:
	var st := Shapes.begin()
	build.call(st)
	mi.mesh = st.commit()
	mi.material_override = Grey.mat("#ffffff", "", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _part(st: SurfaceTool, part: String, at: Transform3D) -> void:
	match part:
		"torso":
			_torso(st, at)
		"head":
			_head(st, at)
		"armUL", "armUR":
			_loft(st, UPPER_ARM.slice(0, 4), LEATHER, at)
			_loft(st, UPPER_ARM.slice(3), SLEEVE, at)
		"armLL", "armLR":
			_loft(st, FOREARM, SLEEVE, at)
			_loft(st, BRACER, LEATHER, at)
			if part == "armLL":
				_fist(st, at * Transform3D(Basis(), Vector3(0, -0.32, 0)))
		"legUL", "legUR":
			_loft(st, THIGH, LEATHER, at)
			_loft(st, KNEE, STRAP, at)
			_tassets(st, at, 1.0 if part == "legUL" else -1.0)
		"legLL", "legLR":
			_loft(st, SHIN, BOOT, at)
			_loft(st, CUFF, STRAP, at)
			_loft(st, ANKLE, DARK, at)
			_foot(st, at)


func _torso(st: SurfaceTool, at: Transform3D) -> void:
	_loft(st, CHEST, LEATHER, at)
	_loft(st, BELT, DARK, at)
	var front := 0.17
	_box(st, at, Vector3(0, 0.055, front), Vector3(0.1, 0.092, 0.02), Vector3.ZERO, BRASS)
	_box(st, at, Vector3(0, 0.055, front + 0.006), Vector3(0.058, 0.05, 0.02), Vector3.ZERO, DARK)
	_box(st, at, Vector3(0.012, 0.055, front + 0.012), Vector3(0.06, 0.014, 0.02), Vector3.ZERO, BRASS)
	for x: float in [-0.115, 0.105]:
		_box(st, at, Vector3(x, 0.055, 0.152), Vector3(0.03, 0.1, 0.03), Vector3(0, x * 4.0, 0), STRAP)
	_box(st, at, Vector3(0.212, 0.0, 0.1), Vector3(0.085, 0.14, 0.13), Vector3(0, 0.5, 0), LEATHER)
	_box(st, at, Vector3(0.216, 0.048, 0.102), Vector3(0.096, 0.055, 0.142), Vector3(0, 0.5, 0), STRAP)
	_box(st, at, Vector3(0.255, 0.012, 0.125), Vector3(0.02, 0.055, 0.026), Vector3(0, 0.5, 0), BRASS)
	_baldric(st, at)
	var quiver := at * Transform3D(Basis.from_euler(QUIVER_TILT), QUIVER_AT)
	_loft(st, QUIVER, LEATHER, quiver)
	_loft(st, [[0.236, 0.074, 0.074], [0.243, 0.074, 0.074]], LINING, quiver)
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		var foot := Vector3(cos(a) * 0.045, 0.3, sin(a) * 0.045)
		var lean := Vector3(sin(a) * 0.1, a, -cos(a) * 0.1)
		_box(st, quiver, foot, Vector3(0.014, 0.2, 0.014), lean, WOOD)
		_box(st, quiver, foot + Vector3(cos(a), 0, sin(a)) * 0.008 + Vector3(0, 0.075, 0), Vector3(0.056, 0.1, 0.008), lean, FLETCH)
		_box(st, quiver, foot + Vector3(cos(a), 0, sin(a)) * 0.008 + Vector3(0, 0.07, 0), Vector3(0.008, 0.09, 0.056), lean, FLETCH)


func _baldric(st: SurfaceTool, at: Transform3D) -> void:
	var steps := 9
	var rows: Array[PackedVector3Array] = []
	for k in steps + 1:
		var u := float(k) / steps
		var a := lerpf(0.95, -0.75, u)
		var y := lerpf(0.575, 0.11, u)
		var edge := PackedVector3Array()
		for s: Vector2 in [Vector2(0.034, 0.0), Vector2(0.034, 0.016), Vector2(-0.034, 0.016), Vector2(-0.034, 0.0)]:
			edge.append(at * _on_the_chest(y + s.x * 0.8, a + s.x * 1.9, s.y))
		rows.append(edge)
	_skin(st, rows, STRAP, false)
	var mid := _on_the_chest(0.37, 0.2, 0.022)
	_box(st, at, mid, Vector3(0.085, 0.085, 0.014), Vector3(-0.1, 0.1, 0.72), BRASS)
	_box(st, at, mid + Vector3(0, 0, 0.005), Vector3(0.048, 0.048, 0.014), Vector3(-0.1, 0.1, 0.72), DARK)


static func _on_the_chest(y: float, a: float, lift: float) -> Vector3:
	var k := 0
	while k < CHEST.size() - 2 and float(CHEST[k + 1][0]) < y:
		k += 1
	var u := inverse_lerp(float(CHEST[k][0]), float(CHEST[k + 1][0]), y)
	var rx := lerpf(float(CHEST[k][1]), float(CHEST[k + 1][1]), u)
	var rz := lerpf(float(CHEST[k][2]), float(CHEST[k + 1][2]), u)
	var out := 1.0 / cos(wrapf(a, -FLATS / 2.0, FLATS / 2.0))
	return Vector3(sin(a) * (rx * out + lift), y, cos(a) * (rz * out + lift))


func _tassets(st: SurfaceTool, at: Transform3D, side: float) -> void:
	for p: Array in [[0.12, 0.13, 0.08, 0.0], [0.65, 0.125, 0.085, -0.02], [1.35, 0.12, 0.09, -0.035], [2.5, 0.126, 0.085, -0.02]]:
		var a: float = float(p[0]) * side
		var hang := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.16)
		_box(st, at, Vector3(sin(a) * float(p[1]), -0.045 + float(p[3]) * 0.5, cos(a) * float(p[1])),
			Vector3(0.094, 0.2 + float(p[3]), 0.02), hang.get_euler(), STRAP if int(float(p[0]) * 10.0) % 2 == 0 else LEATHER)


func _foot(st: SurfaceTool, at: Transform3D) -> void:
	var rows: Array[PackedVector3Array] = []
	for f: Array in FOOT:
		var row := PackedVector3Array()
		for q in _octagon(float(f[1]), float(f[2])):
			row.append(at * Vector3(q.x, SOLE + float(f[2]) + q.y, float(f[0])))
		rows.append(row)
	_skin(st, rows, BOOT)


func _fist(st: SurfaceTool, at: Transform3D) -> void:
	_loft(st, FIST, SLEEVE, at)
	for y: float in [0.028, -0.004, -0.034]:
		_box(st, at, Vector3(0, y, 0.052), Vector3(0.09, 0.026, 0.034), Vector3.ZERO, SLEEVE)


func _head(st: SurfaceTool, at: Transform3D) -> void:
	_loft(st, SKULL, SKIN, at)
	for side: float in [-1.0, 1.0]:
		_box(st, at, Vector3(0.052 * side, 0.186, 0.122), Vector3(0.05, 0.026, 0.016), Vector3(0, 0.3 * side, 0), EYE_WHITE)
		_box(st, at, Vector3(0.046 * side, 0.186, 0.128), Vector3(0.026, 0.028, 0.014), Vector3(0, 0.2 * side, 0), EYE)
		_box(st, at, Vector3(0.055 * side, 0.216, 0.126), Vector3(0.082, 0.026, 0.034), Vector3(0, 0.3 * side, 0.28 * side), HAIR)
		_box(st, at, Vector3(0.042 * side, 0.088, 0.142), Vector3(0.088, 0.036, 0.036), Vector3(0, 0.3 * side, -0.34 * side), BEARD)
		_box(st, at, Vector3(0.122 * side, 0.19, 0.04), Vector3(0.03, 0.15, 0.1), Vector3(0, 0, 0.08 * side), HAIR)
		_box(st, at, Vector3(0.05 * side, 0.284, 0.104), Vector3(0.1, 0.05, 0.06), Vector3(0.5, 0.3 * side, -0.2 * side), HAIR)
	_loft(st, [[0.11, 0.026, 0.03, 0.0, 0.13], [0.135, 0.024, 0.034, 0.0, 0.136], [0.2, 0.013, 0.016, 0.0, 0.122]], SKIN.lightened(0.06), at)
	_loft(st, WHISKERS, BEARD, at)
	_hood(st, at)


func _hood(st: SurfaceTool, at: Transform3D) -> void:
	var outer: Array[PackedVector3Array] = []
	var inner: Array[PackedVector3Array] = []
	for h: Dictionary in HOOD:
		outer.append(_arch(at, h, 1.0))
		inner.append(_arch(at, h, HOOD_THICK))
	var core := at * Vector3(0, 0.14, -0.04)
	for k in outer.size() - 1:
		for i in HOOD_ARCH.size() - 1:
			_patch(st, outer[k][i], outer[k][i + 1], outer[k + 1][i + 1], outer[k + 1][i], core, CLOTH)
	for k in inner.size() - 1:
		for i in HOOD_ARCH.size() - 1:
			var c := (inner[k][i] + inner[k + 1][i + 1]) / 2.0
			_patch(st, inner[k][i], inner[k][i + 1], inner[k + 1][i + 1], inner[k + 1][i], c * 2.0 - core, LINING)
	for i in HOOD_ARCH.size() - 1:
		_patch(st, outer[0][i], outer[0][i + 1], inner[0][i + 1], inner[0][i], (outer[0][i] + outer[0][i + 1]) / 2.0 - at.basis.z, CLOTH.lightened(0.08))
	var nape := at * Vector3(0, 0.06, -0.25)
	for i in HOOD_ARCH.size():
		_facet(st, outer[-1][i], outer[-1][(i + 1) % HOOD_ARCH.size()], nape, core, _tint(CLOTH, PATCH))


static func _arch(at: Transform3D, h: Dictionary, k: float) -> PackedVector3Array:
	var row := PackedVector3Array()
	for q: Vector2 in HOOD_ARCH:
		row.append(at * Vector3(q.x * float(h.rx) * k, float(h.cy) + q.y * float(h.ry) * k, float(h.z) + float(h.lean) * q.y))
	return row


func _dress_bow(bow: Node3D, kind: String) -> void:
	if bow == null:
		return
	_rng.seed = hash(kind)
	var stave: MeshInstance3D = null
	for c in bow.get_children():
		if c is MeshInstance3D and c.name != "nocked":
			if stave == null:
				stave = c
			else:
				c.free()
	_wear(stave, func(st: SurfaceTool) -> void: _stave(st, STAVE[kind], kind == "bow"))
	if kind == "slung":
		bow.position.z = SLUNG_BEHIND_THE_QUIVER


func _stave(st: SurfaceTool, tip: Vector3, held: bool) -> void:
	var along := Vector3.BACK if held else Vector3.UP
	var curl := Vector3.UP if held else Vector3.BACK
	var reach := tip.dot(along)
	var bend := tip.dot(curl)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for k in STAVE_STEPS + 1:
			var t := float(k) / STAVE_STEPS
			var mid := along * reach * t * side + curl * bend * t * t
			var ahead := (along * reach * side + curl * bend * 2.0 * t).normalized()
			var r := lerpf(STAVE_GRIP, STAVE_TIP, t) * (1.25 if k == 2 else 1.0)
			rows.append(_square(mid, ahead, r))
		_skin(st, rows, WOOD)
		var end := along * reach * side + curl * bend
		var out := (along * reach * side + curl * bend * 2.0).normalized()
		_skin(st, [_square(end - out * 0.03, out, 0.028), _square(end + out * 0.02, out, 0.036), _square(end + out * 0.045, out, 0.026)], DARK)
	_skin(st, [_square(-along * 0.085, along, 0.04), _square(along * 0.085, along, 0.04)], DARK)


static func _square(mid: Vector3, ahead: Vector3, r: float) -> PackedVector3Array:
	var across := Vector3.RIGHT
	var up := ahead.cross(across).normalized()
	return PackedVector3Array([mid + (across * 0.85 + up) * r, mid + (across * 0.85 - up) * r, mid - (across * 0.85 + up) * r, mid + (up - across * 0.85) * r])


static func _octagon(rx: float, ry: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in SIDES:
		var a := FLATS * (i + 0.5)
		out.append(Vector2(cos(a) * rx, sin(a) * ry) / cos(FLATS / 2.0))
	return out


func _loft(st: SurfaceTool, rings: Array, col: Color, at: Transform3D) -> void:
	var rows: Array[PackedVector3Array] = []
	for r: Array in rings:
		var mid := Vector3(float(r[3]), float(r[0]), float(r[4])) if r.size() > 3 else Vector3(0, float(r[0]), 0)
		var row := PackedVector3Array()
		for q in _octagon(float(r[1]), float(r[2])):
			row.append(at * (mid + Vector3(q.x, 0, q.y)))
		rows.append(row)
	_skin(st, rows, col)


func _skin(st: SurfaceTool, rows: Array[PackedVector3Array], col: Color, capped := true) -> void:
	for k in rows.size() - 1:
		var core := (_centre(rows[k]) + _centre(rows[k + 1])) / 2.0
		var n := rows[k].size()
		for i in n:
			var j := (i + 1) % n
			_patch(st, rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i], core, col)
	if not capped:
		return
	for e: Array in [[rows[0], rows[1]], [rows[-1], rows[-2]]]:
		var rim: PackedVector3Array = e[0]
		var c := _centre(rim)
		var tone := _tint(col, PATCH)
		for i in rim.size():
			_facet(st, rim[i], rim[(i + 1) % rim.size()], c, _centre(e[1]), tone)


func _patch(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, core: Vector3, col: Color) -> void:
	var tone := _tint(col, PATCH)
	if _rng.randf() < 0.5:
		_facet(st, a, b, c, core, _tint(tone, SPLIT))
		_facet(st, a, c, d, core, _tint(tone, SPLIT))
	else:
		_facet(st, a, b, d, core, _tint(tone, SPLIT))
		_facet(st, b, c, d, core, _tint(tone, SPLIT))


func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, core: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-14:
		_mm._tri_toward(st, n if n.dot((a + b + c) / 3.0 - core) > 0.0 else -n, col, a, b, c)


func _box(st: SurfaceTool, at: Transform3D, mid: Vector3, size: Vector3, rot: Vector3, col: Color) -> void:
	var own := at * Transform3D(Basis.from_euler(rot), mid)
	var rows: Array[PackedVector3Array] = []
	for y: float in [-0.5, 0.5]:
		var row := PackedVector3Array()
		for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			row.append(own * (Vector3(q.x, y, q.y) * size))
		rows.append(row)
	_skin(st, rows, col)


static func _centre(row: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for v in row:
		sum += v
	return sum / row.size()


func _tint(col: Color, k: float) -> Color:
	var d := _rng.randf_range(-k, k)
	return col.lightened(d * 0.6) if d > 0.0 else col.darkened(-d)
