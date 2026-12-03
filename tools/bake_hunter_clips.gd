extends SceneTree
## Bakes the user's Mixamo Pro Longbow Pack (assets/src/mixamo/hunter/pack: licensed source files, kept out of
## git) onto the hunter's box rig, every part, and writes assets/anims/hunter_clips.json, read with ZombieClips
## like the zombies' (tools/bake_zombie_clips.gd, whose maths this follows).
##   godot --headless --path . -s res://tools/bake_hunter_clips.gd
## The pack is full-body and side-on (an archer at the line: the hips turned 60-85 degrees, the bow arm
## pointing ahead, +z): HunterRig plays it whole with the body facing the mouse, so nothing is turned here.
## Loops are made in place (their travel removed). Each loop frame stores how fast the planted sole sweeps
## under the body and which foot is planted (0 left, 1 right); every loop starts as the left foot comes down,
## so loops blended together step together. `dir`: the way a loop travels (rad from ahead, + his left).
## The hip slot's y is the clip's "air": how far its own hips ride above the height that puts the lower sole on
## the ground (a run's flight, both feet up), 0 with a foot down; HunterAnim adds it to that height. Without
## it a run sank as a foot came down and jumped as it landed (user: "jerky when feet land").
## Besides the rig's parts, "handL": the left hand's own orientation (in the rig's frame), the bow's mount (the
## forearm alone left it lying flat or with its string outside his arm: user).

const SRC := "res://assets/src/mixamo/hunter/pack/"
const OUT := "res://assets/anims/hunter_clips.json"
const META := "res://assets/slice/meta.json"
const FPS := 30.0
const LIFT := 0.04          # the hunter's soles sit this far above the ground at rest (torso 0.92, legs 0.88)
const CLIPS := [
	{ "name": "idle", "file": "standing idle 01.fbx", "loop": true, "still": true },
	{ "name": "aim", "file": "standing aim overdraw.fbx", "loop": true, "still": true },
	{ "name": "recoil", "file": "standing aim recoil.fbx", "loop": false },
	{ "name": "draw", "file": "standing draw arrow.fbx", "loop": false },
	{ "name": "walk_f", "file": "standing walk forward.fbx", "loop": true },
	# the user's plain upright clips (the pack's walk was "too crouched"), whole: HunterAnim.UPRIGHT
	{ "name": "upright_jog", "file": "upright jog forward.fbx", "loop": true },   # slow, and walking
	{ "name": "upright_run", "file": "upright run forward.fbx", "loop": true },   # his 3.2
	{ "name": "upright_sprint", "file": "upright sprint forward.fbx", "loop": true },   # the user's Fast Run (2026-12-02): the sprint
	{ "name": "upright_idle", "file": "upright idle.fbx", "loop": true, "still": true },
	{ "name": "walk_b", "file": "standing walk back.fbx", "loop": true },
	{ "name": "walk_l", "file": "standing walk left.fbx", "loop": true },
	{ "name": "walk_r", "file": "standing walk right.fbx", "loop": true },
	{ "name": "aim_f", "file": "standing aim walk forward.fbx", "loop": true },
	{ "name": "aim_b", "file": "standing aim walk back.fbx", "loop": true },
	{ "name": "aim_l", "file": "standing aim walk left.fbx", "loop": true },
	{ "name": "aim_r", "file": "standing aim walk right.fbx", "loop": true },
	{ "name": "run_f", "file": "standing run forward.fbx", "loop": true },
	{ "name": "run_b", "file": "standing run back.fbx", "loop": true },
	{ "name": "run_l", "file": "standing run left.fbx", "loop": true },
	{ "name": "run_r", "file": "standing run right.fbx", "loop": true },
]
const MAP := {
	"head": ["Head", "HeadTop_End"],
	"armUL": ["LeftArm", "LeftForeArm"], "armLL": ["LeftForeArm", "LeftHand"],
	"armUR": ["RightArm", "RightForeArm"], "armLR": ["RightForeArm", "RightHand"],
	"legUL": ["LeftUpLeg", "LeftLeg"], "legLL": ["LeftLeg", "LeftFoot"],
	"legUR": ["RightUpLeg", "RightLeg"], "legLR": ["RightLeg", "RightFoot"],
}

var parents := {}           # part -> parent part ("" the torso)
var rests := {}             # part -> rest position under its parent
var order := PackedStringArray()
var thigh := 0.42
var shin := 0.46


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META))
	for r: Dictionary in meta.rig:
		parents[r.name] = String(r.parent)
		rests[r.name] = Vector3(r.rest[0], r.rest[1], r.rest[2])
		order.append(r.name)
	thigh = -float(rests.legLL.y)
	shin = float(meta.hunterLeg) - thigh
	order.append("handL")
	parents["handL"] = ""   # stored as it is in the rig's frame, not under the forearm
	var out := { "fps": FPS, "parts": Array(order), "width": order.size() * 4 + 5, "clips": {} }
	for c: Dictionary in CLIPS:
		var baked := _bake(c)
		if baked.is_empty():
			quit(1)
			return
		out.clips[c.name] = baked
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", false))
	f.close()
	print("wrote ", OUT)
	quit(0)


func _bake(c: Dictionary) -> Dictionary:
	var doc := FBXDocument.new()
	var st := FBXState.new()
	var path := ProjectSettings.globalize_path(SRC + String(c.file))
	if doc.append_from_file(path, st) != OK:
		push_error("can't read " + path)
		return {}
	var root: Node3D = doc.generate_scene(st)
	get_root().add_child(root)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play("mixamo_com")
	var anim := ap.get_animation("mixamo_com")
	var xf := sk.global_transform
	var bone := func(n: String) -> int: return sk.find_bone("mixamorig_" + n)
	var rest_pos := func(n: String) -> Vector3: return xf * sk.get_bone_global_rest(bone.call(n)).origin
	var rest_basis := func(n: String) -> Basis: return xf.basis * sk.get_bone_global_rest(bone.call(n)).basis
	var pos := func(n: String) -> Vector3: return xf * sk.get_bone_global_pose(bone.call(n)).origin
	var basis := func(n: String) -> Basis: return xf.basis * sk.get_bone_global_pose(bone.call(n)).basis

	var src_leg: float = (rest_pos.call("LeftUpLeg") - rest_pos.call("LeftLeg")).length() \
		+ (rest_pos.call("LeftLeg") - rest_pos.call("LeftFoot")).length() + (rest_pos.call("LeftFoot") as Vector3).y
	var scale := (thigh + shin) / src_leg
	var fixes := {}
	for p: String in MAP:
		var dir := Vector3.UP if p == "head" else Vector3.DOWN
		fixes[p] = Retarget.fix(dir, rest_pos.call(MAP[p][1]) - rest_pos.call(MAP[p][0]))
	var sockets := { "legUL": rests.legUL, "legUR": rests.legUR }

	var loop: bool = c.loop
	var t0 := 0.0
	var t1 := anim.length
	var n := int(round((t1 - t0) * FPS))
	if not loop:
		n += 1
	var times: Array[float] = []
	for i in n:
		times.append(t0 + (t1 - t0) * i / (n if loop else n - 1))
	ap.seek(t0, true)
	var hips0: Vector3 = pos.call("Hips")
	ap.seek(t1, true)
	var hips1: Vector3 = pos.call("Hips")

	var frames: Array = []
	var soles: Array = []           # per frame [left, right] in root space
	var lifts: Array[float] = []    # per frame: the clip's own hip height (scaled) over the lower-sole one
	var hip_y := Vector2(INF, -INF)
	for t in times:
		ap.seek(t, true)
		var hips: Vector3 = pos.call("Hips")
		var torso := Retarget.torso(hips, pos.call("Neck"), pos.call("LeftArm") - pos.call("RightArm"),
			pos.call("LeftUpLeg") - pos.call("RightUpLeg"))
		var world := { "torso": torso, "handL": (basis.call("LeftHand") as Basis).orthonormalized() }
		for p: String in MAP:
			world[p] = Retarget.follow(basis.call(MAP[p][0]), rest_basis.call(MAP[p][0]), fixes[p])
		var y := Retarget.hip_height(torso, [
			[sockets.legUL, world.legUL, world.legLL], [sockets.legUR, world.legUR, world.legLR]], thigh, shin, LIFT)
		hip_y = Vector2(minf(hip_y.x, y), maxf(hip_y.y, y))
		lifts.append(hips.y * scale - y)
		var k := (t - t0) / (t1 - t0)
		var base := hips0.lerp(hips1, k) if loop else hips0
		var off := (hips - base) * scale
		for p in order:
			var parent: String = parents[p]
			var q := Retarget.local(world[parent] if parent != "" else Basis(), world[p])
			frames.append_array([_r(q.x), _r(q.y), _r(q.z), _r(q.w)])
		var hip := Vector3(off.x, y, off.z)
		soles.append([hip + torso * sockets.legUL + world.legUL * Vector3(0, -thigh, 0) + world.legLL * Vector3(0, -shin, 0),
			hip + torso * sockets.legUR + world.legUR * Vector3(0, -thigh, 0) + world.legLR * Vector3(0, -shin, 0)])
		frames.append_array([_r(off.x), _r(y), _r(off.z), 0.0, 0.0])
	var w := order.size() * 4 + 5
	var speed := 0.0
	var sweep := Vector2.ZERO
	var most_air := 0.0
	for i in n:
		frames[i * w + order.size() * 4 + 1] = 0.0
	if loop and not c.get("still", false):
		# the air: over the clip's lift with a foot down (the 10th percentile: higher, the frames under it were
		# pushed up to the ground and a sprint popped as a foot landed), never under the ground
		var sorted := lifts.duplicate()
		sorted.sort()
		var base: float = sorted[int(n * 0.1)]
		for i in n:
			var a := maxf(0.0, lifts[i] - base)
			frames[i * w + order.size() * 4 + 1] = _r(a)
			most_air = maxf(most_air, a)
		# the planted (lower) sole's speed under the body, frame to frame, smoothed; and which foot it is
		var dt := (t1 - t0) / n
		var raw: Array[float] = []
		for i in n:
			var s0: Array = soles[(i - 1 + n) % n]
			var s1: Array = soles[(i + 1) % n]
			var cur: Array = soles[i]
			var lo := 0 if (cur[0] as Vector3).y < (cur[1] as Vector3).y else 1
			var v3: Vector3 = ((s1[lo] as Vector3) - (s0[lo] as Vector3)) / (2.0 * dt)
			var v := Vector2(v3.x, v3.z)
			sweep += v / n
			raw.append(clampf(v.length(), 0.2, 8.0))
			frames[i * w + w - 1] = float(lo)
		for i in n:
			var acc := 0.0
			for kk in range(-2, 3):
				acc += raw[(i + kk + n) % n]
			var v := acc / 5.0
			frames[i * w + w - 2] = _r(v)
			speed += v / n
		# start the loop as the left foot comes down
		var start := 0
		for i in n:
			if int(frames[i * w + w - 1]) == 0 and int(frames[((i - 1 + n) % n) * w + w - 1]) == 1:
				start = i
				break
		frames = frames.slice(start * w) + frames.slice(0, start * w)
	var dir := atan2(-sweep.x, -sweep.y) if sweep.length() > 0.05 else 0.0
	print("%-7s %-32s frames %3d  len %.2f s  foot speed %.2f m/s  goes %4.0f deg  hip y %.2f..%.2f  air to %.3f" % [
		c.name, c.file, n, t1 - t0, speed, rad_to_deg(dir), hip_y.x, hip_y.y, most_air])
	root.queue_free()
	return { "loop": loop, "length": _r(t1 - t0), "speed": _r(speed), "hit": -1.0, "dir": _r(dir), "frames": frames }


func _r(v: float) -> float:
	return snappedf(v, 0.0001)
