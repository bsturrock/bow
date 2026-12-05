extends RefCounted
## The smithy quest on Hallowmere: the smithy stands closed in the village with wide doors the camera
## sees, locked until the key from the smith's cart opens them; its anvil is out of reach until then.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _gates() -> Gates:
	var gates := Gates.new()
	gates.setup(b.gates, WorldGrid.new(b.colliders.duplicate()), false)
	return gates


## In front of the smithy's doors, outside: a step out from the wall the door is in.
func _at_door() -> Vector3:
	var at := Vector2.ZERO
	for g: Dictionary in b.gates:
		if int(g.id) == MapBuilder.SMITHY_DOOR:
			at = g.at
	return Vector3(at.x + 1.0, 0, at.y)


func test_the_smithy_is_closed_with_wide_doors_the_camera_sees() -> String:
	if not b.quest.has("smithy") or not b.quest.has("smith_key"):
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
	# the camera looks from the south-east: the door must be in the east or south wall
	if not (is_equal_approx(at.x, float(r[2])) or is_equal_approx(at.y, float(r[3]))):
		return "door at %s, not on the east or south wall of %s" % [at, r]
	if String(door.get("lock", "")) == "" or int(door.cost) != 0 or door.collider.kind != "building":
		return "door %s" % [door]
	return ""


## Shut, the doors keep everyone out of the smithy (nav can't reach the anvil); open, it's walk-in.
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
		# beside the anvil (its own collider fills its cell)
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
		if q.door.open or q.events.back().kind != "locked":
			err = "the locked door opened (%s)" % [q.events]
	if err == "" and gates.buy(q.door, 99999) != 0:
		err = "the smithy's doors could be bought"
	var cr: Array = b.quest.smith_key.rect
	var by_cart := Vector3((float(cr[0]) + float(cr[2])) / 2.0, 0, float(cr[3]) + 0.45)
	n = q.near(by_cart)
	if err == "" and n.get("prompt", "") != "TAKE THE KEY":
		err = "by the smith's nightstand: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if not q.has_key or not q.near(by_cart).is_empty():
			err = "searched: key %s, still %s" % [q.has_key, q.near(by_cart)]
	n = q.near(at)
	if err == "" and n.get("prompt", "") != "UNLOCK THE SMITHY":
		err = "back at the door: %s" % [n]
	if err == "":
		(n.use as Callable).call()
		if not q.door.open or not q.opened or not q.near(at).is_empty():
			err = "unlocked: open %s, still %s" % [q.door.open, q.near(at)]
	if err == "" and q.events.map(func(e: Dictionary) -> String: return e.kind) != ["locked", "key", "opened"]:
		err = "events %s" % [q.events]
	q.free()
	gates.free()
	return err


## Prompts only right up against the thing: none from 2 m off the nightstand or the doors.
func test_prompts_only_up_close() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	var cr: Array = b.quest.smith_key.rect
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


## The locked line is said the first time the doors are tried; after that they only rattle.
func test_the_locked_line_only_once() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	q.use_door()
	var first := q.say_id
	q._process(Quests.RATTLE_EVERY + Quests.SAY_GAP + 0.1)
	q.use_door()
	var err := "" if first == "smithy_locked" and q.say_id == "" and q.events.size() == 2 else 		"first %s, then %s, %d rattles" % [first, q.say_id, q.events.size()]
	q.free()
	gates.free()
	return err


## Mashing E at the locked doors rattles them now and then, not every press.
func test_a_mashed_door_rattles_now_and_then() -> String:
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	for i in 5:
		q.use_door()
	var n := q.events.size()
	q.free()
	gates.free()
	return "" if n == 1 else "%d rattles from 5 presses at once" % n


## The quest's lines and sounds are in the game.
func test_its_lines_and_sounds_load() -> String:
	for id: String in Quests.LINES.values():
		if not Dialogue.LINES.has(id) or not ResourceLoader.exists(Dialogue.DIR + String(Dialogue.LINES[id].file) + ".wav"):
			return "line %s" % id
	for cue: String in ["door_try_locked", "key_pickup", "key_unlock", "door_open"]:
		if not Sfx.CUES.has(cue):
			return "cue %s" % cue
		for f: String in Sfx.CUES[cue].files:
			if not ResourceLoader.exists(Sfx.DIR + f + ".wav"):
				return "%s has no %s" % [cue, f]
	return ""


## A line waits for its sound effect to finish, and at least SAY_GAP (no sounds here: just the gap).
func test_lines_wait_for_their_sounds() -> String:
	var gates := _gates()
	var d := Dialogue.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	var q := Quests.new().setup(b.quest, gates, d, null)
	q.take_key()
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


## From inside the smithy he can see out of its back (north) wall's windows, not through the wall between.
func test_the_smithy_has_windows_out_back() -> String:
	var grid := b.full_grid()
	grid.bounds = b.layout.bounds()
	var o := Occlusion.new().setup(b.occluders, [], grid)
	var r: Array = b.quest.smithy.rect
	var x0 := float(r[0])
	var z0 := float(r[1])
	var through := o.clear_line(Vector2(x0 + 2.0, z0 + 2.5), Vector2(x0 + 2.0, z0 - 5.0))     # the first window
	var wall := o.clear_line(Vector2(x0 + 4.0, z0 + 2.5), Vector2(x0 + 4.0, z0 - 5.0))        # between windows
	if not through:
		return "can't see out of the north window"
	return "" if not wall else "sees through the north wall between its windows"



## The workbench is used from inside the smithy, right up to it; not through the wall from outside.
func test_the_workbench_is_used_from_inside() -> String:
	var wb := Workbench.new().setup(b.quest)
	var front: Vector2 = b.quest.smithy.bench_front
	var out: Vector2 = b.quest.smithy.bench_out
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y)
	if not wb.near(at.call(front)):
		return "not at the bench from in front of it"
	if wb.near(at.call(front + out * 1.9)):
		return "at the bench from 2.5 m"
	# out the back, 0.5 m past the wall the forge stands against
	var r: Array = b.quest.smithy.rect
	var behind := Vector2(float(r[0]) - 0.5 if out.x > 0.0 else float(r[2]) + 0.5, front.y)
	if wb.near(at.call(behind)):
		return "at the bench through the wall"
	return ""


## The workbench is the forge: the thing across from the door with the coals on it.
func test_the_workbench_is_the_forge() -> String:
	var r: Array = b.quest.smithy.rect
	var bench: Array = b.quest.smithy.bench
	var front: Vector2 = b.quest.smithy.bench_front
	# against the back wall (the door is east), and he stands on the room side of it
	if absf(float(bench[0]) - float(r[0])) > 0.3:
		return "the bench isn't against the back wall: %s in %s" % [bench, r]
	return "" if front.x > float(bench[2]) else "he'd stand behind it: %s" % front


## Buying a rank needs the points, costs the bow's price, and stops at six.
func test_the_workbench_charges() -> String:
	var bow := Bow.create()
	if Workbench.upgrade(bow, "damage", 499).error != "NOT ENOUGH POINTS" or Bow.level(bow) != 0:
		return "bought without the points"
	var r := Workbench.upgrade(bow, "damage", 600)
	if r.error != "" or int(r.spent) != 500 or Bow.rank_of(bow, "damage") != 1:
		return "first upgrade: %s" % [r]
	for i in 5:
		Workbench.upgrade(bow, "damage", 99999)
	r = Workbench.upgrade(bow, "damage", 99999)
	return "" if r.error == "DAMAGE MAXED" and int(r.spent) == 0 else "a seventh rank: %s" % [r]
