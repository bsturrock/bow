class_name Cape
extends MeshInstance3D

const COLS := 11
const ROWS := 9
const PINNED_ROWS := 3
const STEP := 1.0 / 120.0
const STEPS_MAX := 5
const PASSES := 2
const SETTLE_T := 1.2
const GRAVITY := 11.5
const DRAG_FACE := 1.5
const DRAG_SKIM := 0.5
const DAMP := 1.7
const SPEED_MAX := 10.0
const JUMP := 1.2
const SHEAR := 0.35
const BEND := 0.12
const STRETCH := 1.03
const RIPPLE := 0.5
const RIPPLE_RATE := 8.5
const BREEZE := Vector3(0.28, 0.0, 0.12)
const OFF_THE_FLOOR := 0.025
const UNDER_QUIVER_Y := 0.2
const UNDER_QUIVER := 0.205
const UNDER_QUIVER_ROWS := 5
const COMES_ROUND := 12.0
const LAGS_AT_MOST := 1.0
const AHEAD := 0.1
const HANGS := 0.3
const HELD_BACK := 0.5
const UPRIGHT := 0.5
const SHAPE := [
	{ "y": 0.665, "rx": 0.13, "rz": 0.125, "arc": 2.85 },
	{ "y": 0.71, "rx": 0.34, "rz": 0.185, "arc": 2.5 },
	{ "y": 0.58, "rx": 0.47, "rz": 0.215, "arc": 2.0 },
	{ "y": 0.36, "rx": 0.48, "rz": 0.245, "arc": 1.65 },
	{ "y": 0.18, "rx": 0.49, "rz": 0.28, "arc": 1.45 },
	{ "y": 0.0, "rx": 0.53, "rz": 0.32, "arc": 1.42 },
	{ "y": -0.19, "rx": 0.57, "rz": 0.36, "arc": 1.4 },
	{ "y": -0.39, "rx": 0.61, "rz": 0.4, "arc": 1.38 },
	{ "y": -0.6, "rx": 0.65, "rz": 0.44, "arc": 1.36 },
]
const FRONT_DROOP := 0.09
const HEM := [0.0, 0.07, -0.05, 0.05, -0.08, 0.02, -0.06, 0.08, -0.03, 0.06, 0.0]
const BODY := [
	{ "part": "torso", "from": Vector3(0.1, 0.0, 0.0), "to": Vector3(0.1, 0.46, 0.0), "r": 0.185, "rows": [2, 7] },
	{ "part": "torso", "from": Vector3(-0.1, 0.0, 0.0), "to": Vector3(-0.1, 0.46, 0.0), "r": 0.185, "rows": [2, 7] },
	{ "part": "armUL", "from": Vector3.ZERO, "to": Vector3(0, -0.32, 0), "r": 0.115, "rows": [2, 5] },
	{ "part": "armUR", "from": Vector3.ZERO, "to": Vector3(0, -0.32, 0), "r": 0.115, "rows": [2, 5] },
	{ "part": "armLL", "from": Vector3.ZERO, "to": Vector3(0, -0.3, 0), "r": 0.1, "rows": [3, 7] },
	{ "part": "armLR", "from": Vector3.ZERO, "to": Vector3(0, -0.3, 0), "r": 0.1, "rows": [3, 7] },
	{ "part": "legUL", "from": Vector3.ZERO, "to": Vector3(0, -0.42, 0), "r": 0.155, "rows": [4, 9] },
	{ "part": "legUR", "from": Vector3.ZERO, "to": Vector3(0, -0.42, 0), "r": 0.155, "rows": [4, 9] },
	{ "part": "legLL", "from": Vector3.ZERO, "to": Vector3(0, -0.4, 0), "r": 0.13, "rows": [6, 9] },
	{ "part": "legLR", "from": Vector3.ZERO, "to": Vector3(0, -0.4, 0), "r": 0.13, "rows": [6, 9] },
]

var _torso: Node3D
var _limbs: Array[Node3D] = []
var _rest := PackedVector3Array()
var _at := PackedVector3Array()
var _v := PackedVector3Array()
var _link_a := PackedInt32Array()
var _link_b := PackedInt32Array()
var _link_l := PackedFloat32Array()
var _link_k := PackedFloat32Array()
var _drop := PackedFloat32Array()
var _corners := PackedInt32Array()
var _root := Vector3.INF
var _pins := PackedVector3Array()
var _owed := 0.0
var _since_step := Vector3.ZERO
var _t := 0.0
var _yaw := 0.0


func setup(parts: Dictionary) -> Cape:
	name = "cape"
	top_level = true
	_torso = parts.torso
	for b: Dictionary in BODY:
		_limbs.append(parts[b.part])
	_cut_the_cloth()
	_weave()
	_sew()
	return self


func points() -> PackedVector3Array:
	var out := _at.duplicate()
	for i in range(PINNED_ROWS * COLS, out.size()):
		out[i] += _since_step
	return out


func hem() -> Vector3:
	var sum := Vector3.ZERO
	for c in COLS:
		sum += _at[(ROWS - 1) * COLS + c]
	return sum / COLS + _since_step


func _cut_the_cloth() -> void:
	for r in ROWS:
		var s: Dictionary = SHAPE[r]
		for c in COLS:
			var a := lerpf(-float(s.arc), float(s.arc), float(c) / (COLS - 1))
			var y := float(s.y) + (float(HEM[c]) if r == ROWS - 1 else 0.0) - FRONT_DROOP * maxf(0.0, -cos(a))
			_rest.append(Vector3(sin(a) * float(s.rx), y, -cos(a) * float(s.rz)))
	_drop.resize(_rest.size())
	for i in _rest.size():
		_drop[i] = 0.0 if i < PINNED_ROWS * COLS else _drop[i - COLS] + _rest[i].distance_to(_rest[i - COLS])


func _weave() -> void:
	for r in range(PINNED_ROWS - 1, ROWS):
		for c in COLS:
			var i := r * COLS + c
			if r + 1 < ROWS:
				_link(i, i + COLS, 1.0)
				if c + 1 < COLS:
					_link(i, i + COLS + 1, SHEAR)
					_link(i + 1, i + COLS, SHEAR)
			if c + 1 < COLS and r >= PINNED_ROWS:
				_link(i, i + 1, 1.0)
			if c + 2 < COLS and r >= PINNED_ROWS:
				_link(i, i + 2, BEND)
			if r + 2 < ROWS:
				_link(i, i + COLS * 2, BEND)


func _link(a: int, b: int, k: float) -> void:
	_link_a.append(a)
	_link_b.append(b)
	_link_l.append(_rest[a].distance_to(_rest[b]))
	_link_k.append(k)


func _sew() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cape")
	var tints := PackedColorArray()
	for r in ROWS - 1:
		for c in COLS - 1:
			var i := r * COLS + c
			var tri := [i, i + 1, i + COLS + 1, i, i + COLS + 1, i + COLS]
			if (r + c) % 2 == 1:
				tri = [i, i + 1, i + COLS, i + 1, i + COLS + 1, i + COLS]
			for k in 6:
				if k % 3 == 0:
					tints.append(HunterLook.CLOTH.darkened(rng.randf_range(0.0, 0.16)))
				else:
					tints.append(tints[-1])
				_corners.append(tri[k])
	for i in tints.size():
		tints[i].a = MapMeshes.ROLE_FLOOR
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var blank := PackedVector3Array()
	blank.resize(_corners.size())
	arrays[Mesh.ARRAY_VERTEX] = blank
	arrays[Mesh.ARRAY_COLOR] = tints
	var cloth := ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	mesh = cloth
	custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	material_override = BhMat.make(BhMat.info({ "side": "double" }), true, false, true, [])


func update(dt: float, root: Vector3) -> void:
	if dt <= 0.0:
		return
	if _root == Vector3.INF:
		_hang(root)
	var moved := root - _root
	if moved.length() > JUMP:
		for i in _at.size():
			_at[i] += moved
		for i in _pins.size():
			_pins[i] += moved
		moved = Vector3.ZERO
	_root = root
	var first := (STEP - _owed) / dt
	var each := STEP / dt
	_owed += dt
	var steps := floori(_owed / STEP)
	_owed -= steps * STEP
	if steps > STEPS_MAX:
		steps = STEPS_MAX
		each = 1.0 / steps
		first = each
		_owed = 0.0
	_run(steps, first, each, moved, root.y + OFF_THE_FLOOR)
	_since_step = moved * (_owed / dt) if steps > 0 else _since_step + moved
	_draw()


func _hang(root: Vector3) -> void:
	_root = root
	_yaw = _shoulders()
	_at = _torso.global_transform * _rest
	_pins = _at.slice(0, PINNED_ROWS * COLS)
	_owed = 0.0
	_since_step = Vector3.ZERO
	_v.resize(_at.size())
	_v.fill(Vector3.ZERO)
	for k in roundi(SETTLE_T / STEP / STEPS_MAX):
		_run(STEPS_MAX, 1.0 / STEPS_MAX, 1.0 / STEPS_MAX, Vector3.ZERO, root.y + OFF_THE_FLOOR)


func _run(steps: int, first_at: float, each: float, moved: Vector3, floor_y: float) -> void:
	var at := _at
	var v := _v
	var pins_to := _torso.global_transform * _rest.slice(0, PINNED_ROWS * COLS)
	var pins_from := _pins
	var h := STEP
	var first := PINNED_ROWS * COLS
	var n := at.size()
	var caps := _capsules()
	var torso := _torso.global_transform
	var links := _link_a.size()
	var keep := exp(-DAMP * h)
	for s in steps:
		var u := clampf(first_at + s * each, 0.0, 1.0)
		var behind := moved * (u - 1.0)
		_t += h
		_come_round(at, v, _torso.global_position + behind, h)
		var was := at.duplicate()
		for i in first:
			at[i] = pins_from[i].lerp(pins_to[i], u)
			at[i].y = maxf(at[i].y, floor_y)
		for i in range(first, n):
			var c := i % COLS
			var across := was[i + 1 if c < COLS - 1 else i] - was[i - 1 if c > 0 else i]
			var down := was[i + COLS if i + COLS < n else i] - was[i - COLS]
			var face := across.cross(down).normalized()
			var air := BREEZE - v[i]
			air += face * (sin(_t * RIPPLE_RATE - (i / COLS) * 1.15 + c * 0.75) * RIPPLE * air.length())
			var push := face * (air.dot(face) * DRAG_FACE) + air * DRAG_SKIM
			push.y -= GRAVITY
			at[i] = was[i] + (v[i] + push * h) * h
		for pass_ in PASSES:
			for k in links:
				var a := _link_a[k]
				var b := _link_b[k]
				var d := at[b] - at[a]
				var l := d.length()
				if l < 1e-6:
					continue
				d *= (l - _link_l[k]) / l * _link_k[k]
				if a < first:
					if b >= first:
						at[b] -= d
				else:
					d *= 0.5
					at[a] += d
					at[b] -= d
		for i in range(first, n):
			var top := at[first - COLS + i % COLS]
			var d := at[i] - top
			var far := _drop[i] * STRETCH
			if d.length_squared() > far * far:
				at[i] = top + d.normalized() * far
		_press(at, caps, behind)
		_strap_down(at, torso.translated(behind))
		_keep_behind(at, torso.origin + behind)
		for i in range(first, n):
			if at[i].y < floor_y:
				at[i].y = floor_y
			v[i] = ((at[i] - was[i]) / h * keep).limit_length(SPEED_MAX)
	for i in first:
		at[i] = pins_to[i]
		at[i].y = maxf(at[i].y, floor_y)
	_pins = pins_to


func _shoulders() -> float:
	var ahead := _torso.global_basis.z
	return atan2(ahead.x, ahead.z) if _torso.global_basis.y.y > UPRIGHT else _yaw


func _come_round(at: PackedVector3Array, v: PackedVector3Array, about: Vector3, h: float) -> void:
	var lag := angle_difference(_yaw, _shoulders())
	var by := lag - clampf(lag * exp(-COMES_ROUND * h), -LAGS_AT_MOST, LAGS_AT_MOST)
	_yaw += by
	var turn := Basis(Vector3.UP, by)
	for i in range(PINNED_ROWS * COLS, at.size()):
		at[i] = about + turn * (at[i] - about)
		v[i] = turn * v[i]


func _keep_behind(at: PackedVector3Array, about: Vector3) -> void:
	if _torso.global_basis.y.y <= UPRIGHT:
		return
	var ahead := Vector3(sin(_yaw), 0, cos(_yaw))
	for i in range(PINNED_ROWS * COLS, at.size()):
		var over := (at[i] - about).dot(ahead) - _rest[i].z * HELD_BACK - AHEAD
		if over > 0.0:
			at[i] -= ahead * over
		at[i].y = minf(at[i].y, at[(PINNED_ROWS - 1) * COLS + i % COLS].y - _drop[i] * HANGS)


func _capsules() -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in BODY.size():
		var xf := _limbs[k].global_transform
		var from := xf * (BODY[k].from as Vector3)
		out.append(from)
		out.append(xf * (BODY[k].to as Vector3) - from)
	return out


func _press(at: PackedVector3Array, caps: PackedVector3Array, behind: Vector3) -> void:
	for k in BODY.size():
		var from := caps[k * 2] + behind
		var along := caps[k * 2 + 1]
		var per := 1.0 / along.length_squared()
		var r := float(BODY[k].r)
		var rows: Array = BODY[k].rows
		for i in range(int(rows[0]) * COLS, int(rows[1]) * COLS):
			var d := at[i] - from
			d -= along * clampf(d.dot(along) * per, 0.0, 1.0)
			var l := d.length_squared()
			if l < r * r and l > 1e-8:
				at[i] += d * (r / sqrt(l) - 1.0)


func _strap_down(at: PackedVector3Array, torso: Transform3D) -> void:
	var back := -torso.basis.z
	for i in range(PINNED_ROWS * COLS, UNDER_QUIVER_ROWS * COLS):
		var d := at[i] - torso.origin
		var out := d.dot(back) - UNDER_QUIVER
		if out > 0.0 and d.dot(torso.basis.y) > UNDER_QUIVER_Y:
			at[i] -= back * out


func _draw() -> void:
	var origin := _root + Vector3.UP
	global_transform = Transform3D(Basis(), origin)
	var verts := PackedVector3Array()
	verts.resize(_corners.size())
	var cloth := points()
	for k in _corners.size():
		verts[k] = cloth[_corners[k]] - origin
	(mesh as ArrayMesh).surface_update_vertex_region(0, 0, verts.to_byte_array())
