extends RefCounted

var meta: Dictionary


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))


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


func _soles(rig: HunterRig) -> Array:
	var shin := float(meta.hunterLeg) - 0.42
	return [(rig.P.legLL as Node3D).global_transform * Vector3(0, -shin, 0), (rig.P.legLR as Node3D).global_transform * Vector3(0, -shin, 0)]


func test_the_planted_foot_stays_put() -> String:
	var dt := 1.0 / 60.0
	var out := ""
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
		slides.sort()
		var slide := slides[slides.size() / 2]
		print("  %s %.1f m/s%s%s: slide %.2f (median), sole %.2f..%.2f, steps %d" % [c[0], float(c[1]), " sprint" if c[2] else "",
			" aim" if c[3] else "", slide, low, high, steps])
		var run_legs: bool = c[2] or (c[3] and float(c[1]) > 2.0)
		if out == "" and slide > float(c[1]) * (0.3 if run_legs else 0.25):
			out = "%s at %.1f m/s: the planted sole slides %.2f m/s" % [c[0], float(c[1]), slide]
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


func test_the_knife_walks_on_the_clips() -> String:
	var rig := _rig()
	var pl := Player.new()
	rig.pose(1.0 / 60.0, pl)
	pl.select(1)
	rig.pose(1.0 / 60.0, pl)
	var out := "" if rig._fade > 0.0 and rig._was_anim else "switching to the knife: fade %.2f, clips %s" % [rig._fade, rig._was_anim]
	for i in 30:
		rig.pose(1.0 / 60.0, pl)
	var guard: Quaternion = (rig.P.armUR as Node3D).quaternion
	pl.swing_t = float(pl.melee.hitAt)
	rig.pose(1.0 / 60.0, pl)
	if out == "" and guard.angle_to((rig.P.armUR as Node3D).quaternion) < 0.3:
		out = "the right arm didn't wind up"
	if out == "" and rig.machete and not (rig.knife.visible and not rig.machete.visible):
		out = "no knife in hand, or the machete with it"
	rig.queue_free()
	return out


func test_the_bow_down_lies_alongside_him_empty() -> String:
	var rig := _rig()
	var pl := Player.new()
	pl.since_shot = 99.0
	for i in 90:
		rig.pose(1.0 / 60.0, pl)
	var tq: Quaternion = (rig.P.torso as Node3D).quaternion
	var b := Basis(tq.inverse() * rig.anim.last_hand * rig.anim.bow_in_hand)
	var out := ""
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


func test_the_string_stops_at_full_draw_and_stays_there() -> String:
	var dt := 1.0 / 60.0
	for cooldown: float in [0.9, 0.32]:
		for move: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
			var rig := HunterRig.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(rig)
			rig.setup(Slice.load_glb(Slice.DIR + "hunter.glb"), meta.rig, float(meta.hunterLeg), meta.bow)
			rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
			var pl := Player.new()
			pl.bow.cooldown = cooldown
			var furthest := 0.0
			var given_back := 0.0
			var full := INF
			var crept := 0.0
			for i in 480:
				var shot := pl.update(dt, { "move": move, "aim_down": true, "fire_down": i == 60, "aim_point": pl.pos + Vector3(0, 0, 6) }, null)
				if not shot.is_empty():
					rig.release()
				rig.pose(dt, pl)
				var pull := rig.nock.y - float(meta.bow.restY)
				if i > 60 and pl.reload() > HunterRig.HOLD_AT:
					furthest = maxf(furthest, pull)
					given_back = maxf(given_back, furthest - pull)
				if i > 60 and pl.cool <= 0.0:
					full = minf(full, pull)
					crept = maxf(crept, pull - full)
			rig.queue_free()
			var sway := 0.005 if move == Vector2.ZERO else 0.05
			if given_back > sway or crept > sway:
				return "moving %s, %.2f s a shot: the string came back %.2f m, gave back %.2f m and crept %.2f m in the hold" % [move, cooldown,
					furthest, given_back, crept]
	return ""


func test_guarding_with_a_blade_the_legs_dont_jump() -> String:
	var clips := ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	var dt := 1.0 / 60.0
	for speed: float in [3.2 * Melee.GUARD_SLOW, 3.2]:
		var a := HunterAnim.new().setup(clips, meta.rig, float(meta.hunterLeg))
		var prev := {}
		for i in 200:
			var guarding := i < 140
			var p: Dictionary = a.update(dt, 0.0, Vector2(0, speed * dt), false, guarding, -1.0, 99.0, false)
			if i > 20:
				for part: String in ["legUL", "legUR"]:
					var jump := (prev[part] as Quaternion).angle_to(p[part])
					if jump > 0.3:
						return "%.2f m/s, frame %d: the %s jumped %.2f rad" % [speed, i, part, jump]
			prev = p.duplicate()
	return ""
