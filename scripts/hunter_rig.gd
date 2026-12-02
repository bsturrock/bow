class_name HunterRig
extends Node3D
## The hunter's body: the web game's box rig (exported with its pivots) posed from Player state —
## stride-matched gait (entities.js Actor.gait), legs turning toward travel while the torso aims,
## bow arms from hip to cheek, the reload reach to the quiver, the drawn string and nocked arrow;
## with the machete out the bow is slung on the back and the right arm cuts guard -> wind-up -> cut
## -> recover (entities.js meleePose). Dead, he topples over about his feet (ragdoll comes later).
## With `clips` (the user's Mixamo clips, baked by tools/bake_hunter_clips.gd) his legs and hips walk them
## instead: walking, the four directional walks blended by which way he goes against where he faces;
## sprinting, the run, hips turned toward travel; each advanced by the ground covered, so the planted foot
## stays put. The arms stay procedural (they're fitted to the bow, the string and the arrow).

const CLIP_RATE := 1.3          # a clip plays up to this much faster than it was made before its stride widens
const CLIP_STRIDE := 1.15       # and its stride widens up to this much (1.8 bent knees backwards; the clips walk 1.1-1.4 m/s)
const SOLE_LIFT := 0.04         # his soles stand this far up at rest (hips 0.92 over 0.88 of leg)
## the walks round him, each going its own way (`dir`: the pack walks side-on; baked turned to face ahead, its
## "aim walk right" goes forward, "forward" steps left, "left" goes back, "back" steps right)
const WALKS := ["aim_r", "aim_f", "aim_l", "aim_b"]

var P := {}            # part name -> pivot Node3D
var rest := {}         # part name -> rest position
var order := {}        # part name -> Three euler order
var eul := {}          # part name -> current Three euler angles (Vector3)
var leg := 0.88
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var stepped := 0       # feet that came down in the last gait() (Game plays a footstep for each)
var leg_yaw := 0.0
var aim_blend := 0.0
var draw_vis := 0.5
var vib := 0.0         # string vibration after a release, 1 -> 0
var bow: Node3D
var nocked: Node3D
var machete: Node3D
var slung: Node3D
var dead_t := -1.0
var down_k := 0.0               # knocked down (Second Rising): 0 standing, 1 on the ground
var fall_axis := Vector3.RIGHT
var string_mesh := ImmediateMesh.new()
var clips: ZombieClips          # the hunter's Mixamo clips (null: the procedural gait)
var use_clips := false          # the clips' legs (debug "Mixamo walk"): off, the procedural gait. The longbow pack walks
                                # side-on in a deep crouch, and at his 3.2 m/s (a jog for them) it looked wrong (user)
var clip_phase := 0.0           # 0..1 round the cycle (every clip starts as the left foot comes down)
var clip_w := 0.0               # how far the legs are into the clips (0 standing at rest)
var _dir := 0.0                 # which way he last walked against where he faces (rad, 0 ahead, + his left)
var _plant := -1                # the foot down last frame (footsteps)
var _qa: Array[Quaternion] = []
var _qb: Array[Quaternion] = []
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
	machete = model.find_child("machete", true, false)
	slung = model.find_child("slung", true, false)
	_show(false)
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
	var was := phase
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	# a foot comes down as its leg goes from swing into stance: at the wrap walking forward, at `duty`
	# backpedalling, so the footstep sound lands with the foot either way
	stepped = 0
	if sp > 0.3:
		for off: float in [0.0, 0.5]:
			if fposmod(was / TAU + off, 1.0) >= duty and fposmod(phase / TAU + off, 1.0) < duty:
				stepped += 1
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


## The legs and hips from the clips this frame: which clips (walking, the two directional walks either side of
## the way he's going, weighted by angle; sprinting, the run, backwards when he backpedals), their stride (wider
## when he's faster than they were made), the phase moved on by the ground covered, the footsteps (the planted
## foot changing). Returns the hip pivot's place and each leg's orientation in the rig's frame (+z ahead),
## eased toward standing straight as he stops.
func _clip_gait(dt: float, pl: Player, dx: float, dz: float, sp: float) -> Dictionary:
	if _qa.is_empty():
		_qa.resize(clips.parts.size())
		_qb.resize(clips.parts.size())
	var names: Array = []
	var w: Array = []
	var yaws: Array = [0.0, 0.0]
	var dist := 0.0
	if pl.sprinting:
		names = ["run", "run"]
		w = [1.0, 0.0]
		var rd := -float(clips.info("run").dir)   # turned to run straight ahead; the hips then turn to travel
		yaws = [rd, rd]
		var leg_dir := pl.facing + leg_yaw
		dist = dx * sin(leg_dir) + dz * cos(leg_dir)
	else:
		var lv := Vector3(dx, 0, dz).rotated(Vector3.UP, -pl.facing)
		if lv.length() > 1e-4:
			_dir = atan2(lv.x, lv.z)
		# the two walks either side of the way he's going (by the way each goes), each turned to go his way;
		# the nearer has it, crossfading only round the half-way turn (half-and-half, two gaits walk muddily)
		var best := 0
		var best_gap := TAU
		for i in WALKS.size():
			var gap := fposmod(_dir - float(clips.info(WALKS[i]).dir), TAU)
			if gap < best_gap:
				best_gap = gap
				best = i
		var a0 := String(WALKS[best])
		var a1 := String(WALKS[(best + 1) % WALKS.size()])
		var d0 := float(clips.info(a0).dir)
		var d1 := float(clips.info(a1).dir)
		# WALKS run anticlockwise (by `dir`), so the next one round is where the gap closes
		var span := fposmod(d1 - d0, TAU)
		if span < 1e-3:
			span = PI / 2.0
		var k := clampf(best_gap / span, 0.0, 1.0)
		names = [a0, a1]
		var kk := smoothstep(0.38, 0.62, k)
		w = [1.0 - kk, kk]
		yaws = [wrapf(_dir - d0, -PI, PI), wrapf(_dir - d1, -PI, PI)]
		dist = lv.length()
	# stride from the clips' average pace. The phase moves on by however fast the planted sole sweeps under him just here, measured on
	# the legs as posed (a step ahead in the cycle), so it stays put through the whole step
	var cs := 0.0
	var cl := 0.0
	for i in 2:
		var inf := clips.info(String(names[i]))
		cs += float(w[i]) * float(inf.speed)   # turned, all go his way: their paces add
		cl += float(w[i]) * float(inf.length)
	var stride := clampf(sp / maxf(0.1, cs * CLIP_RATE), 1.0, CLIP_STRIDE)
	var per_cycle := maxf(0.05, stride * cs * cl)
	if absf(dist) > 1e-5:
		var a := _clip_pose(names, w, yaws, stride, clip_phase)
		var b := _clip_pose(names, w, yaws, stride, clip_phase + 0.01)
		var lo: int = a.low
		var sa: Vector3 = (a.soles as Array)[lo]
		var sb: Vector3 = (b.soles as Array)[lo]
		var sweep := Vector2(sb.x - sa.x, sb.z - sa.z).length() / 0.01
		var most := 2.5 * absf(dist) / per_cycle
		clip_phase = fposmod(clip_phase + clampf(dist / maxf(sweep, per_cycle * 0.4), -most, most), 1.0)
	var p := _clip_pose(names, w, yaws, stride, clip_phase)
	var yaw := Quaternion(Vector3.UP, leg_yaw)
	var out := {}
	clip_w += (clampf((sp - 0.15) / 0.6, 0.0, 1.0) - clip_w) * (1.0 - exp(-dt * 8.0))
	for part: String in ["legUL", "legLL", "legUR", "legLR", "torso"]:
		out[part] = Quaternion.IDENTITY.slerp(yaw * (p[part] as Quaternion), clip_w)
	var hip: Vector3 = p.hip
	out.hip = (rest["torso"] as Vector3).lerp(yaw * Vector3(hip.x, 0, hip.z) + Vector3(0, hip.y, 0), clip_w)
	# footsteps: the planted foot changing
	stepped = 0
	var plant: int = p.low
	if plant != _plant and _plant >= 0 and sp > 0.3:
		stepped = 1
	_plant = plant
	# the arms swing with the legs (pose reads `phase` and `sw`, as from gait)
	phase = clip_phase * TAU
	sw += ((minf(0.62, 0.12 + sp * 0.17) if sp > 0.15 else 0.0) - sw) * (1.0 - exp(-dt * 9.0))
	return out


## The two clips' poses at `ph` blended (`w[1]` toward the second), each turned by its `yaws` about the
## vertical, the legs swung out by `stride`: the torso and each leg's orientation in the rig's frame, the hips as high as stands the lower sole on the ground (the
## clip's own height was for its own stride), both soles (from the rig's origin) and which is lower.
func _clip_pose(names: Array, w: Array, yaws: Array, stride: float, ph: float) -> Dictionary:
	var qs: Array = [_qa, _qb]
	var hips: Array = []
	var ya := Quaternion(Vector3.UP, float(yaws[0]))
	var yb := Quaternion(Vector3.UP, float(yaws[1]))
	for i in 2:
		var nm := String(names[i])
		var h := clips.sample_into(nm, fposmod(ph, 1.0) * float(clips.info(nm).length), stride, qs[i])
		hips.append((ya if i == 0 else yb) * h)
	var k2: float = w[1]
	var ti := clips.index("torso")
	var out := { "torso": (ya * _qa[ti]).slerp(yb * _qb[ti], k2) }
	for pair: Array in [["legUL", "legUL"], ["legLL", "legUL"], ["legUR", "legUR"], ["legLR", "legUR"]]:
		out[pair[0]] = (ya * _clip_world(_qa, pair[0], pair[1])).slerp(yb * _clip_world(_qb, pair[0], pair[1]), k2)
	var thigh := -float((rest["legLL"] as Vector3).y)
	var t: Quaternion = out.torso
	var soles: Array = []
	for side: Array in [["legUL", "legLL"], ["legUR", "legLR"]]:
		soles.append(t * (rest[side[0]] as Vector3) + (out[side[0]] as Quaternion) * Vector3(0, -thigh, 0)
			+ (out[side[1]] as Quaternion) * Vector3(0, -(leg - thigh), 0))
	var low := 0 if (soles[0] as Vector3).y < (soles[1] as Vector3).y else 1
	var sway: Vector3 = (hips[0] as Vector3).lerp(hips[1], k2)
	var hip := Vector3(sway.x, SOLE_LIFT - (soles[low] as Vector3).y, sway.z)
	out.hip = hip
	out.soles = [(soles[0] as Vector3) + hip, (soles[1] as Vector3) + hip]
	out.low = low
	return out


## A leg part's orientation in the rig's frame from a clip's local rotations (`up` its upper leg).
func _clip_world(q: Array[Quaternion], part: String, up: String) -> Quaternion:
	var t: Quaternion = q[clips.index("torso")]
	return t * q[clips.index(up)] * q[clips.index(part)] if part != up else t * q[clips.index(part)]


## Put the legs where the clips have them: each part's orientation under its parent (the torso as pose()
## turned it to aim), the hip sockets carried with the clip's own hips.
func _clip_legs(cl: Dictionary) -> void:
	var tq: Quaternion = (P["torso"] as Node3D).quaternion
	var inv := tq.inverse()
	var ct: Quaternion = cl.torso
	for side: Array in [["legUL", "legLL"], ["legUR", "legLR"]]:
		var up: Node3D = P[side[0]]
		var lo: Node3D = P[side[1]]
		var wu: Quaternion = cl[side[0]]
		var wl: Quaternion = cl[side[1]]
		up.position = inv * (ct * (rest[side[0]] as Vector3))
		up.quaternion = inv * wu
		lo.quaternion = wu.inverse() * wl


func _show(melee: bool) -> void:
	if bow:
		bow.visible = not melee
	if machete:
		machete.visible = melee
	if slung:
		slung.visible = melee


func pose(dt: float, pl: Player) -> void:
	position = pl.pos
	_topple(dt, pl)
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
	var clipped := clips != null and use_clips
	if clipped and not pl.sprinting:
		yaw = 0.0   # the walks go every way themselves
	leg_yaw = lerp_angle(leg_yaw, yaw, 1.0 - exp(-dt * 10.0))
	var leg_dir := pl.facing + leg_yaw
	var along := dx * sin(leg_dir) + dz * cos(leg_dir)
	var e := pl.aim_ease
	var pitch := 0.22 if pl.sprinting else 0.04 * sw + 0.08 * e  # aimed: lean into the shot
	var torso: Node3D = P["torso"]
	var cl := {}
	if clipped:
		cl = _clip_gait(dt, pl, dx, dz, sp)
		torso.position = (cl.hip as Vector3) - Vector3(0, 0.05 * e, 0)
	else:
		var drop := gait(along, sp, dt, pitch)
		torso.position.y = rest["torso"].y - drop - 0.05 * e

	var aiming := pl.aim_hold > 0.1 or ((pl.since_shot < 1.4 or pl.trigger) and not (pl.sprinting and pl.since_shot > 0.4))
	aim_blend += ((1.0 if aiming else 0.0) - aim_blend) * (1.0 - exp(-dt * 12.0))
	var b := aim_blend
	var arm_swing := sin(phase) * sw * (1.4 if pl.sprinting else 0.7)
	var melee := pl.weapon != "bow"
	var mp := _melee_pose(pl, arm_swing) if melee else PackedFloat32Array()
	var torso_yaw: float = mp[3] if melee else -0.25 * b - 0.2 * e
	set_rot("torso", pitch, torso_yaw, euler_of("torso").z)
	if not cl.is_empty():
		_clip_legs(cl)
	else:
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
	_show(melee)
	var up := pl.switch_t / Melee.SWITCH_T  # the weapon comes up from the hip while switching
	if melee:
		set_rot("armUR", mp[0] + up * 0.9, mp[1], -0.1)
		set_rot("armLR", mp[2] * (1.0 - up * 0.5), 0.0, 0.0)
		set_rot("armUL", -0.45 - arm_swing * 0.4 + (-0.35 if pl.swing_t >= 0.0 else 0.0), -mp[1] * 0.3, 0.15)
		set_rot("armLL", -0.7, 0.0, 0.0)
		if nocked:
			nocked.visible = false
		return
	# bow held at a ready half-draw once an arrow is nocked; hip: loose, aimed: drawn to the cheek
	var ready := pl.cool <= 0.0 and pl.ammo > 0
	draw_vis += ((0.5 + 0.5 * e if ready else 0.0) - draw_vis) * (1.0 - exp(-dt * (10.0 if ready else 30.0)))
	var d := draw_vis
	var low := (1.0 - e) * b
	set_rot("armUL", -0.3 + arm_swing * 0.5 * (1.0 - b) + (-PI / 2.0 + 0.35) * b + 0.32 * low + up * 0.9, -0.2 * b, 0.12 * (1.0 - b) + 0.3 * low)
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


## Right-arm machete pose (armUR.x, armUR.y, armLR.x, torso yaw): guard -> wind-up -> fast cut ->
## recover. Flat sweeps read best from above, so the blade stays near shoulder height.
func _melee_pose(pl: Player, arm_swing: float) -> PackedFloat32Array:
	var s := pl.swing_t
	var G := PackedFloat32Array([-0.5 + arm_swing * 0.3, 0.15, -1.0, 0.0])
	var fore := pl.swing_side > 0
	var W := PackedFloat32Array([-1.9, -1.25, -1.1, -0.65] if fore else [-1.45, 1.35, -1.6, 0.6])
	var F := PackedFloat32Array([-1.45, 1.2, -0.2, 0.65] if fore else [-1.4, -1.3, -0.15, -0.65])
	if s < 0.0:
		return G
	if s < 0.3:
		return _mix(G, W, smoothstep(0.0, 1.0, s / 0.3))
	if s < 0.5:
		return _mix(W, F, 1.0 - pow(1.0 - (s - 0.3) / 0.2, 3.0))
	return _mix(F, G, smoothstep(0.0, 1.0, (s - 0.5) / 0.5))


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in a.size():
		out.append(a[i] + (b[i] - a[i]) * k)
	return out


## Facing while alive; once dead, over onto the ground about the feet, the way he was knocked. Knocked
## down (Second Rising: Player.downed), over the same way, and up again when it's over.
func _topple(dt: float, pl: Player) -> void:
	if pl.alive:
		dead_t = -1.0
		if pl.downed > 0.0 and down_k <= 0.0:
			fall_axis = _fall_axis(pl)
		down_k = move_toward(down_k, 1.0 if pl.downed > 0.0 else 0.0, dt / (0.45 if pl.downed > 0.0 else 0.7))
		var dk := down_k * down_k * (3.0 - 2.0 * down_k)
		transform.basis = Basis(fall_axis, (PI / 2.0 - 0.15) * dk) * Basis(Vector3.UP, pl.facing) if dk > 0.0 else Basis(Vector3.UP, pl.facing)
		position = pl.pos + Vector3(0, 0.12 * dk, 0)
		return
	if dead_t < 0.0:
		dead_t = 0.0
		fall_axis = _fall_axis(pl)
	dead_t += dt
	var k := clampf(dead_t / 0.6, 0.0, 1.0)
	var ang := (PI / 2.0 - 0.08) * k * k
	transform.basis = Basis(fall_axis, ang) * Basis(Vector3.UP, pl.facing)
	position = pl.pos + Vector3(0, 0.12 * k, 0)


## Which way he goes over: the way he was knocked, else backwards.
static func _fall_axis(pl: Player) -> Vector3:
	var d := Vector3(pl.vel.x, 0, pl.vel.z)
	d = d.normalized() if d.length() > 0.2 else -Vector3(sin(pl.facing), 0, cos(pl.facing))
	return Vector3.UP.cross(d).normalized()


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
