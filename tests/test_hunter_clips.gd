extends RefCounted
## The hunter's whole body on the Mixamo Pro Longbow Pack (HunterRig with `clips`, HunterAnim): the
## planted foot stays put as he walks, aims or runs any way, the soles keep to the ground, a footfall each step;
## standing still, the idle (no steps); the draw over the upper body as he reloads; the machete still procedural.

var meta: Dictionary


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))


## A bare rig: a pivot per part, nested as the meta says.
func _rig() -> HunterRig:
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
	rig._rig = meta.rig
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	return rig


## The soles (left, right) in the world: each lower leg's pivot, down the shin.
func _soles(rig: HunterRig) -> Array:
	var shin := float(meta.hunterLeg) - 0.42
	return [(rig.P.legLL as Node3D).global_transform * Vector3(0, -shin, 0), (rig.P.legLR as Node3D).global_transform * Vector3(0, -shin, 0)]


func test_the_planted_foot_stays_put() -> String:
	var dt := 1.0 / 60.0
	var out := ""
	# [way, speed, sprinting, aiming]: walking (a jog at 3.2) every way round and a diagonal, aiming, sprinting
	for c: Array in [[Vector2(0, 1), 3.2, false, false], [Vector2(1, 0), 3.2, false, false], [Vector2(0, -1), 3.2, false, false],
			[Vector2(-1, 0), 3.2, false, false], [Vector2(0.7, 0.7), 3.2, false, false], [Vector2(0, 1), 1.6, false, true],
			[Vector2(1, 0), 1.6, false, true], [Vector2(0, -1), 1.6, false, true], [Vector2(0, 1), 2.7, false, true],
			[Vector2(1, 0), 2.7, false, true], [Vector2(0, 1), 5.6, true, false],
			[Vector2(-1, 0), 5.6, true, false]]:
		var rig := _rig()
		var pl := Player.new()
		pl.sprinting = c[2]
		pl.aim_hold = 1.0 if c[3] else 0.0
		pl.since_shot = 99.0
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
			var s := _soles(rig)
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
		print("  %s %.1f m/s%s%s: slide %.2f (median), sole %.2f..%.2f, steps %d" % [c[0], float(c[1]), " sprint" if c[2] else "",
			" aim" if c[3] else "", slide, low, high, steps])
		# runs have a flight phase, the lower foot in the air a moment: those on the runs' legs (a sprint, aiming
		# fast) are allowed a little more
		var run_legs: bool = c[2] or (c[3] and float(c[1]) > 2.0)
		if out == "" and slide > float(c[1]) * (0.3 if run_legs else 0.25):
			out = "%s at %.1f m/s: the planted sole slides %.2f m/s" % [c[0], float(c[1]), slide]
		# a run's flight lifts both feet off (the clips' own hips)
		if out == "" and (low < -0.06 or high > (0.22 if run_legs or float(c[1]) > 2.5 else 0.12)):
			out = "%s: the planted sole between %.2f and %.2f m off the ground" % [c[0], low, high]
		if out == "" and steps < 4:
			out = "%s: %d footfalls in 3 s" % [c[0], steps]
	return out


func test_standing_still_he_idles() -> String:
	var rig := _rig()
	var pl := Player.new()
	pl.since_shot = 99.0
	for i in 60:
		pl.step = Vector2(0, 3.2 / 60.0)
		rig.pose(1.0 / 60.0, pl)
	pl.step = Vector2.ZERO
	var steps := 0
	for i in 120:
		rig.pose(1.0 / 60.0, pl)
		steps += rig.stepped
	var out := ""
	var s := _soles(rig)
	if rig.anim.move_w > 0.05 or minf((s[0] as Vector3).y, (s[1] as Vector3).y) > 0.1:
		out = "after stopping: moving %.2f, soles %.2f / %.2f" % [rig.anim.move_w, (s[0] as Vector3).y, (s[1] as Vector3).y]
	if out == "" and steps > 0:
		out = "%d footfalls standing still" % steps
	rig.queue_free()
	return out


## Reloading, the draw plays over the upper body: the drawing hand goes up behind him to the quiver.
func test_the_draw_reaches_back_to_the_quiver() -> String:
	var rig := _rig()
	var pl := Player.new()
	pl.since_shot = 99.0
	pl.aim_hold = 1.0
	for i in 30:
		rig.pose(1.0 / 60.0, pl)
	var hand := func() -> Vector3: return (rig.P.armLR as Node3D).global_transform * Vector3(0, -0.32, 0)
	var shoulder := func() -> Vector3: return (rig.P.armUR as Node3D).global_transform.origin
	var top := -INF
	var back := INF
	pl.cool_max = 1.0
	for i in 60:
		pl.cool = 1.0 - i / 60.0
		pl.since_shot = 0.4 + i / 60.0
		rig.pose(1.0 / 60.0, pl)
		var h: Vector3 = hand.call()
		top = maxf(top, h.y - (shoulder.call() as Vector3).y)
		back = minf(back, h.z)
	rig.queue_free()
	if top < 0.05 or back > -0.05:
		return "the drawing hand never reached up behind him (highest %.2f over the shoulder, furthest back z %.2f)" % [top, back]
	return ""


## The machete walks on the clips too, switching to it crossfades, and its right arm is the cut's: wound
## up mid-swing it's not where the clips alone would have it.
func test_the_machete_walks_on_the_clips() -> String:
	var rig := _rig()
	var pl := Player.new()
	rig.pose(1.0 / 60.0, pl)
	pl.select(1)
	rig.pose(1.0 / 60.0, pl)
	var out := "" if rig._fade > 0.0 and rig._was_anim else "switching to the machete: fade %.2f, clips %s" % [rig._fade, rig._was_anim]
	for i in 30:
		rig.pose(1.0 / 60.0, pl)
	var guard: Quaternion = (rig.P.armUR as Node3D).quaternion
	pl.swing_t = 0.3   # wound up
	rig.pose(1.0 / 60.0, pl)
	if out == "" and guard.angle_to((rig.P.armUR as Node3D).quaternion) < 0.3:
		out = "the right arm didn't wind up"
	if out == "" and rig.machete and not rig.machete.visible:
		out = "no machete in hand"
	rig.queue_free()
	return out


## Standing idle, the bow is down at his side: gripped through his hanging fist, so running ahead and back
## alongside him, its front end dipped and its belly facing down ("facing down in idle - consider where the
## bow is being gripped"); no arrow on it, the string slack. Raised, the arrow's back on.
func test_the_bow_down_lies_alongside_him_empty() -> String:
	var rig := _rig()
	var pl := Player.new()
	pl.since_shot = 99.0
	for i in 90:
		rig.pose(1.0 / 60.0, pl)
	var tq: Quaternion = (rig.P.torso as Node3D).quaternion
	var b := Basis(tq.inverse() * rig.anim.last_hand * rig.anim.bow_in_hand)
	var out := ""
	# the string up and rolled out to his left (+x), clear of the forearm over the fist
	if b.z.z < 0.8 or b.z.y > -0.2 or absf(b.z.x) > 0.3 or b.y.y < 0.5 or b.y.x < 0.4:
		out = "down at his side the bow runs %s, its string to %s (his frame)" % [b.z, b.y]
	if out == "" and rig.draw_vis > 0.02:
		out = "the string drawn %.2f with the bow down" % rig.draw_vis
	pl.aim_hold = 1.0
	for i in 60:
		rig.pose(1.0 / 60.0, pl)
	if out == "" and (rig.anim.aim_w < 0.9 or rig.draw_vis < 0.4):
		out = "raised: aim %.2f, string drawn %.2f" % [rig.anim.aim_w, rig.draw_vis]
	rig.queue_free()
	return out


## Running and sprinting, a foot landing never jolts the hips up: the hips rise and fall smoothly, at most
## HIP_RISE.
func test_landings_dont_jolt_the_hips() -> String:
	for c: Array in [[3.2, false], [5.6, true]]:
		var rig := _rig()
		var pl := Player.new()
		pl.sprinting = c[1]
		pl.since_shot = 99.0
		var prev := 0.0
		var worst := 0.0
		for i in 150:
			pl.step = Vector2(0, float(c[0]) / 60.0)
			pl.pos += Vector3(0, 0, pl.step.y)
			rig.pose(1.0 / 60.0, pl)
			var y: float = (rig.P.torso as Node3D).position.y
			if i > 60:
				worst = maxf(worst, y - prev)
			prev = y
		rig.queue_free()
		if worst > HunterAnim.HIP_RISE / 60.0 + 1e-4:
			return "%.1f m/s: the hips jumped %.3f m in a frame" % [c[0], worst]
	return ""


## The sprint plays the Fast Run, not the run quickened; his 3.2 is still the run.
func test_the_sprint_plays_the_fast_run() -> String:
	for c: Array in [[3.2, false, 0.0], [5.6, true, 1.0]]:
		var rig := _rig()
		var pl := Player.new()
		pl.sprinting = c[1]
		pl.since_shot = 99.0
		for i in 120:
			pl.step = Vector2(0, float(c[0]) / 60.0)
			pl.pos += Vector3(0, 0, pl.step.y)
			rig.pose(1.0 / 60.0, pl)
		var w: float = rig.anim.sprint_w
		rig.queue_free()
		if absf(w - float(c[2])) > 0.05:
			return "%.1f m/s: the sprint's weight %.2f (want %.0f)" % [c[0], w, c[2]]
	return ""


## The string's in the drawing hand's fingers: after a shot it's at rest and empty while the draw clip reaches
## back to the quiver; from the clip's nock on the arrow's on it and the string comes back with the hand, the
## same distance the same frame, all the way to the aim hold's anchor (it used to stay slack through the
## clip's pull and catch up after, and stop 35 cm short of the hand at full draw). The arrow lies from the
## string through its rest on the bow, its head past the bow.
func test_the_string_comes_back_with_the_drawing_hand() -> String:
	var rig := HunterRig.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	rig.setup(Slice.load_glb(Slice.DIR + "hunter.glb"), meta.rig, float(meta.hunterLeg), meta.bow)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	var pl := Player.new()
	pl.since_shot = 99.0
	pl.aim_hold = 1.0
	var dt := 1.0 / 60.0
	for i in 60:
		rig.pose(dt, pl)
	var rest_y := float(meta.bow.restY)
	var out := ""
	var held := func(what: String) -> String:
		var hand := rig.drawing_hand()
		hand.y = maxf(hand.y, rest_y)
		if hand.distance_to(rig.nock) > 0.01:
			return "%s: the string at %s, the hand at %s" % [what, rig.nock, hand]
		if not rig.nocked.visible:
			return "%s: no arrow on the string" % what
		var end := rig.nocked.transform * Vector3(0, 0, -0.92)
		if end.distance_to(rig.nock) > 0.05:
			return "%s: the arrow's nock at %s, the string at %s" % [what, end, rig.nock]
		if (rig.nocked.transform * Vector3.ZERO).y > -0.1:
			return "%s: the arrow's head at %s, not past the bow" % [what, rig.nocked.transform * Vector3.ZERO]
		return ""
	out = held.call("the aim hold")
	var full := rig.nock.y
	pl.cool = 0.9
	pl.cool_max = 0.9
	pl.since_shot = 0.0
	rig.release()
	var prev := Vector3.INF
	var jump := 0.0
	var low := INF
	while out == "" and pl.cool > 0.0:
		pl.cool -= dt
		pl.since_shot += dt
		rig.pose(dt, pl)
		var r := pl.reload()
		if r < HunterRig.NOCK_AT - 0.02:
			if rig.nocked.visible or absf(rig.nock.y - rest_y) > 0.1:
				out = "%.2f through the reload, reaching for the next: arrow %s, the string at %s" % [r, rig.nocked.visible, rig.nock]
		elif r > HunterRig.HOLD_AT + 0.01:
			out = held.call("%.2f through the reload" % r)
			low = minf(low, rig.nock.y)
			if prev != Vector3.INF:
				jump = maxf(jump, prev.distance_to(rig.nock))
			prev = rig.nock
	for i in 10:
		pl.since_shot += dt
		rig.pose(dt, pl)
		jump = maxf(jump, prev.distance_to(rig.nock))
		prev = rig.nock
	if out == "":
		out = held.call("nocked")
	if out == "" and (low > rest_y + 0.35 or full < low + 0.4):
		out = "the string didn't come back with the draw: from %.2f to %.2f (at full draw %.2f)" % [low, rig.nock.y, full]
	if out == "" and jump > 0.06:
		out = "the string jumped %.2f m in a frame as he drew" % jump
	rig.queue_free()
	return out
