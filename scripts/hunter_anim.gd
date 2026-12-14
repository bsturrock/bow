class_name HunterAnim
extends RefCounted

const SETS := {
	"walk": ["walk_f", "walk_l", "walk_b", "walk_r"],
	"jog": ["run_f", "run_l", "run_b", "run_r"],
	"run": ["run_f", "run_l", "run_b", "run_r"],
	"sprint": ["run_f", "run_l", "run_b", "run_r"],
	"aim": ["aim_f", "aim_l", "aim_b", "aim_r"],
}
const UPRIGHT := { "walk": "upright_jog", "jog": "upright_jog", "run": "upright_run", "sprint": "upright_sprint",
	"idle": "upright_idle" }
const UPPER := ["torso", "head", "armUL", "armLL", "armUR", "armLR", "handL"]
const ARMS := ["armUL", "armLL", "armUR", "armLR", "handL"]
const BOW_CARRY := 0.5
const BOW_CARRY_OUT := 0.7
const BOW_SWING := 0.4
const FULL_DRAW_AT := 0.0
const BOW_AT_FULL_DRAW := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const LEGS := ["legUL", "legLL", "legUR", "legLR"]
const RATE := 1.35
const STRIDE := 1.15
const JOG_FROM := 1.4
const JOG_AT := 2.0
const RUN_FROM := 2.4
const RUN_AT := 3.0
const SPRINT_FROM := 4.0
const SPRINT_AT := 4.8
const AIM_RUN_FROM := 1.5
const AIM_RUN_AT := 2.3
const LIFT := 0.04
const RECOIL_T := 0.2
const RECOIL_PLAYED := 2.0 / 3.0
const HIP_RISE := 1.2

var clips: ZombieClips
var rest := {}
var parents := {}
var leg := 0.88
var phase := 0.0
var move_w := 0.0
var aim_w := 0.0
var jog_w := 0.0
var run_w := 0.0
var sprint_w := 0.0
var aim_run := 0.0
var sets := SETS.duplicate(true)
var idle := "idle"
var dir := 0.0
var stepped := 0
var _idle_t := 0.0
var _plant := -1
var _hip_y := -9.0
var _q: Array[Quaternion] = []
var last_hand := Quaternion.IDENTITY
var bow_in_hand := Quaternion.IDENTITY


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
		var h: Quaternion = sample("aim", FULL_DRAW_AT).handL
		bow_in_hand = h.inverse() * BOW_AT_FULL_DRAW.get_rotation_quaternion()
	return self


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


func _carry(pose: Dictionary) -> void:
	if not pose.has("handL"):
		return
	var f: Vector3 = (pose.torso as Quaternion) * Vector3.BACK
	var heading := Quaternion(Vector3.UP, atan2(f.x, f.z))
	var length := heading * Vector3(0, -sin(BOW_CARRY), cos(BOW_CARRY))
	var up := Vector3(0, cos(BOW_CARRY), sin(BOW_CARRY))
	var string := heading * (up * cos(BOW_CARRY_OUT) + Vector3.RIGHT * sin(BOW_CARRY_OUT))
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


func _free_weights(free: float) -> Dictionary:
	return { "walk": free * (1.0 - jog_w) * (1.0 - run_w), "jog": free * jog_w * (1.0 - run_w), "run": free * run_w * (1.0 - sprint_w),
		"sprint": free * run_w * sprint_w }


func _body(ph: float, stride: float, ws: Dictionary, lws: Dictionary) -> Dictionary:
	var pose: Dictionary = _moving(ph, stride, ws)[0]
	if _same_weights(ws, lws):
		return pose
	var legs: Dictionary = _moving(ph, stride, lws)[0]
	for p: String in LEGS + ["hip"]:
		pose[p] = legs[p]
	return pose


func _same_weights(a: Dictionary, b: Dictionary) -> bool:
	for s: String in a:
		if absf(float(a[s]) - float(b[s])) >= 0.001:
			return false
	return true


func _soles(pose: Dictionary) -> Array:
	var thigh := -float((rest["legLL"] as Vector3).y)
	var s: Array = []
	for side: Array in [["legUL", "legLL"], ["legUR", "legLR"]]:
		s.append((pose.torso as Quaternion) * (rest[side[0]] as Vector3) + (pose[side[0]] as Quaternion) * Vector3(0, -thigh, 0)
			+ (pose[side[1]] as Quaternion) * Vector3(0, -(leg - thigh), 0))
	return [s[0], s[1], 0 if (s[0] as Vector3).y < (s[1] as Vector3).y else 1]


func update(dt: float, facing: float, step: Vector2, sprinting: bool, aiming: bool, reload: float, since_shot: float,
		aim_arms := true) -> Dictionary:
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
	var arms_w := aim_w if aim_arms else 0.0
	var ws := _free_weights(1.0 - arms_w)
	ws.aim = arms_w
	var lws := _free_weights(1.0 - aim_w)
	lws.run += aim_w * aim_run
	lws.aim = aim_w * (1.0 - aim_run)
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
	_idle_t += dt
	var aim_still := sample("aim", FULL_DRAW_AT)
	var still := blend(sample(idle, _idle_t), aim_still, arms_w)
	if not aim_arms:
		still = blend(still, aim_still, aim_w, LEGS + ["hip"])
	var pose := blend(still, moving, move_w)
	if reload >= 0.0:
		var w := smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.88, 1.0, reload))
		pose = blend(pose, sample("draw", lerpf(0.12, 1.0, reload) * float(clips.info("draw").length)), w, UPPER)
	var recoil := maxf(since_shot / RECOIL_T, reload / HunterRig.NOCK_AT)
	if recoil < 1.0 and aim_w > 0.3:
		pose = blend(pose, sample("recoil", recoil * RECOIL_PLAYED * float(clips.info("recoil").length)), sin(PI * recoil), UPPER)
	var s := _soles(pose)
	var low: int = s[2]
	var sway: Vector3 = pose.hip
	var air := sway.y * clampf(sp / maxf(m.x, 0.1), 0.0, 1.0) ** 2
	var want := LIFT - (s[low] as Vector3).y + air
	_hip_y = want if _hip_y < -1.0 or want < _hip_y else minf(want, _hip_y + HIP_RISE * dt)
	pose.hip = Vector3(sway.x, _hip_y, sway.z)
	last_hand = pose.get("handL", Quaternion.IDENTITY)
	stepped = 1 if low != _plant and _plant >= 0 and sp > 0.3 else 0
	_plant = low
	return pose
