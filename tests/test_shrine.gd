extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _shrine() -> Shrine:
	return Shrine.new().setup(b.quest, null, null, 3)


func _front() -> Vector3:
	var f: Vector2 = b.quest.shrine.front
	return Vector3(f.x - 0.4, 0, f.y)


static func _run(s: Shrine, secs: float) -> void:
	var t := 0.0
	while t < secs:
		s._process(0.05)
		t += 0.05


func test_everything_is_where_the_brief_puts_it() -> String:
	var l := b.layout
	if not b.quest.has("shrine") or not b.quest.has("shed") or (b.quest.get("bells", {}) as Dictionary).size() != 3:
		return "quest data: %s" % [b.quest.keys()]
	var c: Vector2 = b.quest.shrine.at
	if l.area_at(c.x, c.y) != "O" or c.y < 16.0:
		return "the shrine at %s: not in the orchard's south" % c
	if b.path_dist(c.x, c.y) < 12.0:
		return "the shrine is %.1f m off the path: in the open" % b.path_dist(c.x, c.y)
	var shed: Array = b.quest.shed.rect
	if l.area_at((shed[0] + shed[2]) / 2.0, (shed[1] + shed[3]) / 2.0) != "G":
		return "the shed isn't in the graveyard"
	var want := { "sun": "C", "water": "L", "earth": "G" }
	for sym: String in want:
		var p: Vector2 = b.quest.bells[sym].at
		if l.area_at(p.x, p.y) != want[sym] and not (sym == "water" and l.tile_at(p.x, p.y) == MapLayout.LAKE):
			return "the %s bell at %s is in %s" % [sym, p, l.area_at(p.x, p.y)]
	var lines: Array = (b.quest.get("journals", []) as Array).map(func(j: Dictionary) -> String: return j.line).filter(
		func(id: String) -> bool: return id in ["journal_shrine", "journal_church"])
	if lines != ["journal_shrine", "journal_church"] or not Dialogue.LINES.has("journal_shrine") or not Dialogue.LINES.has("journal_church"):
		return "journals %s" % [lines]
	var church: Vector2 = (b.quest.journals as Array).filter(func(j: Dictionary) -> bool: return j.line == "journal_church")[0].at
	if l.area_at(church.x, church.y) != "C":
		return "the second journal isn't in the chapel"
	return ""


func test_all_of_it_can_be_reached() -> String:
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	var nav := Nav.new(grid, grid.bounds)
	var home: Vector2 = b.homes["S"]
	nav.update(home.x, home.y)
	var spots := { "shrine": _front() + Vector3(0.8, 0, 0), "cell": b.quest.shed.cell + Vector3(0, 0, 1.0) }
	for sym: String in b.quest.bells:
		var u: Array = b.quest.bells[sym].use
		var p := Vector2((float(u[0]) + float(u[2])) / 2.0, float(u[3]) + 0.7)
		spots[sym] = Vector3(p.x, 0, p.y)
	for k: String in spots:
		var p: Vector3 = spots[k]
		if nav.dist_at(p.x, p.z) >= Nav.FAR:
			return "%s at %s can't be reached" % [k, p]
	return ""


func test_the_locked_door_shuts_the_shed() -> String:
	var door := {}
	for g: Dictionary in b.gates:
		if int(g.id) == MapBuilder.KEEPER_DOOR:
			door = g
	if door.is_empty() or String(door.get("lock", "")) == "" or door.collider.kind != "building" or door.style != "door":
		return "door gate %s" % [door]
	if not b.occluders.has("keeper") or (b.occluders.keeper.rooms as Array).size() != 1:
		return "the shed has no room"
	var all: Array = b.colliders.duplicate()
	all.append(door.collider)
	var grid := WorldGrid.new(all)
	grid.bounds = b.layout.bounds()
	var nav := Nav.new(grid, grid.bounds)
	var home: Vector2 = b.homes["G"]
	nav.update(home.x, home.y)
	var c: Vector3 = b.quest.shed.cell
	if nav.dist_at(c.x, c.z + 1.0) < Nav.FAR:
		return "walked into the shed through the shut door"
	return ""


func test_the_heart_goes_back() -> String:
	var s := _shrine()
	var err := ""
	var n := s.near(_front())
	if n.get("prompt", "") != "TOUCH THE SHRINE":
		err = "dormant: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if s.state != "dormant" or s.events.back().kind != "click":
			err = "touching it did something: %s" % [s.events]
	var c: Vector3 = b.quest.shed.cell
	n = s.near(Vector3(c.x, 0, c.z + 0.85))
	if err == "" and n.get("prompt", "") != "TAKE THE STRANGE OBJECT":
		err = "by the cell: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		n = s.near(_front())
		if not s.has_cell or n.get("prompt", "") != "PLACE THE OBJECT IN THE SHRINE":
			err = "carrying it, at the shrine: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if s.state != "powered" or s.has_cell:
			err = "placed: %s" % s.state
	s.free()
	return err


func test_the_bells_in_its_order() -> String:
	var s := _shrine()
	var err := ""
	var order: Array = s.order
	if order.duplicate().map(func(x: String) -> String: return x) != order or not (order.has("sun") and order.has("water") and order.has("earth")):
		err = "order %s" % [order]
	s.ring(order[0])
	if err == "" and s.got != 0:
		err = "a bell counted before the shrine had power"
	s.has_cell = true
	s.place_cell()
	_run(s, 2.0)
	s.ring(order[0])
	_run(s, 2.0)
	s.ring(order[1])
	if err == "" and s.got != 2:
		err = "two right: got %d" % s.got
	_run(s, 2.0)
	s.ring(order[0])
	if err == "" and (s.got != 0 or s.events.back().kind != "wrong"):
		err = "a wrong bell didn't start it over (%d)" % s.got
	for k in 3:
		_run(s, 2.0)
		s.ring(order[k])
	if err == "" and s.state != "waking":
		err = "three right: %s" % s.state
	_run(s, Shrine.ANSWER_AFTER + Shrine.ARC_T + 0.5)
	if err == "" and s.state != "awake":
		err = "the energy never landed: %s" % s.state
	s.free()
	return err


func test_a_bell_rings_once_at_a_time() -> String:
	var s := _shrine()
	s.has_cell = true
	s.place_cell()
	s.ring(s.order[0])
	s.ring(s.order[0])
	var err := "" if s.got == 1 else "rung twice at once: got %d" % s.got
	s.free()
	return err


func test_its_gifts() -> String:
	var s := _shrine()
	s.wake()
	var pl := Player.new()
	var err := ""
	var n := s.near(_front(), pl.buffs)
	if n.get("prompt", "") != "STAND IN JUDGEMENT" or int(n.get("cost", 0)) != Buffs.PRICE0:
		err = "awake: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if s.offer.size() != 2 or s.offer[0] == s.offer[1] or s.choosing():
			err = "offer %s (choosing at once: %s)" % [s.offer, s.choosing()]
	s.choose(0)
	if err == "" and s.picked != "":
		err = "chose before the cards landed"
	_run(s, 2.5)
	if err == "" and not s.choosing():
		err = "the cards never landed"
	var want: String = s.offer[1] if s.offer.size() > 1 else ""
	s.choose(1)
	for e: Dictionary in s.events:
		if e.kind == "chosen":
			Buffs.grant(pl, String(e.id))
	_run(s, 1.5)
	if err == "" and (pl.buffs != [want] or s.use_t >= 0.0):
		err = "picked %s, holds %s" % [want, pl.buffs]
	n = s.near(_front(), pl.buffs)
	if err == "" and (n.has("cost") or String(n.get("prompt", "")) != "TOUCH THE SHRINE"):
		err = "a second gift the same round: %s" % [n.get("prompt")]
	s.round += 1
	n = s.near(_front(), pl.buffs)
	if err == "" and int(n.get("cost", 0)) != Buffs.PRICE0 + Buffs.PRICE_STEP:
		err = "the second costs %s" % [n.get("cost")]
	pl.buffs = Buffs.LIST.keys().slice(1)
	if err == "":
		(s.near(_front(), pl.buffs).use as Callable).call()
		if s.offer != [Buffs.LIST.keys()[0]]:
			err = "one left, offered %s" % [s.offer]
	s.cancel()
	pl.buffs = Buffs.LIST.keys()
	if err == "" and s.near(_front(), pl.buffs).get("prompt", "") != "TOUCH THE SHRINE":
		err = "holding all: %s" % [s.near(_front(), pl.buffs)]
	s.free()
	return err


func test_offers_never_repeat_or_hold_what_he_has() -> String:
	for k in 200:
		var held: Array = Buffs.LIST.keys().filter(func(_id: String) -> bool: return randf() < 0.4)
		var o := Buffs.offer(held)
		if o.size() != mini(2, Buffs.LIST.size() - held.size()) or (o.size() == 2 and o[0] == o[1]):
			return "held %s, offered %s" % [held, o]
		for id: String in o:
			if held.has(id):
				return "offered %s, already held" % id
	return ""


func test_buffs_change_him() -> String:
	var pl := Player.new()
	pl.hp = 60.0
	Buffs.grant(pl, "flesh")
	if pl.max_hp != Buffs.FLESH_HP or pl.hp != 110.0:
		return "flesh: %.0f / %.0f" % [pl.hp, pl.max_hp]
	Buffs.take(pl, "flesh")
	if pl.max_hp != Buffs.BASE_HP or pl.hp != 100.0:
		return "flesh gone: %.0f / %.0f" % [pl.hp, pl.max_hp]
	Buffs.grant(pl, "stride")
	if not is_equal_approx(pl.walk_k, Buffs.STRIDE_WALK) or pl.drain_k != Buffs.STRIDE_DRAIN:
		return "stride: walk %.2f drain %.2f" % [pl.walk_k, pl.drain_k]
	for id: String in ["quickened", "vigil", "gleaning"]:
		Buffs.grant(pl, id)
	if pl.heal_delay != Buffs.HEAL_DELAY or pl.sense != Buffs.SENSE or pl.glean != Buffs.GLEAN:
		return "quick/vigil/glean: %.1f %.1f %.1f" % [pl.heal_delay, pl.sense, pl.glean]
	if Buffs.grant(pl, "stride"):
		return "stride granted twice"
	var a := Player.new()
	var c := Player.new()
	Buffs.grant(c, "stride")
	for p: Player in [a, c]:
		for k in 60:
			p.update(1.0 / 60.0, { "move": Vector2(1, 0), "sprint": true }, null)
	if not is_equal_approx(1.0 - c.stamina, (1.0 - a.stamina) * 0.5):
		return "stamina after 1 s: %.3f plain, %.3f striding" % [a.stamina, c.stamina]
	return ""


func test_second_rising() -> String:
	var pl := Player.new()
	Buffs.grant(pl, "rising")
	pl.hp = 10.0
	if pl.hurt(50.0):
		return "died with Second Rising"
	if pl.downed <= 0.0 or pl.hp != 1.0 or pl.buffs.has("rising"):
		return "after the blow: downed %.1f hp %.0f buffs %s" % [pl.downed, pl.hp, pl.buffs]
	if pl.hurt(50.0) or pl.hp != 1.0:
		return "hurt while down"
	var risen := false
	for k in 150:
		pl.update(1.0 / 60.0, { "move": Vector2(1, 0) }, null)
		risen = risen or pl.events.has("risen")
		if pl.downed > 0.0 and pl.pos.length() > 0.001:
			return "moved while down"
	if not risen or pl.hp != pl.max_hp * 0.5 or not pl.alive:
		return "risen %s, hp %.0f" % [risen, pl.hp]
	if not pl.hurt(200.0):
		return "a second killing blow didn't kill"
	return ""


func test_held_in_place() -> String:
	var pl := Player.new()
	pl.locked = true
	var f := pl.facing
	for k in 30:
		var shot := pl.update(1.0 / 60.0, { "move": Vector2(1, 0), "fire_down": true, "fire_pressed": true, "aim_point": Vector3(5, 0, 5) }, null)
		if not shot.is_empty():
			return "shot while held"
	if pl.pos.length() > 0.001 or pl.facing != f:
		return "moved %s or turned" % pl.pos
	return ""


func test_his_say() -> String:
	var s := _shrine()
	var said := func() -> Array:
		var out: Array = []
		for e: Dictionary in s.events:
			if e.kind == "say":
				out.append(String(e.line))
		s.events.clear()
		return out
	var err := ""
	s.has_cell = true
	s.place_cell()
	var got: Array = said.call()
	if got != [Shrine.LINES.powered]:
		err = "the heart in: %s" % [got]
	s.place_cell()
	s.wake()
	got = said.call()
	if err == "" and got != [Shrine.LINES.awake]:
		err = "woken: %s" % [got]
	_run(s, 2.0)
	var sh: Array = b.quest.shrine.rect
	s.notice(Vector3(float(sh[0]) - 20.0, 0, float(sh[1])))
	got = said.call()
	if err == "" and not got.is_empty():
		err = "from across the orchard: %s" % [got]
	s.notice(_front())
	s.notice(_front())
	got = said.call()
	if err == "" and got != [Shrine.LINES.near]:
		err = "coming up to it: %s" % [got]
	_run(s, 1.0)
	for k in 2:
		(s.near(_front(), []).use as Callable).call()
		_run(s, 2.5)
		s.choose(0)
		_run(s, 1.5)
		got = said.call()
		var want: Array = [Shrine.LINES.gift] if k == 0 else []
		if err == "" and got != want:
			err = "gift %d: %s" % [k + 1, got]
	s.free()
	return err


func test_the_watchmans_eye_widens_the_cone() -> String:
	var pl := Player.new()
	if pl.cone != Sight.CONE:
		return "plain cone %.0f" % pl.cone
	Buffs.grant(pl, "watch")
	if pl.cone != Buffs.WATCH_CONE:
		return "with the Eye, cone %.0f" % pl.cone
	var face := Vector2(0, 1)
	var side := Vector2.from_angle(PI / 2.0 - deg_to_rad(80.0)) * 10.0
	var behind := Vector2(0, -10)
	if Sight.in_view(Vector2.ZERO, face, side, Sight.half_cos(Sight.CONE), Sight.NEAR):
		return "80 degrees off, seen without the Eye"
	if not Sight.in_view(Vector2.ZERO, face, side, Sight.half_cos(pl.cone), Sight.NEAR):
		return "80 degrees off, unseen with the Eye"
	if Sight.in_view(Vector2.ZERO, face, behind, Sight.half_cos(pl.cone), Sight.NEAR):
		return "straight behind, seen with the Eye"
	Buffs.take(pl, "watch")
	return "" if pl.cone == Sight.CONE else "taken, cone %.0f" % pl.cone


func test_the_keeper_can_walk_his_rounds() -> String:
	var all: Array = b.colliders.duplicate()
	for g: Dictionary in b.gates:
		all.append(g.collider)
	var grid := WorldGrid.new(all)
	grid.bounds = b.layout.bounds()
	var nav := Nav.new(grid, grid.bounds)
	var beat: Array = b.quest.shed.beat
	nav.update(beat[0].x, beat[0].y)
	for p: Vector2 in beat:
		if b.layout.area_at(p.x, p.y) != "G" or p.x < 44.0:
			return "%s isn't in the east graveyard" % p
		if not grid.is_clear(p.x, p.y, 0.4) or nav.dist_at(p.x, p.y) >= Nav.FAR:
			return "he can't stand at %s" % p
	return ""


func test_the_room_list_can_be_read() -> String:
	var list: Array = b.quest.journals.filter(func(j: Dictionary) -> bool: return j.line == "inn_rooms")
	if list.size() != 1:
		return "%d room lists" % list.size()
	var at: Vector2 = list[0].at
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	var nav := Nav.new(grid, grid.bounds)
	nav.update(b.homes["I"].x, b.homes["I"].y)
	var s := _shrine()
	var stand := Vector3(at.x, 0, at.y + 0.7)
	var n := s.near(stand)
	s.free()
	if nav.dist_at(stand.x, stand.z) >= Nav.FAR:
		return "nobody can get to it"
	return "" if n.get("prompt", "") == "READ THE ROOM LIST" else "before it: %s" % [n]
