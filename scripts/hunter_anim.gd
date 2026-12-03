class_name HunterAnim
extends RefCounted
## The hunter's whole body from the user's Mixamo Pro Longbow Pack (tools/bake_hunter_clips.gd), played as
## made: side-on, the bow arm pointing ahead, the body facing the mouse (user: "full body animation but
## facing direction dictated by the mouse, which decides if it's forward walk or sideways/backwards").
##
## Locomotion: four sets of four directional loops (walk, jog, run, aim walk), the two either side of the way
## he goes (against where he faces) blended, each turned the last few degrees to go his way. Not aiming he
## faces the way he walks (Player.deliberate), so that's mostly the loop ahead, and those are the user's plain
## upright clips (UPRIGHT; the pack's were "too crouched"), whole, arms and all, the bow carried in the left
## fist (_carry): walk, jog, run (his 3.2) and sprint (the user's Fast Run), by speed. Aiming, the aim walks, their legs going over
## to the runs' as he goes faster (right-click barely slows him now). Standing, the upright idle (the pack's
## idle's arms) or the aim hold. All loops share one phase (each starts as the left foot comes down),
## moved on by however fast the planted sole sweeps under him on the legs as posed, so it stays put; strides
## widen a little when he's faster than the clips. The hips sit so the lower sole is on the ground.
## Over that, the upper body (torso, head, arms): the draw as he reloads, the recoil just after a shot.
## `update` returns each part's orientation in the rig's frame (+z ahead) and the hip pivot's place.

const SETS := {
	"walk": ["walk_f", "walk_l", "walk_b", "walk_r"],   # anticlockwise, by the way each goes
	"jog": ["run_f", "run_l", "run_b", "run_r"],         # the pack has no jog: its runs to the sides
	"run": ["run_f", "run_l", "run_b", "run_r"],
	"sprint": ["run_f", "run_l", "run_b", "run_r"],      # ahead, the user's Fast Run (UPRIGHT)
	"aim": ["aim_f", "aim_l", "aim_b", "aim_r"],
}
## The user's upright clips, where they're baked: each set's loop ahead, and the idle. They swing their own
## arms (the pack's, borrowed, hung stiff and tucked: user, "regular walk and run is not ideal")
## (the first walk the user sent turned out a gunman's, its chest 45 degrees round and its arms up: the
## jog, slowed, walks)
const UPRIGHT := { "walk": "upright_jog", "jog": "upright_jog", "run": "upright_run", "sprint": "upright_sprint",
	"idle": "upright_idle" }
const UPPER := ["torso", "head", "armUL", "armLL", "armUR", "armLR", "handL"]
const ARMS := ["armUL", "armLL", "armUR", "armLR", "handL"]
const BOW_CARRY := 0.5          # rad the bow carried at his side dips its front end (_carry)
const BOW_CARRY_OUT := 0.7      # rad it rolls its string out from on top, clear of his forearm (user: through his arm)
const BOW_SWING := 0.4          # and how much of the forearm's swing it follows
## How the bow sits in the left hand: at full draw (the aim hold) upright, its string toward him (+y back
## along the arrow), its belly to his left
const BOW_AT_FULL_DRAW := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const LEGS := ["legUL", "legLL", "legUR", "legLR"]
const RATE := 1.35              # a loop plays up to this much faster than made before its stride widens
const STRIDE := 1.15            # and its stride widens up to this much, the thighs only (the knees too bent
                                # them backwards; 1.4 had him lunging, his hips sinking: user, "run animation
                                # is not working well at all"), then it steps quicker
const JOG_FROM := 1.4           # m/s: walk becomes jog between these (the jog's 1.85 as made)
const JOG_AT := 2.0
const RUN_FROM := 2.4           # and jog run: his 3.2 runs (the Standard Run's 2.78, near as made); the
const RUN_AT := 3.0             # sprint, the user's Fast Run (3.70 as made) from these up
const SPRINT_FROM := 4.0        # (his sprint 5.6: the run quickened that far had him lunging)
const SPRINT_AT := 4.8
const AIM_RUN_FROM := 1.5       # aiming, the legs go from the aim walks' to the runs' between these
const AIM_RUN_AT := 2.3
const LIFT := 0.04              # his soles stand this far up (hips 0.92 over 0.88 of leg at rest)
const RECOIL_T := 0.3           # s after a shot the recoil plays over the upper body
const HIP_RISE := 1.2           # m/s the hips may rise at most (a landing pushed them up 5 cm a frame)

var clips: ZombieClips
var rest := {}                  # part -> rest position under its parent (meta.rig)
var parents := {}               # part -> parent ("" the torso)
var leg := 0.88
var phase := 0.0                # 0..1 round every loop together
var move_w := 0.0               # 0 standing .. 1 on the move
var aim_w := 0.0                # 0 bow down .. 1 aiming
var jog_w := 0.0                # 0 walking .. 1 jogging
var run_w := 0.0                # 0 walking or jogging .. 1 running
var sprint_w := 0.0             # of the running, 0 the run .. 1 the sprint
var aim_run := 0.0              # aiming: 0 the aim walks' legs .. 1 the runs'
var sets := SETS.duplicate(true)
var idle := "idle"
var dir := 0.0                  # the way he last moved against where he faces (rad, 0 ahead, + his left)
var stepped := 0                # feet down this frame (footsteps)
var _idle_t := 0.0
var _aim_t := 0.0
var _plant := -1
var _hip_y := -9.0              # the hips' height last frame (-9: none yet)
var _q: Array[Quaternion] = []
var last_hand := Quaternion.IDENTITY   # the left hand's orientation in the last pose
var bow_in_hand := Quaternion.IDENTITY   # the bow against the left hand ("handL"), set from the aim hold


func setup(clips_: ZombieClips, rig: Array, hunter_leg: float) -> HunterAnim:
	clips = clips_
	leg = hunter_leg
	for r: Dictionary in rig:
		rest[r.name] = Vector3(r.rest[0], r.rest[1], r.rest[2])
		parents[r.name] = String(r.parent)
	_q.resize(clips.parts.size())
	clips.widen_only(["legUL", "legUR"])
	for s: String in UPRIGHT:
		if clips.has(UPRIGHT[s]):
			if s == "idle":
				idle = UPRIGHT[s]
			else:
				(sets[s] as Array)[0] = UPRIGHT[s]
	if clips.index("handL") >= 0:
		var h: Quaternion = sample("aim", 0.0).handL
		bow_in_hand = h.inverse() * BOW_AT_FULL_DRAW.get_rotation_quaternion()
	return self


## Clip `name` at time t, its stride widened by `stride`, turned `yaw` about the vertical: each part's
## orientation in the rig's frame, and the hip's sway.
func sample(name: String, t: float, stride := 1.0, yaw := 0.0) -> Dictionary:
	var hip := clips.sample_into(name, t, stride, _q)
	var y := Quaternion(Vector3.UP, yaw)
	var out := {}
	for i in clips.parts.size():
		var p := clips.parts[i]
		var par: String = parents.get(p, "")
		out[p] = (out[par] as Quaternion) * _q[i] if par != "" else y * _q[i]
	out.hip = y * hip
	if UPRIGHT.values().has(name):
		_carry(out)
	return out


## The bow carried in his left hand as a hanging hand grips it: through the fist, so running ahead and back,
## its front end dipped, its string on top and its belly facing down, alongside him (user: "facing down in
## idle - consider where the bow is being gripped", "more parallel with body"), swinging with the forearm.
func _carry(pose: Dictionary) -> void:
	if not pose.has("handL"):
		return
	var f: Vector3 = (pose.torso as Quaternion) * Vector3.BACK
	var heading := Quaternion(Vector3.UP, atan2(f.x, f.z))   # his heading, not his lean
	var length := heading * Vector3(0, -sin(BOW_CARRY), cos(BOW_CARRY))   # its top limb ahead, dipped
	# the string's side: up, rolled out to his left about the bow's length so it clears the forearm over the fist
	var up := Vector3(0, cos(BOW_CARRY), sin(BOW_CARRY))
	var string := heading * (up * cos(BOW_CARRY_OUT) + Vector3.RIGHT * sin(BOW_CARRY_OUT))
	# the forearm's swing ahead and back only (across, it swung the bow over his legs)
	var fore := heading.inverse() * ((pose.armLL as Quaternion) * Vector3.DOWN)
	var swing := Quaternion(heading * Vector3.RIGHT, -BOW_SWING * atan2(fore.z, -fore.y))
	pose.handL = swing * Basis(string.cross(length), string, length).get_rotation_quaternion() * bow_in_hand.inverse()


static func blend(a: Dictionary, b: Dictionary, k: float, parts: Array = []) -> Dictionary:
	if k <= 0.0:
		return a
	if k >= 1.0 and parts.is_empty():
		return b
	var out := a.duplicate()
	for p: String in (parts if not parts.is_empty() else a.keys()):
		if p == "hip":
			out.hip = (a.hip as Vector3).lerp(b.hip, k)
		elif b.has(p):
			out[p] = (a[p] as Quaternion).slerp(b[p], k)
	return out


## One set's pose at phase `ph`: the two loops either side of `dir`, each turned to go his way, the nearer
## having it (crossfading round the half-way turn). Also the set's pace and cycle length: [pose, speed, length].
func _set_pose(set_name: String, ph: float, stride: float) -> Array:
	var names: Array = sets[set_name]
	var best := 0
	var best_gap := TAU
	for i in names.size():
		var gap := fposmod(dir - float(clips.info(names[i]).dir), TAU)
		if gap < best_gap:
			best_gap = gap
			best = i
	var a := String(names[best])
	var b := String(names[(best + 1) % names.size()])
	var da := float(clips.info(a).dir)
	var db := float(clips.info(b).dir)
	var span := fposmod(db - da, TAU)
	var k := smoothstep(0.38, 0.62, clampf(best_gap / maxf(span, 1e-3), 0.0, 1.0))
	var ia := clips.info(a)
	var ib := clips.info(b)
	var pa := sample(a, ph * float(ia.length), stride, wrapf(dir - da, -PI, PI))
	var pb := sample(b, ph * float(ib.length), stride, wrapf(dir - db, -PI, PI)) if k > 0.0 else pa
	return [blend(pa, pb, k), lerpf(float(ia.speed), float(ib.speed), k), lerpf(float(ia.length), float(ib.length), k)]


## The moving pose at phase `ph` (every set by its weight), its pace and cycle length.
func _moving(ph: float, stride: float, ws: Dictionary) -> Array:
	var pose := {}
	var speed := 0.0
	var length := 0.0
	var total := 0.0
	for s: String in ws:
		var w: float = ws[s]
		if w <= 0.001:
			continue
		var r := _set_pose(s, ph, stride)
		pose = r[0] if pose.is_empty() else blend(pose, r[0], w / (total + w))
		total += w
		speed += w * float(r[1])
		length += w * float(r[2])
	return [pose, speed / maxf(total, 1e-3), length / maxf(total, 1e-3)]


## The sets' blended pace and cycle length (m/s, s) for the way he's going, without posing anything.
func _pace(ws: Dictionary) -> Vector2:
	var out := Vector2.ZERO
	var total := 0.0
	for set_name: String in ws:
		var w: float = ws[set_name]
		if w <= 0.001:
			continue
		var names: Array = sets[set_name]
		var best := 0
		var best_gap := TAU
		for i in names.size():
			var gap := fposmod(dir - float(clips.info(names[i]).dir), TAU)
			if gap < best_gap:
				best_gap = gap
				best = i
		var ia := clips.info(names[best])
		var ib := clips.info(names[(best + 1) % names.size()])
		var k := smoothstep(0.38, 0.62, clampf(best_gap / maxf(fposmod(float(ib.dir) - float(ia.dir), TAU), 1e-3), 0.0, 1.0))
		out += w * Vector2(lerpf(float(ia.speed), float(ib.speed), k), lerpf(float(ia.length), float(ib.length), k))
		total += w
	return out / maxf(total, 1e-3)


## The moving pose at phase `ph`: the upper body by the sets' weights `ws`, the legs and hips by `lws` (aiming
## fast, the runs').
func _body(ph: float, stride: float, ws: Dictionary, lws: Dictionary) -> Dictionary:
	var pose: Dictionary = _moving(ph, stride, ws)[0]
	if absf(float(lws.aim) - float(ws.aim)) < 0.001:
		return pose
	var legs: Dictionary = _moving(ph, stride, lws)[0]
	for p: String in LEGS + ["hip"]:
		pose[p] = legs[p]
	return pose


## The soles (left, right) from the hip pivot, and which is lower.
func _soles(pose: Dictionary) -> Array:
	var thigh := -float((rest["legLL"] as Vector3).y)
	var s: Array = []
	for side: Array in [["legUL", "legLL"], ["legUR", "legLR"]]:
		s.append((pose.torso as Quaternion) * (rest[side[0]] as Vector3) + (pose[side[0]] as Quaternion) * Vector3(0, -thigh, 0)
			+ (pose[side[1]] as Quaternion) * Vector3(0, -(leg - thigh), 0))
	return [s[0], s[1], 0 if (s[0] as Vector3).y < (s[1] as Vector3).y else 1]


## The whole body this frame. `step`: how far he moved (x, z in the world), `aiming`: the bow up (held aim,
## a shot just loosed or the trigger down), `reload`: 0..1 through nocking the next arrow (-1 none),
## `since_shot`: s since the last shot.
func update(dt: float, facing: float, step: Vector2, sprinting: bool, aiming: bool, reload: float, since_shot: float) -> Dictionary:
	var sp := step.length() / dt if dt > 0.0 else 0.0
	var lv := Vector3(step.x, 0, step.y).rotated(Vector3.UP, -facing)
	if lv.length() > 1e-5:
		dir = atan2(lv.x, lv.z)
	var ease := func(cur: float, to: float, rate: float) -> float: return cur + (to - cur) * (1.0 - exp(-dt * rate))
	aim_w = ease.call(aim_w, 1.0 if aiming and not sprinting else 0.0, 10.0)
	jog_w = ease.call(jog_w, smoothstep(JOG_FROM, JOG_AT, sp), 6.0)
	run_w = ease.call(run_w, 1.0 if sprinting else smoothstep(RUN_FROM, RUN_AT, sp), 6.0)
	sprint_w = ease.call(sprint_w, smoothstep(SPRINT_FROM, SPRINT_AT, sp) if clips.has("upright_sprint") else 0.0, 6.0)
	aim_run = ease.call(aim_run, smoothstep(AIM_RUN_FROM, AIM_RUN_AT, sp), 6.0)
	move_w = ease.call(move_w, clampf((sp - 0.1) / 0.5, 0.0, 1.0), 9.0)
	var free := 1.0 - aim_w
	var ws := { "walk": free * (1.0 - jog_w) * (1.0 - run_w), "jog": free * jog_w * (1.0 - run_w), "run": free * run_w * (1.0 - sprint_w),
		"sprint": free * run_w * sprint_w, "aim": aim_w }
	var lws := { "walk": ws.walk, "jog": ws.jog, "run": ws.run + aim_w * aim_run, "sprint": ws.sprint, "aim": aim_w * (1.0 - aim_run) }
	# the pace: stride, then the phase moved on by the planted sole's sweep on the legs as posed just here
	var m := _pace(lws)
	var stride := clampf(sp / maxf(0.1, m.x * RATE), 1.0, STRIDE)
	var dist := lv.length()
	if dist > 1e-5:
		var per_cycle := maxf(0.05, stride * m.x * m.y)
		var a: Array = _soles(_body(phase, stride, ws, lws))
		var b: Array = _soles(_body(phase + 0.01, stride, ws, lws))
		var lo: int = a[2]
		var sweep := Vector2((b[lo] as Vector3).x - (a[lo] as Vector3).x, (b[lo] as Vector3).z - (a[lo] as Vector3).z).length() / 0.01
		phase = fposmod(phase + minf(dist / maxf(sweep, per_cycle * 0.4), 2.5 * dist / per_cycle), 1.0)
	var moving := _body(phase, stride, ws, lws)
	# standing: the idle, or the aim hold, each on its own clock
	_idle_t += dt
	_aim_t += dt
	var still := blend(sample(idle, _idle_t), sample("aim", _aim_t), aim_w)
	var pose := blend(still, moving, move_w)
	# over the upper body: the draw as he nocks the next arrow, the recoil just after a shot
	if reload >= 0.0:
		var w := smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.88, 1.0, reload) * (1.0 - aim_w))
		pose = blend(pose, sample("draw", lerpf(0.12, 1.0, reload) * float(clips.info("draw").length)), w, UPPER)
	if since_shot < RECOIL_T and aim_w > 0.3:
		var k := since_shot / RECOIL_T
		pose = blend(pose, sample("recoil", k * float(clips.info("recoil").length)), sin(PI * minf(1.0, k * 1.5)), UPPER)
	# the hips: swaying as the clips do, as high as stands the lower sole on the ground, and up off it as the
	# clip's own hips are in a run's flight (its "air", the hip's y: user, "jerky when feet land" without it)
	var s := _soles(pose)
	var low: int = s[2]
	var sway: Vector3 = pose.hip
	# (slowed below its pace a loop's flight shrinks away: a slow jog floated)
	var air := sway.y * clampf(sp / maxf(m.x, 0.1), 0.0, 1.0) ** 2
	var want := LIFT - (s[low] as Vector3).y + air
	# and a landing doesn't jolt them up: they rise at most HIP_RISE (a sprint's quick feet popped them)
	_hip_y = want if _hip_y < -1.0 or want < _hip_y else minf(want, _hip_y + HIP_RISE * dt)
	pose.hip = Vector3(sway.x, _hip_y, sway.z)
	last_hand = pose.get("handL", Quaternion.IDENTITY)
	stepped = 1 if low != _plant and _plant >= 0 and sp > 0.3 else 0
	_plant = low
	return pose
