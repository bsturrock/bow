extends RefCounted

const DT := 1.0 / 60.0


func _run(pl: Player, secs: float, input: Dictionary) -> Array:
	var shots: Array = []
	var n := int(round(secs / DT))
	for i in n:
		var s := pl.update(DT, input, null)
		if not s.is_empty():
			shots.append(s)
	return shots


func test_sprint_drains_in_6s() -> String:
	var pl := Player.new()
	_run(pl, 5.9, { "move": Vector2(1, 0), "sprint": true })
	if pl.exhausted or pl.stamina <= 0.0:
		return "empty too early: %f" % pl.stamina
	_run(pl, 0.15, { "move": Vector2(1, 0), "sprint": true })
	if not pl.exhausted:
		return "not exhausted after 6.05 s, stamina %f" % pl.stamina
	return ""


func test_exhausted_walks_slower_then_recovers() -> String:
	var pl := Player.new()
	_run(pl, 6.2, { "move": Vector2(1, 0), "sprint": true })
	_run(pl, 0.6, { "move": Vector2(1, 0), "sprint": true })
	if pl.sprinting:
		return "sprinting while exhausted"
	if absf(pl.vel.x - Player.WALK * 0.85) > 0.05:
		return "exhausted speed %f" % pl.vel.x
	_run(pl, 1.4, {})
	if not pl.exhausted:
		return "recovered too early, stamina %f" % pl.stamina
	_run(pl, 0.5, {})
	if pl.exhausted:
		return "still exhausted at stamina %f" % pl.stamina
	return ""


func test_aim_settles_in_aim_time() -> String:
	var pl := Player.new()
	_run(pl, 0.5, { "aim_down": true })
	if absf(pl.aim - 0.5) > 0.02:
		return "aim %f after 0.5 s" % pl.aim
	_run(pl, 0.55, { "aim_down": true })
	if pl.aim < 1.0:
		return "aim %f after 1.05 s" % pl.aim
	if absf(pl.spread - 0.07 * Player.AIM_SPREAD) > 1e-4 or absf(pl.shot_range - 20.0) > 1e-4 or absf(pl.draw_k - 1.0) > 1e-4:
		return "aimed spread %f range %f draw %f" % [pl.spread, pl.shot_range, pl.draw_k]
	return ""


func test_hip_values() -> String:
	var pl := Player.new()
	_run(pl, 0.1, {})
	if absf(pl.spread - 0.07 * Player.HIP_SPREAD) > 1e-4 or absf(pl.shot_range - 20.0) > 1e-4 or absf(pl.draw_k - 1.0) > 1e-4:
		return "hip spread %f range %f draw %f" % [pl.spread, pl.shot_range, pl.draw_k]
	return ""


func test_aiming_slows_walk() -> String:
	var pl := Player.new()
	_run(pl, 1.5, { "move": Vector2(1, 0), "aim_down": true })
	return "" if absf(pl.vel.x - Player.WALK * 0.7) < 0.05 else "aimed walk %f" % pl.vel.x


func test_fire_cooldown_and_ammo() -> String:
	var pl := Player.new()
	var shots := _run(pl, 2.0, { "fire_down": true })
	if shots.size() != 3:
		return "%d shots in 2 s" % shots.size()
	if pl.ammo != int(pl.bow.quiver) - 3:
		return "ammo %d" % pl.ammo
	var s: Dictionary = shots[0]
	if absf(s.speed - 58.0) > 1e-3 or absf(s.power - 0.55) > 1e-3 or absf(s.range - 20.0) > 1e-3:
		return "hip shot %s" % s
	return ""


func test_click_before_nock_is_buffered() -> String:
	var pl := Player.new()
	_run(pl, DT, { "fire_pressed": true, "fire_down": true })
	if pl.ammo != int(pl.bow.quiver) - 1:
		return "first click did not fire"
	_run(pl, 0.9 - 0.2 - DT, {})
	var shots := _run(pl, DT, { "fire_pressed": true })
	if not shots.is_empty():
		return "fired while reloading"
	shots = _run(pl, 0.25, {})
	return "" if shots.size() == 1 else "buffered click gave %d shots" % shots.size()


func test_empty_quiver_dryfires() -> String:
	var pl := Player.new()
	pl.ammo = 0
	var shots := _run(pl, DT, { "fire_pressed": true, "fire_down": true })
	if not shots.is_empty():
		return "fired with no arrows"
	return "" if pl.events.has("dryfire") else "no dryfire event"


func test_aim_dir_lifts_for_drop() -> String:
	var o := Vector3(0, 1.2, 0)
	var target := Vector3(0, 1.15, 15)
	var d := Player.aim_dir(o, target, 0.0, 41.76, 11.0, 0.0)
	var l := (target - o).length()
	var want := (target - o) / (l / 41.76)
	want.y += 0.5 * 4.5 * (11.0 / 41.76)
	return "" if d.distance_to(want.normalized()) < 1e-4 else "dir %s want %s" % [d, want.normalized()]


func test_aim_dir_close_uses_facing() -> String:
	var d := Player.aim_dir(Vector3(0, 1.2, 0), Vector3(1, 1.15, 1), PI / 2.0, 41.76, 11.0, 0.0)
	if absf(d.z) > 1e-4 or d.x < 0.99:
		return "not his facing: %s" % d
	var low := Player.aim_dir(Vector3(0, 1.2, 0), Vector3(1.5, 0.35, 0), PI / 2.0, 41.76, 11.0, 0.0)
	var at_dist := Vector3(0, 1.2, 0) + low * (1.5 / low.x)
	return "" if absf(at_dist.y - 0.35) < 0.1 else "low target: passes at %.2f m up" % at_dist.y


func test_faces_aim_point() -> String:
	var pl := Player.new()
	_run(pl, 0.5, { "aim_point": Vector3(-5, 1.15, 0) })
	if absf(pl.facing) > 0.01:
		return "turned to the mouse without aiming: facing %f" % pl.facing
	_run(pl, 0.5, { "aim_point": Vector3(-5, 1.15, 0), "move": Vector2(1, 0) })
	if absf(wrapf(pl.facing - PI / 2.0, -PI, PI)) > 0.05:
		return "walking +x he faces %f" % pl.facing
	_run(pl, 0.5, { "aim_point": Vector3(-5, 1.15, 0), "move": Vector2(1, 0), "aim_down": true })
	return "" if absf(wrapf(pl.facing + PI / 2.0, -PI, PI)) < 0.01 else "aiming, facing %f" % pl.facing


func test_regen_after_delay() -> String:
	var pl := Player.new()
	pl.hurt(30.0)
	_run(pl, Player.HEAL_DELAY - 0.1, {})
	if pl.hp > 70.01:
		return "regen before the delay: %f" % pl.hp
	_run(pl, 0.5, {})
	var want := minf(pl.max_hp, 70.0 + Player.HEAL_RATE * 0.4)
	return "" if absf(pl.hp - want) < 1.0 else "hp %f, want %f" % [pl.hp, want]


func test_unlimited_arrows() -> String:
	var pl := Player.new()
	pl.infinite_ammo = true
	var shots := _run(pl, 2.0, { "fire_down": true })
	if shots.size() != 3:
		return "%d shots" % shots.size()
	return "" if pl.ammo == int(pl.bow.quiver) else "ammo %d" % pl.ammo


func test_the_lantern_comes_with_the_blade_and_the_bow_is_always_there_to_draw() -> String:
	var pl := Player.new()
	pl.carry_lantern(true)
	if pl.weapon != "knife" or not pl.lantern_drawn():
		return "taking the lantern he holds the %s, the lantern drawn: %s" % [pl.weapon, pl.lantern_drawn()]
	for reach: Array in [["1", pl.select.bind(Player.BOW_SLOT)], ["Q", func() -> void: pl.select(pl.last_slot)],
			["the wheel", func() -> void: pl.select((pl.slot + 1) % pl.slots.size())]]:
		(reach[1] as Callable).call()
		if pl.weapon != "bow" or pl.lantern_drawn():
			return "%s onto the bow gives the %s, the lantern drawn: %s" % [reach[0], pl.weapon, pl.lantern_drawn()]
		pl.select(pl.last_slot)
		if pl.weapon != "knife" or not pl.lantern_drawn():
			return "back from the bow he holds the %s, the lantern drawn: %s" % [pl.weapon, pl.lantern_drawn()]
	pl.select(Player.BOW_SLOT)
	pl.carry_lantern(true)
	return "" if pl.weapon == "bow" else "still carrying the lantern took the bow out of his hands"


func test_hanging_the_lantern_up_leaves_what_he_holds() -> String:
	for i: int in [Player.BOW_SLOT, Player.MELEE_SLOT]:
		var pl := Player.new()
		pl.carry_lantern(true)
		pl.select(i)
		pl.carry_lantern(false)
		if pl.slot != i or pl.weapon != pl.slots[i] or pl.lantern_drawn():
			return "the lantern hung with slot %d drawn, he holds the '%s'" % [i + 1, pl.weapon]
	return ""


func test_with_the_blade_away_the_melee_set_is_the_lantern_alone() -> String:
	var pl := Player.new()
	pl.give_up(Player.MELEE_SLOT)
	pl.select(Player.MELEE_SLOT)
	if pl.weapon != "bow":
		return "with neither blade nor lantern 2 gives the '%s'" % pl.weapon
	pl.carry_lantern(true)
	if pl.weapon != "" or not pl.lantern_drawn():
		return "the lantern taken with the blade away: '%s' in hand, the lantern drawn: %s" % [pl.weapon, pl.lantern_drawn()]
	var shots := _run(pl, 1.0, { "fire_down": true, "fire_pressed": true, "aim_down": true })
	if not shots.is_empty() or pl.ammo != int(pl.bow.quiver) or pl.aim > 0.0:
		return "%d shots, ammo %d, aim %.2f with only the lantern in hand" % [shots.size(), pl.ammo, pl.aim]
	pl.select(Player.BOW_SLOT)
	pl.select(Player.MELEE_SLOT)
	if pl.weapon != "" or not pl.lantern_drawn():
		return "to the bow and back he holds the '%s'" % pl.weapon
	pl.wield(Melee.create("knife"))
	if pl.weapon != "knife" or not pl.lantern_drawn():
		return "the knife back from the relic, he holds the '%s'" % pl.weapon
	pl.give_up(Player.MELEE_SLOT)
	pl.carry_lantern(false)
	return "" if pl.weapon == "bow" else "the lantern hung with the blade away, he holds the '%s'" % pl.weapon


func test_giving_up_what_he_holds_draws_whatever_he_still_can() -> String:
	var pl := Player.new()
	pl.give_up(Player.BOW_SLOT)
	if pl.weapon != "knife" or pl.slots[Player.BOW_SLOT] != "":
		return "the bow given up, he holds the '%s'" % pl.weapon
	pl.select(Player.BOW_SLOT)
	if pl.weapon != "knife":
		return "with the bow away 1 gives the '%s'" % pl.weapon
	pl = Player.new()
	pl.select(Player.MELEE_SLOT)
	pl.give_up(Player.MELEE_SLOT)
	if pl.weapon != "bow" or pl.slots[Player.MELEE_SLOT] != "":
		return "the knife given up with no lantern, he holds the '%s'" % pl.weapon
	pl = Player.new()
	pl.carry_lantern(true)
	pl.give_up(Player.MELEE_SLOT)
	return "" if pl.weapon == "" and pl.lantern_drawn() else "the knife given up beside the lantern: he holds the '%s', the lantern drawn: %s" % [pl.weapon, pl.lantern_drawn()]
