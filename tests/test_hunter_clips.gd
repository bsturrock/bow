extends RefCounted
## The hunter's legs on the user's Mixamo clips (HunterRig with `clips`): the planted foot stays put as he
## walks or sprints any way at full speed, the soles keep to the ground, a footfall each step, and standing
## still he stands straight.

var meta: Dictionary


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))


## A bare rig: a pivot per part, nested as the meta says, under a node turned to `facing`.
func _rig(facing: float) -> HunterRig:
	var rig := HunterRig.new()
	for r: Dictionary in meta.rig:
		var n := Node3D.new()
		n.position = Vector3(r.rest[0], r.rest[1], r.rest[2])
		rig.P[r.name] = n
		rig.rest[r.name] = n.position
		rig.order[r.name] = r.order
		rig.eul[r.name] = Vector3.ZERO
	for r: Dictionary in meta.rig:
		(rig.P[r.parent] as Node3D if r.parent != "" else rig).add_child(rig.P[r.name])
	rig.leg = float(meta.hunterLeg)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	rig.use_clips = true
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	rig.rotation.y = facing
	return rig


## The soles (left, right) in the world: each lower leg's pivot, down the shin.
func _soles(rig: HunterRig, shin: float) -> Array:
	return [(rig.P.legLL as Node3D).global_transform * Vector3(0, -shin, 0), (rig.P.legLR as Node3D).global_transform * Vector3(0, -shin, 0)]


func test_the_planted_foot_stays_put() -> String:
	return _walk(true)


## The old procedural gait, for comparison (prints only).
func test_procedural_gait_for_comparison() -> String:
	_walk(false)
	return ""


func _walk(clipped: bool) -> String:
	print("  %s:" % ("clips" if clipped else "procedural"))
	var shin := float(meta.hunterLeg) - 0.42
	var dt := 1.0 / 60.0
	var out := ""
	# walking every way round (forward, left, back, right, a diagonal), and sprinting forward
	for c: Array in [[Vector2(0, 1), 3.2, false], [Vector2(1, 0), 3.2, false], [Vector2(0, -1), 3.2, false],
			[Vector2(-1, 0), 3.2, false], [Vector2(0.7, 0.7), 3.2, false], [Vector2(0, 1), 5.6, true]]:
		var rig := _rig(0.0)
		rig.use_clips = clipped
		var pl := Player.new()
		pl.sprinting = c[2]
		var v: Vector2 = (c[0] as Vector2).normalized() * float(c[1])
		var slides: Array[float] = []
		var low := INF
		var high := -INF
		var steps := 0
		var last: Array = []
		for i in 240:
			pl.step = v * dt
			pl.pos += Vector3(pl.step.x, 0, pl.step.y)
			rig.pose(dt, pl)
			steps += rig.stepped
			var s := _soles(rig, shin)
			var planted := 0 if (s[0] as Vector3).y < (s[1] as Vector3).y else 1
			if i > 60:
				var y: float = (s[planted] as Vector3).y
				low = minf(low, y)
				high = maxf(high, y)
				if not last.is_empty():
					var d := Vector2((s[planted] as Vector3).x - (last[planted] as Vector3).x, (s[planted] as Vector3).z - (last[planted] as Vector3).z)
					slides.append(d.length() / dt)
			last = s
		rig.queue_free()
		# the middle of it: the frame the weight changes feet the landing foot is still moving, a spike either way
		slides.sort()
		var slide := slides[slides.size() / 2]
		print("  %s %.1f m/s: slide %.2f (median), sole %.2f..%.2f, steps %d" % [c[0], float(c[1]), slide, low, high, steps])
		if out == "" and slide > float(c[1]) * 0.15:
			out = "%s at %.1f m/s: the planted sole slides %.2f m/s" % [c[0], float(c[1]), slide]
		if out == "" and (low < -0.08 or high > 0.2):
			out = "%s: the planted sole between %.2f and %.2f m off the ground" % [c[0], low, high]
		if out == "" and steps < 4:
			out = "%s: %d footfalls in 4 s" % [c[0], steps]
	return out


func test_standing_still_he_stands_straight() -> String:
	var rig := _rig(0.0)
	var pl := Player.new()
	for i in 60:
		pl.step = Vector2(0, 3.2 / 60.0)
		rig.pose(1.0 / 60.0, pl)
	pl.step = Vector2.ZERO
	var steps := 0
	for i in 90:
		rig.pose(1.0 / 60.0, pl)
		steps += rig.stepped
	var out := ""
	if rig.clip_w > 0.05 or absf((rig.P.torso as Node3D).position.y - float(meta.rig[0].rest[1])) > 0.03:
		out = "after stopping: clip weight %.2f, hips at %.2f" % [rig.clip_w, (rig.P.torso as Node3D).position.y]
	if out == "" and steps > 0:
		out = "%d footfalls standing still" % steps
	rig.queue_free()
	return out
