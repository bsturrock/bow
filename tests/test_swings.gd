extends RefCounted

const DT := 1.0 / 60.0
const WEAPONS := ["knife", "machete", "penitent"]
const CHEST := Vector3(0, 1.45, 0)
const AHEAD := 0.3
const PAST_REACH := 0.3
const KNIFE_SLASH := 70.0
const MACHETE_SWING := 100.0
const HELD_STILL := 0.05
const FREE_MOVES := 0.1
const ACROSS_THE_FIST := Vector2(50.0, 130.0)
const STANCE_FRAMES := 40

var meta: Dictionary


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))


func _new_rig(clips: bool) -> HunterRig:
	var rig := HunterRig.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	rig.setup(Slice.load_glb(Slice.DIR + "hunter.glb"), meta.rig, float(meta.hunterLeg), meta.bow)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	rig.use_clips = clips
	return rig


func _armed(id: String) -> Player:
	var pl := Player.new()
	pl.wield(Melee.create(id))
	pl.select(Player.MELEE_SLOT)
	pl.switch_t = 0.0
	pl.aim_point = Vector3(0, 0, 4)
	return pl


func _swings(rig: HunterRig, pl: Player, n: int, pause_before := -1, pause := 0.0) -> Array:
	var out: Array = []
	var wait := 20
	var was := false
	while true:
		var fire := wait <= 0 and pl.swing_t < 0.0 and out.size() < n
		var shot := pl.update(DT, { "fire_pressed": fire, "fire_down": fire, "aim_point": pl.aim_point }, null)
		pl.pos = Vector3.ZERO
		pl.step = Vector2.ZERO
		rig.pose(DT, pl)
		rig.penitent_frame(DT)
		wait -= 1
		var on := pl.swing_t >= 0.0
		if on and not was:
			out.append([])
		if on:
			(out[-1] as Array).append({ "tip": _tip(rig), "hit": not shot.is_empty(), "handle": _far_end(rig.wielded()),
				"hand_l": (rig.P.torso as Node3D).global_transform.affine_inverse() * _hand_l(rig), "move": rig.swing_move.name, "grip": _grip(rig, pl) })
		if was and not on:
			if out.size() >= n:
				break
			if out.size() == pause_before:
				wait = roundi(pause / DT)
		was = on
	return out


func _standing(rig: HunterRig, pl: Player, guard: bool) -> Array:
	var out: Array = []
	for i in STANCE_FRAMES:
		pl.update(DT, { "aim_down": guard, "aim_point": pl.aim_point }, null)
		if guard:
			pl.aim_hold = 1.0
		pl.pos = Vector3.ZERO
		pl.step = Vector2.ZERO
		rig.pose(DT, pl)
		rig.penitent_frame(DT)
		out.append({ "move": "guard" if guard else "carry", "grip": _grip(rig, pl) })
	return out


func _grip(rig: HunterRig, pl: Player) -> Dictionary:
	var w := rig.wielded()
	var hand: Node3D = w.get_parent()
	var fist: MeshInstance3D
	for c: Node in hand.get_children():
		if c is MeshInstance3D:
			fist = c
	var ends := _ends(w)
	var along: Vector3 = ends[1] - ends[0]
	var forearm := fist.global_position - (rig.P.armLR as Node3D).global_position
	var handle := w.global_transform * Vector3(0, float(HunterRig.HANDLES[String(pl.melee.id)].at), 0)
	return { "deg": rad_to_deg(along.angle_to(forearm)), "thumb_side": along.dot(hand.global_basis.z) > 0.0,
		"in_fist": fist.get_aabb().grow(0.001).has_point(fist.global_transform.affine_inverse() * handle) }


func _hand_l(rig: HunterRig) -> Vector3:
	return (rig.P.armLL as Node3D).global_transform * Vector3(0, -HunterRig.HAND_AT, 0)


func _tip(rig: HunterRig) -> Vector3:
	var head := rig.penitent_head()
	return head if head != Vector3.INF else _far_end(rig.wielded())


func _far_end(w: Node3D) -> Vector3:
	return _ends(w)[1]


func _ends(w: Node3D) -> Array:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		if mi.top_level:
			continue
		var b := (w.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var ax := box.get_longest_axis_index()
	var lo := box.get_center()
	var hi := lo
	lo[ax] = box.position[ax]
	hi[ax] = box.end[ax]
	if absf(lo[ax]) > absf(hi[ax]):
		var t := lo
		lo = hi
		hi = t
	return [w.global_transform * lo, w.global_transform * hi]


func _sweep(swing: Array) -> float:
	var most := 0.0
	for a: Dictionary in swing:
		for b: Dictionary in swing:
			most = maxf(most, ((a.tip as Vector3) - CHEST).angle_to((b.tip as Vector3) - CHEST))
	return rad_to_deg(most)


func _hit(swing: Array) -> Dictionary:
	for f: Dictionary in swing:
		if f.hit:
			return f
	return {}


func _gap(a: Array, b: Array) -> float:
	var total := 0.0
	var n := mini(a.size(), b.size())
	for i in n:
		total += (a[i].handle as Vector3).distance_to(b[i].handle)
	return total / maxf(1.0, n)


func test_every_hit_lands_in_front_within_reach() -> String:
	for clips: bool in [true, false]:
		var rig := _new_rig(clips)
		for id: String in WEAPONS:
			var pl := _armed(id)
			var moves := (Swings.MOVES[id] as Array).size()
			var swings := _swings(rig, pl, moves)
			for i in swings.size():
				var hit := _hit(swings[i])
				if hit.is_empty():
					rig.queue_free()
					return "%s swing %d never struck" % [id, i + 1]
				var tip: Vector3 = hit.tip
				var reach := float(pl.melee.range) + PAST_REACH
				if tip.z < AHEAD or Vector2(tip.x, tip.z).length() > reach:
					rig.queue_free()
					return "%s swing %d (clips %s) hit with the tip at %s: %.2f m ahead, %.2f m out (reach %.2f)" % [id, i + 1, clips,
						tip, tip.z, Vector2(tip.x, tip.z).length(), reach]
		rig.queue_free()
	return ""


func test_slashes_sweep_a_wide_arc() -> String:
	var rig := _new_rig(true)
	for c: Array in [["knife", KNIFE_SLASH], ["machete", MACHETE_SWING]]:
		var moves: Array = Swings.MOVES[c[0]]
		var swings := _swings(rig, _armed(c[0]), moves.size())
		for i in swings.size():
			var name := String(moves[i].name)
			var sweep := _sweep(swings[i])
			if sweep < float(c[1]):
				rig.queue_free()
				return "the %s's %s swept %.0f degrees, under %.0f" % [c[0], name, sweep, c[1]]
	rig.queue_free()
	return ""


func test_consecutive_swings_differ_and_a_pause_starts_over() -> String:
	var rig := _new_rig(true)
	var pl := _armed("knife")
	var moves := (Swings.MOVES.knife as Array).size()
	var swings := _swings(rig, pl, moves + 1, moves, Swings.COMBO_RESET + 1.0)
	rig.queue_free()
	for i in moves - 1:
		var gap := _gap(swings[i], swings[i + 1])
		if gap < 0.15:
			return "knife swings %d and %d moved alike (%.2f m apart on average)" % [i + 1, i + 2, gap]
	var again := _gap(swings[0], swings[moves])
	if again > 0.05:
		return "after a pause the knife didn't start over with its first move (%.2f m off it)" % again
	return ""


func test_the_lantern_stays_in_the_left_hand_through_every_move() -> String:
	var rig := _new_rig(true)
	for id: String in WEAPONS:
		var moves := (Swings.MOVES[id] as Array).size()
		for lit: bool in [true, false]:
			var pl := _armed(id)
			if lit:
				pl.hold_off("lantern")
			var most := 0.0
			for swing: Array in _swings(rig, pl, moves):
				for f: Dictionary in swing:
					most = maxf(most, (f.hand_l as Vector3).distance_to(swing[0].hand_l))
			if lit and most > HELD_STILL:
				rig.queue_free()
				return "with the lantern the left hand moved %.2f m in a %s swing" % [most, id]
			if not lit and most < FREE_MOVES:
				rig.queue_free()
				return "with the off hand empty the left arm stayed put (%.2f m) in a %s swing" % [most, id]
	rig.queue_free()
	return ""


func test_the_flail_head_never_sinks_into_the_floor() -> String:
	for clips: bool in [true, false]:
		var rig := _new_rig(clips)
		var moves := (Swings.MOVES.penitent as Array).size()
		for swing: Array in _swings(rig, _armed("penitent"), moves * 2):
			for i in swing.size():
				var head: Vector3 = swing[i].tip
				if head.y < HunterRig.PEN_HEAD_RADIUS - 0.01:
					rig.queue_free()
					return "clips %s, frame %d of a swing: the flail head at %.2f m, in the floor" % [clips, i, head.y]
		rig.queue_free()
	return ""


func test_every_weapon_sits_across_the_fist_out_of_the_thumb_side() -> String:
	for clips: bool in [true, false]:
		var rig := _new_rig(clips)
		for id: String in WEAPONS:
			var frames: Array = _standing(rig, _armed(id), false) + _standing(rig, _armed(id), true)
			for swing: Array in _swings(rig, _armed(id), (Swings.MOVES[id] as Array).size()):
				frames.append_array(swing)
			for f: Dictionary in frames:
				var g: Dictionary = f.grip
				if g.deg < ACROSS_THE_FIST.x or g.deg > ACROSS_THE_FIST.y or not g.thumb_side or not g.in_fist:
					rig.queue_free()
					return "%s %s (clips %s): %.0f degrees from the forearm, %s the thumb side, the handle %s the fist" % [id, f.move, clips, g.deg,
						"on" if g.thumb_side else "off", "in" if g.in_fist else "out of"]
		rig.queue_free()
	return ""
