extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _gates() -> Gates:
	var gates := Gates.new()
	gates.setup(b.gates, WorldGrid.new(b.colliders.duplicate()), false)
	return gates


func _at_door() -> Vector3:
	var at := Vector2.ZERO
	for g: Dictionary in b.gates:
		if int(g.id) == MapBuilder.SMITHY_DOOR:
			at = g.at
	return Vector3(at.x + 1.0, 0, at.y)


func test_the_smithy_is_closed_with_wide_doors_the_camera_sees() -> String:
	if not b.quest.has("smithy") or not b.quest.has("smithy_key"):
		return "quest data: %s" % [b.quest.keys()]
	if not b.occluders.has("smithy") or b.occluders.smithy.rooms.size() != 1 or not b.roofs.has("smithy"):
		return "the smithy has no room or roof"
	var door := {}
	for g: Dictionary in b.gates:
		if int(g.id) == MapBuilder.SMITHY_DOOR:
			door = g
	if door.is_empty():
		return "no door"
	if float(door.width) < 2.4:
		return "a %.1f m doorway: a bottleneck" % float(door.width)
	var r: Array = b.quest.smithy.rect
	var at: Vector2 = door.at
	if not (is_equal_approx(at.x, float(r[2])) or is_equal_approx(at.y, float(r[3]))):
		return "door at %s, not on the east or south wall of %s" % [at, r]
	if String(door.get("lock", "")) == "" or int(door.cost) != 0 or door.collider.kind != "building":
		return "door %s" % [door]
	return ""


func test_the_doors_keep_the_anvil_out_of_reach_until_open() -> String:
	var home: Vector2 = b.homes["V"]
	var anvil: Vector2 = b.quest.smithy.anvil
	var res := ""
	for open: bool in [false, true]:
		var all: Array = b.colliders.duplicate()
		for g: Dictionary in b.gates:
			if not (open and int(g.id) == MapBuilder.SMITHY_DOOR):
				all.append(g.collider)
		var grid := WorldGrid.new(all)
		grid.bounds = b.layout.bounds()
		var nav := Nav.new(grid, grid.bounds)
		nav.update(home.x, home.y)
		var reach := nav.dist_at(anvil.x - 1.5, anvil.y) < Nav.FAR
		if reach != open:
			res = "doors %s: anvil %s" % ["open" if open else "shut", "reached" if reach else "out of reach"]
	return res


func test_the_key_opens_the_smithy() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	var err := ""
	var at := _at_door()
	var n := q.near(at)
	if n.get("prompt", "") != "TRY THE SMITHY DOOR":
		err = "at the door: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if q.keyed.smithy.door.open or q.events.back().kind != "locked":
			err = "the locked door opened (%s)" % [q.events]
	if err == "" and gates.buy(q.keyed.smithy.door, 99999) != 0:
		err = "the smithy's doors could be bought"
	var cr: Array = b.quest.smithy_key.rect
	var by_cart := Vector3((float(cr[0]) + float(cr[2])) / 2.0, 0, float(cr[3]) + 0.45)
	n = q.near(by_cart)
	if err == "" and n.get("prompt", "") != "TAKE THE KEY":
		err = "by the smith's nightstand: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if not q.keyed.smithy.has or not q.near(by_cart).is_empty():
			err = "searched: key %s, still %s" % [q.keyed.smithy.has, q.near(by_cart)]
	n = q.near(at)
	if err == "" and n.get("prompt", "") != "UNLOCK THE SMITHY":
		err = "back at the door: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if not q.keyed.smithy.door.open or not q.keyed.smithy.opened or not q.near(at).is_empty():
			err = "unlocked: open %s, still %s" % [q.keyed.smithy.door.open, q.near(at)]
	if err == "" and q.events.map(func(e: Dictionary) -> String: return e.kind) != ["locked", "key", "opened"]:
		err = "events %s" % [q.events]
	q.free()
	gates.free()
	return err


func test_prompts_only_up_close() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	var cr: Array = b.quest.smithy_key.rect
	var cx := (float(cr[0]) + float(cr[2])) / 2.0
	var door := _at_door()
	var err := ""
	if not q.near(Vector3(cx, 0, float(cr[3]) + 2.0)).is_empty():
		err = "the nightstand prompts from 2 m"
	elif q.near(Vector3(cx, 0, float(cr[3]) + 0.45)).is_empty():
		err = "no prompt at the nightstand"
	elif not q.near(door + Vector3(1.2, 0, 0)).is_empty():
		err = "the doors prompt from 2 m"
	q.free()
	gates.free()
	return err


func test_the_locked_line_only_once() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	q.use_door("smithy")
	var first := q.say_id
	q._process(Quests.RATTLE_EVERY + Quests.SAY_GAP + 0.1)
	q.use_door("smithy")
	var err := "" if first == "smithy_locked" and q.say_id == "" and q.events.size() == 2 else 		"first %s, then %s, %d rattles" % [first, q.say_id, q.events.size()]
	q.free()
	gates.free()
	return err


func test_a_mashed_door_rattles_now_and_then() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	for i in 5:
		q.use_door("smithy")
	var n := q.events.size()
	q.free()
	gates.free()
	return "" if n == 1 else "%d rattles from 5 presses at once" % n


func test_its_lines_and_sounds_load() -> String:
	var lines: Array = []
	for lock: Dictionary in Quests.KEYED.values():
		lines.append_array(lock.lines.values())
	for id: String in lines:
		if not Dialogue.LINES.has(id) or not ResourceLoader.exists(Dialogue.DIR + String(Dialogue.LINES[id].file) + ".wav"):
			return "line %s" % id
	for cue: String in ["door_try_locked", "key_pickup", "key_unlock", "door_open"]:
		if not Sfx.CUES.has(cue):
			return "cue %s" % cue
		for f: String in Sfx.CUES[cue].files:
			if not ResourceLoader.exists(Sfx.DIR + f + ".wav"):
				return "%s has no %s" % [cue, f]
	return ""


func test_lines_wait_for_their_sounds() -> String:
	var gates := _gates()
	var d := Dialogue.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	var q := Quests.new().setup(b.quest, gates, d, null)
	q.take_key("smithy")
	var err := "" if d.line == "" and q.say_id == "smithy_key" else "said at once: %s" % d.line
	q._process(Quests.SAY_GAP - 0.05)
	if err == "" and d.line != "":
		err = "said %.2f s early" % 0.05
	q._process(0.1)
	if err == "" and d.line != "smithy_key":
		err = "not said after the gap (%s)" % d.line
	q.free()
	d.free()
	gates.free()
	return err


func test_the_smithy_has_windows_out_back() -> String:
	var grid := b.full_grid()
	grid.bounds = b.layout.bounds()
	var o := Occlusion.new().setup(b.occluders, [], grid)
	var r: Array = b.quest.smithy.rect
	var x0 := float(r[0])
	var z0 := float(r[1])
	var through := o.clear_line(Vector2(x0 + 2.0, z0 + 2.5), Vector2(x0 + 2.0, z0 - 5.0))
	var wall := o.clear_line(Vector2(x0 + 4.0, z0 + 2.5), Vector2(x0 + 4.0, z0 - 5.0))
	if not through:
		return "can't see out of the north window"
	return "" if not wall else "sees through the north wall between its windows"


func test_the_workbench_is_used_from_inside() -> String:
	var wb := Workbench.new().setup(b.quest)
	var front: Vector2 = b.quest.smithy.bench_front
	var out: Vector2 = b.quest.smithy.bench_out
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y)
	if not wb.near(at.call(front)):
		return "not at the bench from in front of it"
	if wb.near(at.call(front + out * 1.9)):
		return "at the bench from 2.5 m"
	var r: Array = b.quest.smithy.rect
	var behind := Vector2(float(r[0]) - 0.5 if out.x > 0.0 else float(r[2]) + 0.5, front.y)
	if wb.near(at.call(behind)):
		return "at the bench through the wall"
	return ""


func test_the_workbench_and_the_forge_stand_apart() -> String:
	var r: Array = b.quest.smithy.rect
	var bench: Array = b.quest.smithy.bench
	var forge: Array = b.quest.machete.forge
	for thing: Array in [bench, forge]:
		if float(thing[0]) < float(r[0]) or float(thing[1]) < float(r[1]) or float(thing[2]) > float(r[2]) or float(thing[3]) > float(r[3]):
			return "%s is out of the smithy %s" % [thing, r]
	var apart := Vector2(maxf(float(forge[0]) - float(bench[2]), float(bench[0]) - float(forge[2])),
		maxf(float(forge[1]) - float(bench[3]), float(bench[1]) - float(forge[3]))).max(Vector2.ZERO).length()
	if apart < 1.0:
		return "the workbench %s and the forge %s are %.2f m apart" % [bench, forge, apart]
	if absf(float(bench[0]) - float(r[0])) > 0.3:
		return "the bench isn't against the back wall: %s in %s" % [bench, r]
	var front: Vector2 = b.quest.smithy.bench_front
	return "" if b.full_grid().is_clear(front.x, front.y, 0.3) else "nowhere to stand before the bench at %s" % front


func test_the_workbench_charges() -> String:
	var bow := Bow.create()
	if Workbench.upgrade(bow, "bow", "damage", 499).error != "NOT ENOUGH POINTS" or Ranks.level(bow) != 0:
		return "bought without the points"
	var r := Workbench.upgrade(bow, "bow", "damage", 600)
	if r.error != "" or int(r.spent) != 500 or Ranks.rank_of(bow, "damage") != 1:
		return "first upgrade: %s" % [r]
	for i in 5:
		Workbench.upgrade(bow, "bow", "damage", 99999)
	r = Workbench.upgrade(bow, "bow", "damage", 99999)
	return "" if r.error == "DAMAGE MAXED" and int(r.spent) == 0 else "a seventh rank: %s" % [r]


func test_the_shed_stays_locked_until_the_keeper_drops_its_key() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	var door: Dictionary = q.keyed.shed.door
	var at := Gates.mid(door) + Vector3(0, 0, 0.9)
	var err := ""
	var n := q.near(at)
	if n.get("prompt", "") != "TRY THE SHED DOOR":
		err = "at the door: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if door.open:
			err = "it opened with no key"
	var fell := Vector3(60.0, 0, -7.0)
	if err == "" and not q.near(fell).is_empty():
		err = "a key before he dropped one: %s" % [q.near(fell)]
	q.drop_key("shed", fell)
	n = q.near(fell + Vector3(0.6, 0, 0))
	if err == "" and n.get("prompt", "") != "TAKE THE KEY":
		err = "where he fell: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if q.carried_keys() != ["shed"] or q.keyed.smithy.has:
			err = "carried: %s" % [q.carried_keys()]
	n = q.near(at)
	if err == "" and n.get("prompt", "") != "UNLOCK THE SHED":
		err = "back with the key: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if not door.open or not q.carried_keys().is_empty() or q.keyed.smithy.door.open:
			err = "unlocked: open %s, carried %s" % [door.open, q.carried_keys()]
	q.free()
	gates.free()
	return err
