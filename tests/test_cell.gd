extends RefCounted
## The ferryman's cell under the church: the floodgate key is on his body behind a padlocked door, and the
## sledgehammer that breaks it lies in one of the Undercroft's spots, a different one from game to game.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _cell(gates: Gates) -> Dictionary:
	for g: Dictionary in gates.list:
		if int(g.id) == MapBuilder.CELL_DOOR:
			return g
	return {}


func _quests() -> Quests:
	var gates := Gates.new()
	var grid := WorldGrid.new(b.colliders.duplicate())
	var box: Dictionary = b.world().box
	grid.bounds = Rect2(box.x0, box.z0, float(box.x1) - float(box.x0), float(box.z1) - float(box.z0))
	gates.setup(b.gates, grid, false)
	return Quests.new().setup(b.quest, gates, null, null)


func _free(q: Quests) -> void:
	q.gates.free()
	q.free()


## Where the hunter can stand in the Undercroft, flooded out from the passage (0.25 m steps).
func _reach(grid: WorldGrid) -> Dictionary:
	var u: Dictionary = b.layout.buildings["U"]
	var o := MapLayout._v2(u.at)
	var size := MapLayout._v2(u.size)
	var step := 0.25
	var seen := {}
	var todo: Array = [Vector2i(roundi(20.0 / step), roundi(10.0 / step))]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or c.x < 0 or c.y < 0 or c.x * step > size.x or c.y * step > size.y:
			continue
		if not grid.is_clear(o.x + c.x * step, o.y + c.y * step, Player.RADIUS):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			todo.append(c + d)
	return { "o": o, "step": step, "seen": seen }


## Can he stand within `reach` of the rect?
func _can_reach(fill: Dictionary, r: Array, reach: float) -> bool:
	for c: Vector2i in fill.seen:
		var p := Vector3(fill.o.x + c.x * fill.step, 0, fill.o.y + c.y * fill.step)
		if Quests._to_rect(r, p) < reach:
			return true
	return false


func test_the_key_is_on_the_ferryman_behind_a_padlocked_door() -> String:
	var q := _quests()
	var cell := _cell(q.gates)
	var key: Dictionary = b.quest.mill.key
	var err := ""
	if cell.is_empty() or String(cell.lock) != "cell" or q.cell != cell:
		err = "no cell door: %s" % [cell.keys()]
	elif String(key.get("on", "")) != "ferryman" or float(key.at.z) > float(cell.collider.min[1]):
		err = "the key isn't on him in the cell: %s" % [key]
	elif q.tool.is_empty() or String(q.tool.name) != "SLEDGEHAMMER" or b.quest.cell.spots.size() < 6:
		err = "the hammer: %s, %d spots" % [q.tool, b.quest.cell.spots.size()]
	_free(q)
	return err


## Shut, the key is out of reach (through the bars too); every one of the hammer's spots is in reach; smashed
## open, he walks in to the ferryman.
func test_the_spots_are_reachable_and_the_key_only_once_it_is_smashed() -> String:
	var q := _quests()
	var grid := q.gates.grid
	var key: Dictionary = b.quest.mill.key
	var shut := _reach(grid)
	if shut.seen.size() < 2000:
		q.gates.free()
		q.free()
		return "the passage reaches only %d steps" % shut.seen.size()
	var err := ""
	if _can_reach(shut, key.rect, Mill.REACH):
		err = "the key's in reach with the door shut"
	for s: Array in b.quest.cell.spots:
		var at: Vector3 = s[0]
		if err == "" and not _can_reach(shut, [at.x - 0.5, at.z - 0.5, at.x + 0.5, at.z + 0.5], Quests.CART_REACH):
			err = "the hammer at %s can't be reached" % at
	if err == "":
		q.place_tool("SLEDGEHAMMER", b.quest.cell.spots[0])
		q.take_tool()
		var front := Vector3(float(q.cell.at.x), 0, float(q.cell.at.y) + 0.9)
		var p: Dictionary = q.near(front)
		if String(p.get("prompt", "")) != "SMASH THE PADLOCK":
			err = "at the door with the hammer: %s" % [p]
		else:
			(p.use as Callable).call()
			if not q.cell.open or not _can_reach(_reach(grid), key.rect, Mill.REACH):
				err = "smashed, open %s, the key still out of reach" % q.cell.open
	_free(q)
	return err


func test_without_the_hammer_it_only_rattles() -> String:
	var q := _quests()
	var front := Vector3(float(q.cell.at.x), 0, float(q.cell.at.y) + 0.9)
	var p: Dictionary = q.near(front)
	var err := ""
	if not String(p.get("prompt", "")).begins_with("PADLOCKED"):
		err = "prompt %s" % [p]
	else:
		(p.use as Callable).call()
		if q.cell.open or q.events.back().kind != "padlocked":
			err = "open %s, events %s" % [q.cell.open, q.events]
	_free(q)
	return err


func test_the_hammer_lies_somewhere_else_from_game_to_game() -> String:
	var seen := {}
	for k in 30:
		var q := _quests()
		seen[q.tool.at] = true
		_free(q)
	return "" if seen.size() >= 3 else "%d spots in 30 games" % seen.size()
