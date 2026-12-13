extends RefCounted

const DT := 1.0 / 60.0
const EAST := PI / 2.0
const WEST := -PI / 2.0


func _bladed() -> Player:
	var pl := Player.new()
	pl.select(Player.MELEE_SLOT)
	_run(pl, Melee.SWITCH_T + 0.05, {})
	return pl


func _run(pl: Player, secs: float, input: Dictionary) -> Array:
	var shots: Array = []
	for i in int(round(secs / DT)):
		var s := pl.update(DT, input, null)
		if not s.is_empty():
			shots.append(s)
	return shots


func _off(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI, PI))


func _zombie_at(p: Vector3) -> Zombie:
	var z := Zombie.new()
	z.pos = p
	return z


func test_with_a_blade_and_no_click_he_faces_the_way_he_walks() -> String:
	var pl := _bladed()
	var behind := pl.pos + Vector3(-5, 0, 0)
	_run(pl, 0.6, { "move": Vector2(1, 0), "aim_point": behind })
	return "" if _off(pl.facing, EAST) < 0.05 else "walking east with the cursor west, he faces %.2f" % pl.facing


func test_a_click_behind_him_cuts_the_zombie_under_the_cursor() -> String:
	var pl := _bladed()
	_run(pl, 0.6, { "move": Vector2(1, 0) })
	var z := _zombie_at(pl.pos + Vector3(-1.0, 0, 0))
	var input := { "move": Vector2(1, 0), "aim_point": z.pos }
	var first := input.duplicate()
	first.fire_pressed = true
	var shots := [pl.update(DT, first, null)]
	for i in 60:
		if shots.back().has("strike"):
			break
		shots.append(pl.update(DT, input, null))
	var cut: bool = Melee.targets(pl.pos, pl.facing, [z], null, pl.melee).has(z)
	var facing := pl.facing
	var aim := pl.aim_yaw()
	z.free()
	if not shots.back().has("strike"):
		return "the click never struck"
	if _off(facing, aim) > deg_to_rad(10.0):
		return "at the strike he faces %.1f degrees off the cursor" % rad_to_deg(_off(facing, aim))
	return "" if cut else "the cut missed the zombie under the cursor"


func test_right_click_with_a_blade_squares_him_to_the_cursor_at_guard_pace() -> String:
	var pl := _bladed()
	var input := { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-50, 0, 0), "aim_down": true, "sprint": true }
	_run(pl, 1.5, input)
	if _off(pl.facing, WEST) > 0.05:
		return "guarding west while walking east, he faces %.2f" % pl.facing
	if pl.sprinting:
		return "he sprints with his guard up"
	if absf(pl.vel.x - Player.WALK * Melee.GUARD_SLOW) > 0.05:
		return "guarded walk %.2f, want %.2f" % [pl.vel.x, Player.WALK * Melee.GUARD_SLOW]
	if pl.aim > 0.0:
		return "the guard drew the bow's aim: %.2f" % pl.aim
	return ""


func test_after_a_swing_he_turns_back_to_the_way_he_walks() -> String:
	var pl := _bladed()
	var behind := pl.pos + Vector3(-5, 0, 0)
	_run(pl, 0.6, { "move": Vector2(1, 0), "aim_point": behind })
	pl.update(DT, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-5, 0, 0), "fire_pressed": true }, null)
	_run(pl, float(pl.melee.swing) + Player.FACE_SHOT - 0.2, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-50, 0, 0) })
	if _off(pl.facing, WEST) > 0.1:
		return "just after the swing he already faces %.2f" % pl.facing
	_run(pl, 0.2 + 0.5, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-50, 0, 0) })
	return "" if _off(pl.facing, EAST) < 0.05 else "%.1f s after the swing he faces %.2f" % [Player.FACE_SHOT + 0.5, pl.facing]


func test_a_cut_then_the_bow_comes_up_lowered() -> String:
	var pl := _bladed()
	_run(pl, 0.6, { "move": Vector2(1, 0) })
	pl.update(DT, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-5, 0, 0), "fire_pressed": true }, null)
	_run(pl, 0.1, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-50, 0, 0) })
	pl.select(0)
	_run(pl, 0.6, { "move": Vector2(1, 0), "aim_point": pl.pos + Vector3(-50, 0, 0) })
	return "" if _off(pl.facing, EAST) < 0.05 else "the bow, just after a cut, turns him to the cursor: he faces %.2f" % pl.facing


func test_the_red_dot_follows_the_cursor_not_his_back() -> String:
	var pl := _bladed()
	_run(pl, 0.6, { "move": Vector2(1, 0) })
	var west := _zombie_at(pl.pos + Vector3(-1.0, 0, 0))
	pl.aim_point = west.pos
	var hot_at_cursor := pl.reaches([west])
	pl.aim_point = pl.pos + Vector3(5, 0, 0)
	var hot_behind_cursor := pl.reaches([west])
	west.free()
	if not hot_at_cursor:
		return "a zombie under the cursor in reach, the dot stays white"
	return "" if not hot_behind_cursor else "the cursor away from the zombie, the dot is red"
