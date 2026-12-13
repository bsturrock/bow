extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const NIGHT := { "night": true }
const DAY := { "night": false }
const HOSTEL_DOOR := Vector2(-49, -40)
const INN_DOOR := Vector2(34.5, 20)
const APART := 12.0
const STEP := 0.2
const SPARE_FOR_A_FIGHT := 25.0

var b: MapBuilder
var open_grid: WorldGrid
var lit_grid: WorldGrid


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	open_grid = WorldGrid.new(b.colliders.duplicate())
	open_grid.bounds = b.layout.bounds()
	var lit: Array = b.colliders.duplicate() + b.era_colliders.filter(func(c: Dictionary) -> bool: return int(c.era) & Era.PAST)
	for g: Dictionary in b.gates:
		if String(g.get("lock", "")) == "bar":
			lit.append(g.collider)
	lit_grid = WorldGrid.new(lit)
	lit_grid.bounds = b.layout.bounds()


func _lantern_lit() -> Lantern:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("chest returned")
	l.events.clear()
	return l


func _kinds(l: Lantern) -> Array:
	var out: Array = l.events.map(func(e: Dictionary) -> String: return String(e.kind))
	l.events.clear()
	return out


func _stand_by(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in 48:
		for k in range(1, 10):
			var p := Vector3(at.x, 0, at.z) + Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0)) * (0.1 * k)
			if open_grid.is_clear(p.x, p.z, Player.RADIUS) and Lantern._flat(at, p) < Lantern.REACH - 0.05:
				if best == Vector3.INF or Lantern._flat(at, p) < Lantern._flat(at, best):
					best = p
	return best


func _touch(l: Lantern, i: int, ctx: Dictionary) -> String:
	var o := l.near(_stand_by(l.lamps()[i]), ctx)
	if o.has("use"):
		(o.use as Callable).call()
	return String(o.get("prompt", ""))


func test_seven_lamps_from_the_hostel_porch_to_the_inn_door() -> String:
	var ls: Array = b.quest.lantern.lamps
	if ls.size() != 7:
		return "%d lamps in the round" % ls.size()
	var first: Vector3 = ls[0]
	var last: Vector3 = ls[-1]
	if Vector2(first.x, first.z).distance_to(HOSTEL_DOOR) > 2.0:
		return "the first lamp is %.1f m from the hostel's door" % Vector2(first.x, first.z).distance_to(HOSTEL_DOOR)
	if Vector2(last.x, last.z).distance_to(INN_DOOR) > 3.5:
		return "the last lamp is %.1f m from the inn's door" % Vector2(last.x, last.z).distance_to(INN_DOOR)
	for i in ls.size():
		for j in range(i + 1, ls.size()):
			if Lantern._flat(ls[i], ls[j]) < APART:
				return "lamps %d and %d stand %.1f m apart" % [i + 1, j + 1, Lantern._flat(ls[i], ls[j])]
	return ""


func test_each_lamp_stands_in_the_open_within_arms_reach() -> String:
	for i in (b.quest.lantern.lamps as Array).size():
		var at: Vector3 = b.quest.lantern.lamps[i]
		if _stand_by(at) == Vector3.INF:
			return "nowhere to stand within reach of lamp %d" % (i + 1)
		if not lit_grid.is_clear(at.x, at.z, 0.05):
			return "lamp %d hangs over something solid" % (i + 1)
		var open := 0
		for k in 16:
			var p := Vector2(at.x, at.z) + Vector2.from_angle(TAU * k / 16.0) * 1.4
			if open_grid.is_clear(p.x, p.y, Player.RADIUS):
				open += 1
		if open < 10:
			return "lamp %d is hemmed in: %d of 16 ways round it are open" % [i + 1, open]
		if at.y < 1.7 or at.y > 2.3:
			return "lamp %d hangs at %.2f m" % [i + 1, at.y]
	return ""


func _walk(nav: Nav, from: Vector2, to: Vector2) -> float:
	nav.update(to.x, to.y)
	var p := from
	var n := 0.0
	for k in 5000:
		if p.distance_to(to) < Lantern.REACH - 0.1:
			return n
		var d := nav.dir_to(p.x, p.y)
		if d == Vector2.ZERO:
			return n + p.distance_to(to) if p.distance_to(to) < nav.cell * 2.0 else INF
		p += d * STEP
		n += STEP
	return INF


func test_the_round_and_the_hook_fit_one_burn_with_room_for_a_fight() -> String:
	var nav := Nav.new(lit_grid, lit_grid.bounds)
	var ls: Array = b.quest.lantern.lamps
	var stops: Array = ls.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z))
	var hook: Vector3 = b.quest.lantern.hook.land
	stops.append(Vector2(hook.x, hook.z))
	var total := 0.0
	var legs: Array = []
	for i in range(stops.size() - 1):
		var leg := _walk(nav, stops[i], stops[i + 1])
		if leg == INF:
			return "no way from stop %d to stop %d" % [i + 1, i + 2]
		legs.append(snappedf(leg, 0.1))
		total += leg
	var secs := total / Player.WALK
	print("    the round: %.1f m, %.1f s at a walk (legs %s)" % [total, secs, legs])
	if secs > Lantern.BURN - SPARE_FOR_A_FIGHT:
		return "the round takes %.0f s of a %.0f s burn at a walk" % [secs, Lantern.BURN]
	if secs < Lantern.BURN * 0.4:
		return "the round is a %.0f s stroll: no hurry in it" % secs
	return ""


func test_each_lamp_catches_in_order_at_night() -> String:
	var l := _lantern_lit()
	for i in 7:
		if _touch(l, i, NIGHT) != "TOUCH THE LAMP":
			return "lamp %d offered nothing" % (i + 1)
		var e := l.events
		if l.round != i + 1 or e.size() != 1 or String(e[0].kind) != "lamp_caught" or int(e[0].i) != i:
			return "lamp %d didn't catch: round %d, %s" % [i + 1, l.round, _kinds(l)]
		l.events.clear()
		if i > 0 and l.near(_stand_by(l.lamps()[i - 1]), NIGHT).get("prompt", "") == "TOUCH THE LAMP":
			return "a lamp already burning offers the touch again"
	return ""


func test_a_lamp_out_of_order_puts_them_all_out() -> String:
	var l := _lantern_lit()
	_touch(l, 0, NIGHT)
	_touch(l, 1, NIGHT)
	l.events.clear()
	_touch(l, 3, NIGHT)
	if l.round != 0 or _kinds(l) != ["round_lost"]:
		return "the fourth lamp before the third left round %d" % l.round
	_touch(l, 2, NIGHT)
	return "" if l.round == 0 and _kinds(l).is_empty() else "out of order from a dark round should do nothing"


func test_by_day_the_lamp_only_answers_with_a_line() -> String:
	var l := _lantern_lit()
	if _touch(l, 0, DAY) != "TOUCH THE LAMP" or l.round != 0 or _kinds(l) != ["day"]:
		return "by day the lamp should catch nothing and draw the line"
	return ""


func test_the_round_is_lost_to_a_dying_light_and_to_a_dip_and_held_in_rain() -> String:
	var l := _lantern_lit()
	_touch(l, 0, NIGHT)
	_touch(l, 1, NIGHT)
	var here := _stand_by(l.lamps()[1])
	l.update(Lantern.BURN * 2.0, here, { "night": true, "rain": true, "outdoors": true })
	if l.round != 2 or not l.lit():
		return "rain outdoors should hold the flame and the round"
	l.events.clear()
	l.update(Lantern.BURN, here, NIGHT)
	if l.round != 0 or _kinds(l) != ["died", "round_lost"]:
		return "the round should die with the light"
	l.dip()
	_touch(l, 0, NIGHT)
	l.events.clear()
	l.dip()
	return "" if l.round == 0 and _kinds(l) == ["dipped", "round_lost"] else "a dip should drown the round"


func test_the_hook_refuses_until_the_chest_is_home_and_the_round_walked() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("chest in hand")
	l.events.clear()
	var at: Vector3 = l.data.hook.land
	var hang := func() -> String:
		var o := l.near(at, NIGHT)
		if o.has("use"):
			(o.use as Callable).call()
		return String(o.get("prompt", ""))
	if hang.call() != "HANG THE LANTERN" or _kinds(l) != ["hang_refused"] or l.lamp != "carried":
		return "with the chest on his back the hook should refuse"
	l.return_chest()
	l.events.clear()
	if hang.call() != "HANG THE LANTERN" or _kinds(l) != ["hang_refused"] or l.lamp != "carried":
		return "with no lamp lit the hook should refuse"
	for i in 7:
		l.touch(i, true)
	l.events.clear()
	if hang.call() != "HANG THE LANTERN" or _kinds(l) != ["hung"] or l.lamp != "hung" or l.feast != "on":
		return "with the alms home and the round walked the hook should take it"
	return ""


func test_the_stand_offers_only_in_the_light_with_the_chest_on_his_back() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("chest in hand")
	l.events.clear()
	var at := _stand_by(l.data.stand.at)
	if at == Vector3.INF:
		return "nowhere to stand at the alms stand"
	if l.near(at).get("prompt", "") != "PUT THE CHEST BACK":
		return "lit, with the chest, the stand should take it"
	l.fuel = 0.0
	if not l.near(at).is_empty():
		return "unlit, the stand isn't there, and must offer nothing"
	l.fuel = Lantern.BURN
	var look := LanternLook.new().setup(l, null)
	var least := INF
	for i in 600:
		l.fuel = lerpf(Lantern.EBB, 0.01, i / 600.0)
		look.update(1.0 / 60.0, true)
		least = minf(least, look.reach())
	look.free()
	var reach := Lantern.REACH + PastDress.STAND_REACH_HALF.length() + Player.RADIUS
	if least < reach:
		return "the ring sinks to %.2f m, inside the %.2f m from which the stand is offered" % [least, reach]
	l.fuel = Lantern.BURN
	(l.near(at).use as Callable).call()
	return "" if l.chest == "returned" and _kinds(l) == ["chest_returned"] else "the chest didn't go home"


func _look_at_night(l: Lantern) -> LanternLook:
	var look := LanternLook.new().setup(l, null)
	for i in 30:
		look.update(1.0 / 60.0, true)
	return look


func _burning(look: LanternLook) -> Array:
	return Array(look.lamps_alight())


func test_lamps_burn_as_they_catch_and_go_out_together() -> String:
	var l := _lantern_lit()
	var look := _look_at_night(l)
	var err := ""
	if look.street.size() != 7 or not _burning(look).is_empty():
		err = "seven dark lamps before the round, not %s" % [_burning(look)]
	for i in 3:
		l.touch(i, true)
	for i in 30:
		look.update(1.0 / 60.0, true)
	if err == "" and _burning(look) != [0, 1, 2]:
		err = "three caught, burning %s" % [_burning(look)]
	l.touch(5, true)
	for e: Dictionary in l.events:
		look.heard(e, Vector3.ZERO)
	l.events.clear()
	look.update(1.0 / 60.0, true)
	if err == "" and not _burning(look).is_empty():
		err = "a lamp out of order left %s burning" % [_burning(look)]
	look.free()
	return err


func test_the_hook_flinches_the_ring_when_it_refuses_and_holds_the_lantern_when_it_takes_it() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("chest in hand")
	l.events.clear()
	var look := _look_at_night(l)
	var full := look.reach()
	l.hang()
	for e: Dictionary in l.events:
		look.heard(e, Vector3.ZERO)
	l.events.clear()
	var least := full
	for i in 90:
		look.update(1.0 / 60.0, true)
		least = minf(least, look.reach())
	var err := ""
	if least > full * 0.75:
		err = "the ring barely flinched at the hook: %.2f of %.2f m" % [least, full]
	elif not is_equal_approx(look.reach(), full) or look.on_hook.visible:
		err = "after the flinch the ring should be whole and the hook empty"
	l.skip_to("Feast Night")
	look.update(1.0 / 60.0, true)
	if err == "" and not look.on_hook.visible:
		err = "hung, the lantern should be on the hook"
	look.free()
	return err


func test_a_dark_lantern_tried_on_the_hook_gives_no_light_and_spares_the_line() -> String:
	var l := Lantern.new().setup(b.quest)
	l.take_lantern()
	l.events.clear()
	var look := _look_at_night(l)
	look.carried = LanternLook.carried_lantern()
	look.add_child(look.carried)
	(Engine.get_main_loop() as SceneTree).root.add_child(look)
	var err := ""
	if (look.carried.get_node("Light") as Light3D).visible or (look.carried.get_node("Flame") as Node3D).visible:
		err = "a dark lantern comes into his hand burning"
	l.hang()
	var kinds: Array = l.events.map(func(e: Dictionary) -> String: return e.kind)
	if err == "" and (kinds != ["hang_dark"] or Barks.ON.lantern.has("hang_dark")):
		err = "a dark lantern tried on the hook raised %s" % [kinds]
	for e: Dictionary in l.events:
		look.heard(e, Vector3.ZERO)
	look.update(0.5, true)
	if err == "" and not look.lifted.visible:
		err = "he never lifted it to the hook"
	if err == "" and (look.lifted.get_node("Light") as Light3D).visible:
		err = "the dark lantern lit the hearth as he lifted it"
	look.free()
	return err


func test_after_the_quest_every_lamp_burns() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("the morning after")
	var look := _look_at_night(l)
	var lit := _burning(look)
	look.free()
	return "" if lit.size() == 7 else "after the quest only %s burn" % [lit]


func test_the_chest_stands_on_its_stand_once_it_is_home() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("chest in hand")
	var look := _look_at_night(l)
	var err := "" if not look.on_stand.visible else "the stand holds the chest before it is home"
	l.return_chest()
	look.update(1.0 / 60.0, true)
	if err == "" and not look.on_stand.visible:
		err = "the chest isn't on its stand once it is home"
	look.free()
	return err
