class_name Zombie
extends Node3D
## One zombie (port of the web Zombie, entities.js): claws out of the ground, paths to the hunter
## (flow field beyond 3 m or out of sight, straight at him close up), swipes when in reach, staggers
## when hit. Walkers, brutes and hulks move with the baked Mixamo clips — the walk advances by the
## distance actually travelled over the planted foot's sweep speed, so that foot stays put, and the
## hips settle so the lower sole is on the ground — and joggers and runners with the web game's
## procedural stride-matched gait. The lurching and limping clips are slow by nature: walkers that
## get one are capped at what it can cover (about 0.85 m/s); the hunched shuffle goes faster. Every zombie attacks with a clip; the blow lands on the clip's
## hit frame, so stepping out of reach during the wind-up dodges it.
## Step 2 death: a scripted topple, then the body sinks (ragdolls come in step 3).

const RISE := 1.5
const LEG := 0.93               # hip pivot to sole at scale 1
const RADIUS := 0.36
const ATTACK_EVERY := 1.0
const WINDUP := 0.45            # swing start -> blow lands
const DODGE := 0.5              # the blow still lands this far past reach
# how fast each walk may play, and how much wider its stride may swing before that (the lurch and
# the limp are lopsided: widening them makes the planted foot skate)
const WALKS := { "walk_a": [2.4, 1.0], "walk_b": [2.4, 1.0], "walk_c": [2.0, 1.35] }
const LIFT := 0.02              # soles rest this far above the ground
const LIE := 6.0                # seconds a body lies before sinking
const SINK := 2.0
# hp multiplies the wave's base health
const VARIANTS := {
	"walker": { "speed": [0.85, 1.35], "hp": 1.0, "dmg": 10.0, "scale": [0.9, 1.05], "lean": 0.2, "arms": -1.35,
		"walks": ["walk_a", "walk_b", "walk_c"], "attacks": ["attack_a", "attack_b"] },
	"jogger": { "speed": [2.0, 2.6], "hp": 1.0, "dmg": 12.0, "scale": [0.92, 1.05], "lean": 0.32, "arms": -1.1,
		"walks": [], "attacks": ["attack_a"] },
	"runner": { "speed": [3.8, 4.6], "hp": 0.8, "dmg": 12.0, "scale": [0.88, 1.0], "lean": 0.5, "arms": null,
		"walks": [], "attacks": ["attack_a"] },
	"brute": { "speed": [1.2, 1.6], "hp": 3.0, "dmg": 25.0, "scale": [1.3, 1.36], "lean": 0.25, "arms": -1.2,
		"walks": ["walk_c"], "attacks": ["attack_b"] },
	"hulk": { "speed": [1.6, 2.0], "hp": 7.0, "dmg": 40.0, "scale": [1.62, 1.7], "lean": 0.3, "arms": -0.9,
		"walks": ["walk_c"], "attacks": ["attack_b"] },
}

var variant := "walker"
var V: Dictionary
var body_scale := 1.0
var speed := 1.0
var dmg := 10.0
var hp := 100.0
var max_hp := 100.0
var alive := true
var lost := 0.0                 # seconds spent far from the hunter (Horde recycles)
var radius := RADIUS
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var step := Vector2.ZERO        # real displacement this frame (drives the legs)
var facing := 0.0
var t := 0.0
var seed_ := 0.0
var rise := 0.0
var stagger := 0.0
var attack_t := 0.6
var steer_dir := Vector2(0, 1)
var steer_t := 0.0
var los := false
var dist := 99.0

# pose
var look: Node3D
var parts := PackedStringArray()
var piv: Array[Node3D] = []
var meshes: Array[MeshInstance3D] = []
var half: Array[Vector3] = []
var clips: ZombieClips
var walk := ""                  # walk clip, "" = procedural gait
var walk_speed := 0.3           # m/s the walk clip covers at rate 1 for this body (average)
var stride := 1.0
var attack := ""
var atk := -1.0                 # clip time into the attack, -1 = not attacking
var atk_len := 1.0
var atk_hit := 0.5
var atk_rate := 1.0
var atk_done := false
var clip_t := 0.0
var w_move := 0.0
var w_atk := 0.0
var q: Array[Quaternion] = []
var q_tmp: Array[Quaternion] = []
var q_idle: Array[Quaternion] = []
var hip_idle := Vector3(0, 0.95, 0)
var idx := {}                   # part name -> index
var sockets: Array[Vector3] = [] # hip sockets (legUL, legUR) in torso space
var knee := Vector3(0, -0.44, 0)
var shin := Vector3(0, -0.49, 0)
# procedural gait
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
# death
var dead_t := 0.0
var fall_axis := Vector3.RIGHT


## The 8 zombie looks from zombies.glb, detached and ready to duplicate (materials when `slice`).
static func load_looks(slice: Slice) -> Array:
	var src := Slice.load_glb(Slice.DIR + "zombies.glb")
	if slice:
		slice.dress(src)
	# glTF import makes names unique across the file (P_torso2...): strip the suffix per look
	for n in src.find_children("*", "", true, false):
		var nm := String(n.name)
		if nm.begins_with("P_") or nm.begins_with("M_"):
			n.name = nm.rstrip("0123456789")
	var out: Array = []
	for z in src.find_children("Z*", "", true, false):
		z.get_parent().remove_child(z)
		for n in z.find_children("*", "", true, false):
			n.owner = z
		out.append(z)
	src.free()
	return out


static func _e(x: float, y: float, z: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, x) * Quaternion(Vector3.UP, y) * Quaternion(Vector3.BACK, z)


func setup(look_: Node3D, defs: Array, clips_: ZombieClips, variant_: String, base_hp: float, at: Vector3,
		rising := false, face_to := Vector3.ZERO) -> Zombie:
	variant = variant_
	V = VARIANTS[variant]
	body_scale = randf_range(V.scale[0], V.scale[1])
	speed = randf_range(V.speed[0], V.speed[1])
	dmg = V.dmg
	hp = base_hp * float(V.hp)
	max_hp = hp
	radius = RADIUS * body_scale
	seed_ = randf() * 10.0
	phase = randf() * 6.0
	clips = clips_
	look = look_
	look.position = Vector3.ZERO
	look.scale = Vector3.ONE * body_scale
	add_child(look)
	parts = clips.parts
	var sizes := {}
	for d: Dictionary in defs:
		sizes[d.name] = Vector3(d.size[0], d.size[1], d.size[2])
		if d.name == "legUL" or d.name == "legUR":
			sockets.append(Vector3(d.joint[0], d.joint[1], d.joint[2]))
		if d.name == "legLL":
			knee = Vector3(d.joint[0], d.joint[1], d.joint[2])
			shin = Vector3(0, float(d.offset[1]) - float(d.size[1]) * 0.5, 0)
	for i in parts.size():
		var p := parts[i]
		idx[p] = i
		var n: Node3D = look.find_child("P_" + p, true, false)
		n.rotation_order = EULER_ORDER_XYZ
		piv.append(n)
		meshes.append(look.find_child("M_" + p, true, false) as MeshInstance3D)
		half.append(sizes.get(p, Vector3.ONE * 0.2) * 0.5)
	q.resize(parts.size())
	q_tmp.resize(parts.size())
	q_idle.resize(parts.size())
	var walks: Array = V.walks.filter(func(w: String) -> bool: return clips.has(w))
	if not walks.is_empty():
		walk = walks[randi() % walks.size()]
		walk_speed = maxf(0.05, float(clips.info(walk).speed)) * body_scale
		var lim: Array = WALKS.get(walk, [2.0, 1.0])
		speed = minf(speed, walk_speed * lim[0] * lim[1])
		stride = clampf(speed / (walk_speed * lim[0]), 1.0, lim[1])
		clip_t = randf() * float(clips.info(walk).length)
	var attacks: Array = V.attacks.filter(func(a: String) -> bool: return clips.has(a))
	if not attacks.is_empty():
		attack = attacks[randi() % attacks.size()]
		var info := clips.info(attack)
		atk_len = info.length
		atk_hit = info.hit
		atk_rate = atk_hit / WINDUP
		hip_idle = clips.sample_into(attack, 0.0, 1.0, q_idle)   # the clip's guard stance
	else:
		for i in parts.size():
			q_idle[i] = Quaternion.IDENTITY
	pos = at
	if face_to != at:
		facing = atan2(face_to.x - at.x, face_to.z - at.z)
	if rising:
		rise = RISE
		pos.y = -1.9 * body_scale
	_animate(0.0)
	_sync()
	return self


func gone() -> bool:
	return not alive and dead_t > LIE + SINK


# ------------------------------------------------------------------ behaviour
## ctx: { player: Player, grid: WorldGrid, nav: Nav (or null), others: Array of Zombie,
##        hurt_player: Callable(dmg: float, src: Zombie) }
func update(dt: float, ctx: Dictionary) -> void:
	t += dt
	var grid: WorldGrid = ctx.grid
	if not alive:
		_update_dead(dt, grid)
		return
	if rise > 0.0:
		_update_rise(dt)
		return
	var pl: Player = ctx.player
	var tx: float
	var tz: float
	if pl.alive:
		tx = pl.pos.x - pos.x
		tz = pl.pos.z - pos.z
		dist = maxf(sqrt(tx * tx + tz * tz), 1e-4)
		tx /= dist
		tz /= dist
	else:
		tx = sin(seed_ + t * 0.2)
		tz = cos(seed_ + t * 0.2)
		dist = 99.0
	steer_t -= dt
	if steer_t <= 0.0:
		steer_t = 0.2 + randf() * 0.1
		# close up, a wall between us means go round by the door, and no swiping through it
		los = pl.alive and dist < 4.0 and not grid.wall_between(pos.x, pos.z, pl.pos.x, pl.pos.z)
		if dist > 2.2 or not los:
			# flow field around walls, local probe around props and trunks
			var d := Vector2(tx, tz)
			var nav: Nav = ctx.get("nav")
			if pl.alive and (dist > 3.0 or not los) and nav:
				var n := nav.dir_to(pos.x, pos.z)
				if n != Vector2.ZERO:
					d = n
			steer_dir = grid.steer(pos, d.x, d.y, radius, 1.4)
		else:
			steer_dir = Vector2(tx, tz)
	var dx := steer_dir.x
	var dz := steer_dir.y
	for o: Zombie in ctx.others:
		if o == self or not o.alive or o.rise > 0.0:
			continue
		var ox := pos.x - o.pos.x
		var oz := pos.z - o.pos.z
		var d2 := ox * ox + oz * oz
		var m := radius + o.radius + 0.15
		if d2 < m * m and d2 > 1e-6:
			var d := sqrt(d2)
			dx += ox / d * (m - d) * 3.0
			dz += oz / d * (m - d) * 3.0
	var reach := 1.15 * body_scale
	stagger = maxf(0.0, stagger - dt)
	var sp := speed * (0.1 if stagger > 0.0 else 1.0) * (0.0 if dist < reach * 0.85 else 1.0)
	_move_toward(dx, dz, sp, 6.0, dt, grid)
	var f := steer_dir if dist > 4.0 else Vector2(tx, tz)
	facing = lerp_angle(facing, atan2(f.x, f.y), 1.0 - exp(-dt * 6.0))

	# swipe: the timer runs while in reach and in sight; the blow lands on the clip's hit frame
	if pl.alive and dist < reach + 0.25 and stagger <= 0.0 and los:
		attack_t -= dt
		if attack_t <= 0.0 and atk < 0.0:
			attack_t = ATTACK_EVERY
			atk = 0.0
			atk_done = false
	else:
		attack_t = minf(attack_t + dt, 0.5)
	if atk >= 0.0:
		atk += dt * atk_rate
		if not atk_done and atk >= atk_hit:
			atk_done = true
			if pl.alive and dist < reach + DODGE and los:
				ctx.hurt_player.call(dmg, self)
		if atk >= atk_len:
			atk = -1.0
	_animate(dt)
	_sync()


func _move_toward(dx: float, dz: float, sp: float, accel: float, dt: float, grid: WorldGrid) -> void:
	var a := 1.0 - exp(-dt * accel)
	var p0 := pos
	vel.x += (dx * sp - vel.x) * a
	vel.z += (dz * sp - vel.z) * a
	pos.x += vel.x * dt
	pos.z += vel.z * dt
	pos = grid.resolve(pos, radius)
	# real displacement (after collision) drives the legs, so walking into a wall doesn't moonwalk
	step = Vector2(pos.x - p0.x, pos.z - p0.z)


## Hit and still standing: stagger and get shoved; a hit during the wind-up spoils the swing.
func hurt(dir: Vector3, power: float) -> void:
	stagger = 0.25 + 0.45 * power
	vel += Vector3(dir.x, 0, dir.z) * (2.0 + 5.0 * power)
	if atk >= 0.0 and not atk_done:
		atk = -1.0


func die(dir: Vector3, power: float) -> void:
	alive = false
	atk = -1.0
	dead_t = 0.0
	pos.y = maxf(pos.y, 0.0)
	var d := Vector3(dir.x, 0, dir.z)
	d = d.normalized() if d.length() > 1e-3 else Vector3(sin(facing), 0, cos(facing))
	vel = d * (1.5 + 3.5 * power)
	# tip over about the feet, toward the shove (the axis in the zombie's own frame)
	fall_axis = (Basis(Vector3.UP, facing).inverse() * Vector3.UP.cross(d)).normalized()


func _update_dead(dt: float, grid: WorldGrid) -> void:
	dead_t += dt
	pos.x += vel.x * dt
	pos.z += vel.z * dt
	vel *= exp(-dt * 5.0)
	pos = grid.resolve(pos, radius * 0.6)
	var k := clampf(dead_t / 0.55, 0.0, 1.0)
	var ang := (PI / 2.0 - 0.06) * k * k
	look.transform = Transform3D(Basis(fall_axis, ang).scaled(Vector3.ONE * body_scale),
		Vector3(0, 0.15 * body_scale * k, 0))
	# limbs go slack
	var a := 1.0 - exp(-dt * 6.0)
	for i in parts.size():
		piv[i].quaternion = piv[i].quaternion.slerp(Quaternion.IDENTITY if i != idx.get("head", -1) else _e(0.4, 0, 0.3), a)
	if dead_t > LIE:
		pos.y = -minf(1.0, (dead_t - LIE) / SINK) * 0.6 * body_scale
	_sync()


func _update_rise(dt: float) -> void:
	rise = maxf(0.0, rise - dt)
	step = Vector2.ZERO
	var k := 1.0 - rise / RISE
	pos.y = -1.9 * body_scale * (1.0 - k) * (1.0 - k)
	for i in parts.size():
		q[i] = q_idle[i]
	# clawing up: arms thrust skyward, torso hunched
	var claw := sin(t * 9.0 + seed_) * 0.35
	q[idx.armUL] = _e(-2.7 + claw, 0, 0.3)
	q[idx.armUR] = _e(-2.7 - claw, 0, -0.3)
	q[idx.armLL] = _e(-0.3, 0, 0)
	q[idx.armLR] = _e(-0.3, 0, 0)
	q[idx.torso] = _e(0.5 * (1.0 - k), 0, 0)
	_apply(hip_idle)
	_sync()


func _sync() -> void:
	position = pos
	rotation.y = facing


# ------------------------------------------------------------------ pose
func _animate(dt: float) -> void:
	var along := step.x * sin(facing) + step.y * cos(facing)
	var sp := step.length() / dt if dt > 0.0 else 0.0
	var hip: Vector3
	if walk != "":
		hip = _walk_clip(dt, along, sp)
	else:
		hip = _walk_procedural(dt, along, sp)
	# the swing plays over everything
	w_atk += ((1.0 if atk >= 0.0 else 0.0) - w_atk) * (1.0 - exp(-dt * 14.0))
	if attack != "" and w_atk > 0.002:
		var h2 := clips.sample_into(attack, atk if atk >= 0.0 else atk_len, 1.0, q_tmp)
		for i in parts.size():
			q[i] = q[i].slerp(q_tmp[i], w_atk)
		hip = hip.lerp(h2, w_atk)
	# a hit rocks it back
	if stagger > 0.0:
		q[idx.torso] = Quaternion(Vector3.RIGHT, -stagger * 0.9) * q[idx.torso]
	if walk != "":
		hip.y = _stand_height()
	_apply(hip)


## Hip height that puts the lower sole of the current pose on the ground (blends and wider strides
## would otherwise float or sink the feet).
func _stand_height() -> float:
	var T := q[idx.torso]
	var a := T * (sockets[0] + q[idx.legUL] * (knee + q[idx.legLL] * shin))
	var b := T * (sockets[1] + q[idx.legUR] * (knee + q[idx.legLR] * shin))
	return LIFT - minf(a.y, b.y)


func _walk_clip(dt: float, along: float, sp: float) -> Vector3:
	clip_t += along / (maxf(0.05, clips.foot_speed(walk, clip_t)) * body_scale * stride)
	w_move += (clampf(sp / 0.35, 0.0, 1.0) - w_move) * (1.0 - exp(-dt * 6.0))
	var hip := clips.sample_into(walk, clip_t, stride, q_tmp)
	for i in parts.size():
		q[i] = q_idle[i].slerp(q_tmp[i], w_move)
	return hip_idle.lerp(hip, w_move)


## The web zombie's procedural pose (joggers and runners): stride-matched legs, lurching torso,
## lolling head, arms out (runners pump them).
func _walk_procedural(dt: float, along: float, sp: float) -> Vector3:
	var runner := variant == "runner"
	var L := LEG * body_scale
	var lean: float = float(V.lean) - stagger * 0.9
	var legs := _gait(along, sp, L, 0.85 if runner else 0.6, (0.15 if runner else 0.2) / body_scale, dt, lean)
	var drop: float = legs[4]
	var roll := sin(phase) * (0.05 + sw * 0.18) + sin(t * 0.6 + seed_) * 0.04
	q[idx.torso] = _e(lean, 0, roll)
	q[idx.legUL] = _e(legs[0], 0, -roll)
	q[idx.legLL] = _e(legs[1], 0, 0)
	q[idx.legUR] = _e(legs[2], 0, -roll)
	q[idx.legLR] = _e(legs[3], 0, 0)
	q[idx.head] = _e(-0.15 + sin(t * 0.9 + seed_) * 0.15, sin(t * 0.7) * 0.2, sin(t * 1.3 + seed_) * 0.3)
	var base: float = V.arms if V.arms != null else -0.6
	var al := base + sin(phase * 0.5 + seed_) * 0.15
	var ar := base + sin(phase * 0.5 + seed_ + 2.0) * 0.15
	if runner:
		al = -sin(phase) * 0.9 - 0.3
		ar = sin(phase) * 0.9 - 0.3
	q[idx.armUL] = _e(al, 0, 0.15)
	q[idx.armUR] = _e(ar, 0, -0.15)
	q[idx.armLL] = _e(-0.25, 0, 0)
	q[idx.armLR] = _e(-0.25, 0, 0)
	return Vector3(0, 0.95 - drop / body_scale, 0)


## Web Actor.gait: each leg's planted foot sweeps from +A to -A under the hip during stance, then a
## smoothstep swing with a knee lift; the cycle advances by real distance, so nothing slides.
## Returns [legUL x, legLL x, legUR x, legLR x, hip drop].
func _gait(along: float, sp: float, L: float, max_sw: float, sw_per_speed: float, dt: float, lean: float) -> Array:
	var target := minf(max_sw, 0.12 + sp * sw_per_speed) if sp > 0.15 else 0.0
	sw += (target - sw) * (1.0 - exp(-dt * 9.0))
	var A := L * sin(sw)
	var d := clampf(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62)
	duty += (d - duty) * (1.0 - exp(-dt * 4.0))
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	var out := [0.0, 0.0, 0.0, 0.0, 0.0]
	var hip := 0.0
	for side in 2:
		var tt := fposmod(phase / TAU + 0.5 * side, 1.0)
		var x := 0.0
		var lift := 0.0
		if tt < duty:
			x = A - (2.0 * A * tt) / duty
		else:
			var k := (tt - duty) / (1.0 - duty)
			x = -A + 2.0 * A * k * k * (3.0 - 2.0 * k)
			lift = sin(PI * k)
		var ang := asin(clampf(x / L, -0.95, 0.95))
		out[side * 2] = -ang - lean - lift * sw * 0.55
		out[side * 2 + 1] = lift * sw * 1.9
		if tt < duty:
			hip = maxf(hip, sqrt(L * L - x * x))
	var drop := L - hip if hip > 0.0 else last_drop * exp(-dt * 6.0)
	last_drop = drop
	out[4] = drop
	return out


func _apply(hip: Vector3) -> void:
	for i in parts.size():
		piv[i].quaternion = q[i]
	piv[idx.torso].position = hip


# ------------------------------------------------------------------ hits
## First body part a segment touches: { t (0..1), point, normal, part } or {}.
func ray(p0: Vector3, p1: Vector3) -> Dictionary:
	var best_t := INF
	var best := -1
	var best_n := Vector3.ZERO
	for i in parts.size():
		var m := meshes[i]
		if m == null or not m.is_visible_in_tree():
			continue
		var xf := m.global_transform
		var inv := xf.affine_inverse()
		var a := inv * p0
		var d := inv * p1 - a
		var h := half[i]
		var tmin := 0.0
		var tmax := 1.0
		var n := Vector3.ZERO
		var miss := false
		for ax in 3:
			if absf(d[ax]) < 1e-9:
				if a[ax] < -h[ax] or a[ax] > h[ax]:
					miss = true
					break
				continue
			var t1 := (-h[ax] - a[ax]) / d[ax]
			var t2 := (h[ax] - a[ax]) / d[ax]
			var sgn := -1.0
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
				sgn = 1.0
			if t1 > tmin:
				tmin = t1
				n = Vector3.ZERO
				n[ax] = sgn
			tmax = minf(tmax, t2)
			if tmin > tmax:
				miss = true
				break
		if miss or tmin >= best_t:
			continue
		best_t = tmin
		best = i
		best_n = (xf.basis * n).normalized() if n != Vector3.ZERO else -(p1 - p0).normalized()
	if best < 0:
		return {}
	return { "t": best_t, "point": p0.lerp(p1, best_t), "normal": best_n, "part": parts[best] }
