class_name HunterRig
extends Node3D
## The hunter's body: the web game's box rig (exported with its pivots) posed from Player state —
## stride-matched gait (entities.js Actor.gait), legs turning toward travel while the torso aims,
## bow arms from hip to cheek, the reload reach to the quiver, the drawn string and nocked arrow.

var P := {}            # part name -> pivot Node3D
var rest := {}         # part name -> rest position
var order := {}        # part name -> Three euler order
var eul := {}          # part name -> current Three euler angles (Vector3)
var leg := 0.88
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var leg_yaw := 0.0
var aim_blend := 0.0
var draw_vis := 0.5
var vib := 0.0         # string vibration after a release, 1 -> 0
var bow: Node3D
var nocked: Node3D
var string_mesh := ImmediateMesh.new()
var bow_meta: Dictionary


func setup(model: Node3D, rig: Array, hunter_leg: float, bow_info: Dictionary = {}) -> void:
	add_child(model)
	leg = hunter_leg
	bow_meta = bow_info
	for r in rig:
		var n := model.find_child("P_" + r.name, true, false)
		P[r.name] = n
		rest[r.name] = Vector3(r.rest[0], r.rest[1], r.rest[2])
		order[r.name] = r.order
		eul[r.name] = Vector3(r.rot[0], r.rot[1], r.rot[2])
	bow = model.find_child("bow", true, false)
	nocked = model.find_child("nocked", true, false)
	for hide in ["machete", "slung"]:
		var n := model.find_child(hide, true, false)
		if n:
			n.visible = false
	if bow and not bow_meta.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = string_mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.html(bow_meta.string)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bow.add_child(mi)
		_draw_string(float(bow_meta.restY))


## Three's Euler (default order XYZ: R = Rx·Ry·Rz; YXZ: R = Ry·Rx·Rz) applied to a pivot.
func set_rot(name: String, x: float, y: float, z: float) -> void:
	var qx := Quaternion(Vector3.RIGHT, x)
	var qy := Quaternion(Vector3.UP, y)
	var qz := Quaternion(Vector3.BACK, z)
	var q := qy * qx * qz if order[name] == "YXZ" else qx * qy * qz
	var n: Node3D = P[name]
	n.quaternion = q
	eul[name] = Vector3(x, y, z)


func euler_of(name: String) -> Vector3:
	return eul[name]


func gait(along: float, sp: float, dt: float, lean: float) -> float:
	var target := minf(0.62, 0.12 + sp * 0.17) if sp > 0.15 else 0.0
	sw += (target - sw) * (1.0 - exp(-dt * 9.0))
	var A := leg * sin(sw)
	var d := clampf(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62)
	duty += (d - duty) * (1.0 - exp(-dt * 4.0))
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	var hip := 0.0
	for side in [["legUL", "legLL", 0.0], ["legUR", "legLR", 0.5]]:
		var t := fposmod(phase / TAU + side[2], 1.0)
		var x := 0.0
		var lift := 0.0
		if t < duty:
			x = A - (2.0 * A * t) / duty
		else:
			var k := (t - duty) / (1.0 - duty)
			x = -A + 2.0 * A * k * k * (3.0 - 2.0 * k)
			lift = sin(PI * k)
		var ang := asin(clampf(x / leg, -0.95, 0.95))
		var eu := euler_of(side[0])
		set_rot(side[0], -ang - lean - lift * sw * 0.55, eu.y, eu.z)
		var el := euler_of(side[1])
		set_rot(side[1], lift * sw * 1.9, el.y, el.z)
		if t < duty:
			hip = maxf(hip, sqrt(leg * leg - x * x))
	var drop := leg - hip if hip > 0.0 else last_drop * exp(-dt * 6.0)
	last_drop = drop
	return drop


func pose(dt: float, pl: Player) -> void:
	position = pl.pos
	rotation.y = pl.facing
	var dx := pl.step.x
	var dz := pl.step.y
	var dist := sqrt(dx * dx + dz * dz)
	var sp := dist / dt if dt > 0.0 else 0.0
	# legs turn toward travel (torso keeps aiming); past 90° we backpedal instead
	var yaw := leg_yaw
	if dist > 1e-4:
		var y1 := wrapf(atan2(dx, dz) - pl.facing, -PI, PI)
		var y2 := wrapf(y1 + PI, -PI, PI)
		var lim := PI / 2.0 + 0.35
		var ok1 := absf(y1) <= lim
		var ok2 := absf(y2) <= lim
		if ok1 and ok2:
			yaw = y1 if absf(wrapf(y1 - leg_yaw, -PI, PI)) <= absf(wrapf(y2 - leg_yaw, -PI, PI)) else y2
		else:
			yaw = y1 if ok1 else y2
	elif sp < 0.1:
		yaw = 0.0
	leg_yaw = lerp_angle(leg_yaw, yaw, 1.0 - exp(-dt * 10.0))
	var leg_dir := pl.facing + leg_yaw
	var along := dx * sin(leg_dir) + dz * cos(leg_dir)
	var e := pl.aim_ease
	var pitch := 0.22 if pl.sprinting else 0.04 * sw + 0.08 * e  # aimed: lean into the shot
	var drop := gait(along, sp, dt, pitch)
	var torso: Node3D = P["torso"]
	torso.position.y = rest["torso"].y - drop - 0.05 * e

	var aiming := pl.aim_hold > 0.1 or ((pl.since_shot < 1.4 or pl.trigger) and not (pl.sprinting and pl.since_shot > 0.4))
	aim_blend += ((1.0 if aiming else 0.0) - aim_blend) * (1.0 - exp(-dt * 12.0))
	var b := aim_blend
	var arm_swing := sin(phase) * sw * (1.4 if pl.sprinting else 0.7)
	var torso_yaw := -0.25 * b - 0.2 * e
	set_rot("torso", pitch, torso_yaw, euler_of("torso").z)
	# turn the hips (leg joints + swing plane) toward travel so strafing legs don't cross
	var hy := leg_yaw - torso_yaw
	for n in ["legUL", "legUR"]:
		var r: Vector3 = rest[n]
		var pv: Node3D = P[n]
		pv.position = Vector3(r.x * cos(hy), r.y, -r.x * sin(hy))
		var eu := euler_of(n)
		set_rot(n, eu.x, hy, eu.z)

	if not pl.alive:
		return
	# bow held at a ready half-draw once an arrow is nocked; hip: loose, aimed: drawn to the cheek
	var ready := pl.cool <= 0.0 and pl.ammo > 0
	draw_vis += ((0.5 + 0.5 * e if ready else 0.0) - draw_vis) * (1.0 - exp(-dt * (10.0 if ready else 30.0)))
	var d := draw_vis
	var low := (1.0 - e) * b
	set_rot("armUL", -0.3 + arm_swing * 0.5 * (1.0 - b) + (-PI / 2.0 + 0.35) * b + 0.32 * low, -0.2 * b, 0.12 * (1.0 - b) + 0.3 * low)
	set_rot("armLL", -0.5 * (1.0 - b), 0.0, 0.0)
	var ur := Vector3(-0.15 - arm_swing * 0.5 * (1.0 - b) + (-PI / 2.0 + 0.25) * b, 0.45 * b, -0.12 * (1.0 - b))
	var lr := Vector3(-0.4 * (1.0 - b) - (0.9 if pl.sprinting else 0.0), 0.0, (0.4 + 2.3 * d) * b)
	# reloading: the draw hand reaches over the shoulder to the quiver and back
	var reach := sin(PI * pl.reload()) if pl.cool > 0.0 else 0.0
	if reach > 0.0:
		ur = Vector3(ur.x + (-2.75 - ur.x) * reach, ur.y + (0.35 - ur.y) * reach, ur.z)
		lr = Vector3(lr.x + (-1.1 - lr.x) * reach, lr.y, lr.z * (1.0 - reach))
	set_rot("armUR", ur.x, ur.y, ur.z)
	set_rot("armLR", lr.x, lr.y, lr.z)
	_set_draw(d, ready, dt)


## The string's nocking point pulled back by d (0..1), wobbling after a release.
func _set_draw(d: float, ready: bool, dt: float) -> void:
	vib = maxf(0.0, vib - dt * 3.0)
	var wobble := sin(vib * 90.0) * 0.08 * vib if vib > 0.0 else 0.0
	var mid_y := float(bow_meta.get("restY", 0.24)) + d * 0.5 + wobble
	if nocked:
		nocked.visible = ready
		nocked.position.y = mid_y + float(bow_meta.get("nockY", -0.9))
	_draw_string(mid_y)


func _draw_string(mid_y: float) -> void:
	if bow_meta.is_empty():
		return
	var a: Array = bow_meta.tips[0]
	var c: Array = bow_meta.tips[1]
	string_mesh.clear_surfaces()
	string_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	string_mesh.surface_add_vertex(Vector3(a[0], a[1], a[2]))
	string_mesh.surface_add_vertex(Vector3((a[0] + c[0]) * 0.5, mid_y, (a[2] + c[2]) * 0.5))
	string_mesh.surface_add_vertex(Vector3(c[0], c[1], c[2]))
	string_mesh.surface_end()


func release() -> void:
	vib = 1.0
	draw_vis = 0.0


## Where an arrow leaves the bow, in world space.
func bow_tip() -> Vector3:
	if not bow:
		return global_position + Vector3(0, 1.2, 0)
	var t: Array = bow_meta.get("tip", [0, -0.12, 0])
	return bow.global_transform * Vector3(t[0], t[1], t[2])
