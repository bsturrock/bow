extends SceneTree
## Bakes the Mixamo zombie clips (assets/src/mixamo — licensed source files, kept out of git) onto the
## box zombie rig and writes assets/anims/zombie_clips.json for ZombieClips.
##   godot --headless --path. -s res://tools/bake_zombie_clips.gd [-- name ...]
## Given clip names, bakes only those and merges them into the JSON as it is (the rest's FBX can be elsewhere: the
## zombies' own were on the Mac when Edmund's came, 2026-12-07).
## Walk loops are made in place (forward travel removed). Each frame also stores how fast the planted
## sole sweeps backward under the box rig's own legs, so playback can advance by distance travelled
## and keep that foot still; `speed` is its average. Attacks are cut to the window around the blow,
## with `hit` the moment the striking hand reaches furthest forward.

const SRC := "res://assets/src/mixamo/"
const OUT := "res://assets/anims/zombie_clips.json"
const META := "res://assets/slice/meta.json"
const FPS := 30.0
const LIFT := 0.02          # the box rig's soles sit this far above the ground at rest
const CLIPS := [
	{ "name": "walk_a", "file": "Zombie Walk.fbx", "loop": true },
	{ "name": "walk_b", "file": "Walking.fbx", "loop": true },
	{ "name": "walk_c", "file": "Walking (1).fbx", "loop": true },
	{ "name": "attack_a", "file": "Zombie Attack.fbx", "loop": false, "window": [0.15, 1.65] },
	{ "name": "attack_b", "file": "Zombie Punching.fbx", "loop": false, "window": [0.25, 2.3] },
	# Brother Edmund's own (user, 2026-12-07): his drunken pacing in the cage, and the ale drunk (the whole clip)
	{ "name": "edmund_walk", "file": "edmund/Drunk Walk.fbx", "loop": true },
	{ "name": "edmund_drink", "file": "edmund/Drinking.fbx", "loop": false, "window": [] },
	# Edmund, the Unfeeling (the user's Mixamo "Creature NPC Pack", 2026-12-07)
	{ "name": "boss_walk", "file": "creature/mutant walking.fbx", "loop": true },
	{ "name": "boss_run", "file": "creature/mutant run.fbx", "loop": true },
	{ "name": "boss_idle", "file": "creature/mutant breathing idle.fbx", "loop": true },
	{ "name": "boss_swipe", "file": "creature/mutant swiping.fbx", "loop": false, "window": [], "in_place": true },
	{ "name": "boss_jump", "file": "creature/mutant jumping.fbx", "loop": false, "window": [], "in_place": true },
	{ "name": "boss_flex", "file": "creature/mutant flexing muscles.fbx", "loop": false, "window": [], "in_place": true },
	{ "name": "boss_jump_attack", "file": "creature/mutant jump attack.fbx", "loop": false, "window": [], "in_place": true },
	{ "name": "boss_dying", "file": "creature/mutant dying.fbx", "loop": false, "window": [] },
]
# box part -> [bone, child bone]; the child sets the bone's rest direction
const MAP := {
	"head": ["Head", "HeadTop_End"],
	"armUL": ["LeftArm", "LeftForeArm"], "armLL": ["LeftForeArm", "LeftHand"],
	"armUR": ["RightArm", "RightForeArm"], "armLR": ["RightForeArm", "RightHand"],
	"legUL": ["LeftUpLeg", "LeftLeg"], "legLL": ["LeftLeg", "LeftFoot"],
	"legUR": ["RightUpLeg", "RightLeg"], "legLR": ["RightLeg", "RightFoot"],
}

var defs := {}              # part name -> meta def
var order := PackedStringArray()


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META))
	for d: Dictionary in meta.zombie.parts:
		defs[d.name] = d
		order.append(d.name)
	var out := { "fps": FPS, "parts": Array(order), "width": order.size() * 4 + 4, "clips": {} }
	var only := OS.get_cmdline_user_args()
	if not only.is_empty():
		out = JSON.parse_string(FileAccess.get_file_as_string(OUT))
	for c: Dictionary in CLIPS:
		if not only.is_empty() and not only.has(String(c.name)):
			continue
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

	# source leg (hip socket to sole) against the box rig's 0.93 m
	var src_leg: float = (rest_pos.call("LeftUpLeg") - rest_pos.call("LeftLeg")).length() \
		+ (rest_pos.call("LeftLeg") - rest_pos.call("LeftFoot")).length() + (rest_pos.call("LeftFoot") as Vector3).y
	var thigh := -float(defs.legLL.joint[1])
	var shin := -(float(defs.legLL.offset[1]) - float(defs.legLL.size[1]) * 0.5)
	var scale := (thigh + shin) / src_leg
	var fixes := {}
	for p: String in MAP:
		var dir := Vector3.UP if p == "head" else Vector3.DOWN
		fixes[p] = Retarget.fix(dir, rest_pos.call(MAP[p][1]) - rest_pos.call(MAP[p][0]))
	var sockets := {}
	for p in ["legUL", "legUR"]:
		var j: Array = defs[p].joint
		sockets[p] = Vector3(j[0], j[1], j[2])

	var loop: bool = c.loop
	var t0 := 0.0
	var t1 := anim.length
	if not loop and not (c.window as Array).is_empty():
		t0 = float(c.window[0])
		t1 = float(c.window[1])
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
	var reach := -INF
	var hit := -1.0
	var hip_y := Vector2(INF, -INF)
	for t in times:
		ap.seek(t, true)
		var hips: Vector3 = pos.call("Hips")
		var torso := Retarget.torso(hips, pos.call("Neck"), pos.call("LeftArm") - pos.call("RightArm"),
			pos.call("LeftUpLeg") - pos.call("RightUpLeg"))
		var world := { "torso": torso }
		for p: String in MAP:
			world[p] = Retarget.follow(basis.call(MAP[p][0]), rest_basis.call(MAP[p][0]), fixes[p])
		var y := Retarget.hip_height(torso, [
			[sockets.legUL, world.legUL, world.legLL], [sockets.legUR, world.legUR, world.legLR]], thigh, shin, LIFT)
		hip_y = Vector2(minf(hip_y.x, y), maxf(hip_y.y, y))
		# hips sway about the line of travel (loops) or move from where the window starts (attacks)
		var k := (t - t0) / (t1 - t0)
		var base := hips0.lerp(hips1, k) if loop else hips0
		var off := (hips - base) * scale
		for p in order:
			var parent: String = defs[p].parent
			var q := Retarget.local(world[parent] if parent != "" else Basis(), world[p])
			frames.append_array([_r(q.x), _r(q.y), _r(q.z), _r(q.w)])
		if bool(c.get("in_place", false)):   # (where it goes, the game moves him: Edmund)
			off = Vector3.ZERO
		var hip := Vector3(off.x, y, off.z)
		soles.append([hip + torso * sockets.legUL + world.legUL * Vector3(0, -thigh, 0) + world.legLL * Vector3(0, -shin, 0),
			hip + torso * sockets.legUR + world.legUR * Vector3(0, -thigh, 0) + world.legLR * Vector3(0, -shin, 0)])
		frames.append_array([_r(off.x), _r(y), _r(off.z), 0.0])
		if not loop:
			var front := maxf((pos.call("LeftHand") as Vector3).z, (pos.call("RightHand") as Vector3).z) - hips0.z
			if front > reach:
				reach = front
				hit = t - t0
	var speed := 0.0
	if loop:
		# backward sweep of the planted (lower) sole, frame to frame, smoothed and kept sane
		var travel := Vector2(hips1.x - hips0.x, hips1.z - hips0.z).length() * scale / (t1 - t0)
		var dt := (t1 - t0) / n
		var raw: Array[float] = []
		for i in n:
			var s0: Array = soles[(i - 1 + n) % n]
			var s1: Array = soles[(i + 1) % n]
			var cur: Array = soles[i]
			var lo := 0 if (cur[0] as Vector3).y < (cur[1] as Vector3).y else 1
			var v := -((s1[lo] as Vector3).z - (s0[lo] as Vector3).z) / (2.0 * dt)
			# (an "in place" download has no travel to bound it by: then only kept sane)
			raw.append(clampf(v, travel * 0.35, travel * 2.5) if travel > 0.05 else clampf(v, 0.0, 3.0))
		var w := order.size() * 4 + 4
		for i in n:
			var acc := 0.0
			for k in range(-2, 3):
				acc += raw[(i + k + n) % n]
			var v := acc / 5.0
			frames[i * w + w - 1] = _r(v)
			speed += v / n
	print("%-9s %-20s frames %3d  len %.2f s  speed %.2f m/s (hips %.2f)  hit %.2f  hip y %.2f..%.2f" % [
		c.name, c.file, n, t1 - t0, speed, Vector2(hips1.x - hips0.x, hips1.z - hips0.z).length() * scale / (t1 - t0) if loop else 0.0,
		hit, hip_y.x, hip_y.y])
	root.queue_free()
	return { "loop": loop, "length": _r(t1 - t0), "speed": _r(speed), "hit": _r(hit), "frames": frames }


func _r(v: float) -> float:
	return snappedf(v, 0.0001)
