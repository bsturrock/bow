extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


static func _room() -> Rect2:
	return Rect2(-11.5, 133.0, 28.0, 26.0)


func test_the_lab_is_this_summers() -> String:
	for p: Dictionary in b.pieces:
		if p.group == "X" and Era.shown(int(p.get("era", 0)), false).x > 0.5:
			return "a %s of the lab stands sixty years ago at %s" % [p.kind, MapBuilder._centre(p)]
	for c: Dictionary in b.colliders:
		if _room().grow(-0.2).has_point(EraWorld.rect_of(c).get_center()) and int(c.get("era", 0)) == 0:
			return "a %s in the lab stops him sixty years ago" % c.kind
	for j: Dictionary in b.quest.journals:
		if _room().has_point(j.at) and int(j.get("era", 0)) != Era.PRESENT:
			return "%s lies there sixty years ago" % j.line
	for id: int in [MapBuilder.LAB_DOOR, MapBuilder.LAB_CAGE]:
		var g: Dictionary = b.gates.filter(func(q: Dictionary) -> bool: return int(q.id) == id)[0]
		if int(g.collider.get("era", 0)) != Era.PRESENT:
			return "%s stands sixty years ago" % g.name
	return "" if not b.occluders.X.has("era") and not b.roofs.X.has("era") else "the room itself has a year, so its shared wall won't drop"


func test_a_hidden_lab_has_every_light_off() -> String:
	var era := _small()
	var fires := Firelight.new()
	var lab_lights: Array = []
	for l: Dictionary in b.lights:
		if String(l.get("area", "")) != "X":
			continue
		var node := fires.add(l, false)
		lab_lights.append(node)
		era.add_light(node, int(l.get("era", 0)), Vector2.INF, "X")
	var lit := func() -> int: return lab_lights.filter(func(n: Light3D) -> bool: return n.visible).size()
	era.hidden.X = true
	era.update(DT, Vector3.ZERO)
	var err := "" if lit.call() == 0 else "%d of the sealed lab's lights are on" % lit.call()
	era.hidden.erase("X")
	era.update(DT, Vector3.ZERO)
	if err == "" and (lit.call() != lab_lights.size() or lab_lights.is_empty()):
		err = "%d of %d lights on in the open lab" % [lit.call(), lab_lights.size()]
	fires.free()
	return err


func test_standing_by_a_round_thing_never_moves_him() -> String:
	var tank := { "type": "circle", "pos": [5.0, 5.0], "r": 0.65, "h": 2.5, "kind": "prop", "era": Era.PRESENT }
	var era := _small([tank])
	var by_its_side := Vector3(5, 0, 5) + Vector3(1, 0, 1).normalized() * (0.65 + Player.RADIUS)
	if era.unstuck(by_its_side, Player.RADIUS) != by_its_side:
		return "he's pushed off a tank he only stands beside"
	return "" if era.unstuck(Vector3(5, 0, 5), Player.RADIUS) != Vector3(5, 0, 5) else "he's left inside a tank"


static func _small(solids: Array = []) -> EraWorld:
	var grid := WorldGrid.new(solids.filter(Era.in_present))
	grid.bounds = Rect2(-60, -60, 120, 120)
	var era := EraWorld.new()
	era.cave = Rect2(0, 0, 20, 20)
	era.mouth = Rect2(19, 8, 1, 4)
	return era.setup(grid, {}, solids.filter(func(s: Dictionary) -> bool: return not Era.in_present(s)))


static func _bench() -> Dictionary:
	return { "type": "box", "min": [5.0, 5.0], "max": [7.0, 7.0], "h": 1.0, "kind": "prop", "era": Era.PRESENT }


static func _rock() -> Dictionary:
	return { "type": "box", "min": [10.0, 5.0], "max": [12.0, 7.0], "h": 3.0, "kind": "stone", "era": Era.PAST }


static func _stand(era: EraWorld, at: Vector3, secs: float) -> void:
	for i in roundi(secs / DT):
		era.update(DT, at)


static func _ground(era: EraWorld) -> String:
	var bench := not era.grid.is_clear(6, 6, 0.1)
	var rock := not era.grid.is_clear(11, 6, 0.1)
	return "cave" if rock and not bench else ("lab" if bench and not rock else "both" if bench else "neither")


func test_the_cave_opens_whole_at_the_lights_touch_and_holds() -> String:
	var era := _small([_bench(), _rock()])
	var turns: Array = []
	era.on_cave = func() -> void: turns.append(era.cave_open)
	era.reach = 5.5
	era.lit = true
	_stand(era, Vector3(26, 0, 10), 3.0)
	if era.cave_open or _ground(era) != "lab":
		return "6 m off, the light already turned it: %s" % _ground(era)
	_stand(era, Vector3(24, 0, 10), 1.0)
	if not era.cave_open or _ground(era) != "cave":
		return "the light on the door leaves %s" % _ground(era)
	for i in 600:
		era.reach = 4.25 + 1.25 * sin(i * 0.3)
		era.update(DT, Vector3(25, 0, 10))
	if turns != [true]:
		return "a guttering light turned it %s" % [turns]
	_stand(era, Vector3(30, 0, 10), 1.0)
	return "" if turns == [true, false] and _ground(era) == "lab" else "out of the light's reach: %s, %s" % [turns, _ground(era)]


func test_in_the_cave_the_light_holds_it_and_its_end_closes_it() -> String:
	var era := _small([_bench(), _rock()])
	era.reach = 3.0
	era.lit = true
	_stand(era, Vector3(2, 0, 2), 3.0)
	if not era.cave_open or not era.lit_at(Vector2(19, 19)) or not era.cave_whole():
		return "he's in it with the light, and open %s, its far corner lit %s, whole %s" % [era.cave_open, era.lit_at(Vector2(19, 19)), era.cave_whole()]
	era.lit = false
	_stand(era, Vector3(2, 0, 2), EraWorld.CLOSE_T + 0.1)
	if era.cave_open or _ground(era) != "lab" or era.beyond_r > 0.0:
		return "the light gone: open %s, %s, its disc %.1f m" % [era.cave_open, _ground(era), era.beyond_r]
	return ""


func test_the_deads_map_reads_the_open_cave_as_it_stands() -> String:
	var era := _small([_bench(), _rock()])
	era.lit = true
	_stand(era, Vector3(18, 0, 10), 2.0)
	var seen: Array = []
	era.present(func() -> void: seen.append(_ground(era)))
	return "" if seen == ["cave"] and _ground(era) == "cave" else "the dead's map read %s" % [seen]


func test_a_gate_with_a_year_goes_and_comes_with_the_room() -> String:
	var door := { "type": "box", "min": [18.9, 8.0], "max": [19.9, 12.0], "h": 3.0, "kind": "building", "era": Era.PRESENT }
	var era := _small()
	var blocked := func() -> bool: return not era.grid.is_clear(19.4, 10, 0.1)
	var live := era.stand(door)
	if not blocked.call():
		return "the door doesn't stand"
	era.ring(Vector2(22, 10), 5.5, 1.0)
	if blocked.call():
		return "the door stands in the light"
	era.fall(live)
	era.ring(Vector2.ZERO, 0.0, 0.0)
	if blocked.call():
		return "opened in the light, it's shut again after"
	era.ring(Vector2(22, 10), 5.5, 1.0)
	live = era.stand(door)
	if blocked.call():
		return "shut in the light, it stands in the light"
	era.ring(Vector2.ZERO, 0.0, 0.0)
	return "" if blocked.call() else "shut in the light, it's gone after"


const STEP := 0.25
const BEFORE_IT := Vector2(19.0, 146.0)


func _under(state := "sealed") -> Dictionary:
	var grid := WorldGrid.new(b.colliders)
	grid.bounds = b.layout.bounds()
	var era := EraWorld.new()
	era.cave = b.quest.cave.rect
	era.mouth = b.quest.cave.door
	era.setup(grid, {}, b.era_colliders)
	var gates := Gates.new()
	gates.era = era
	gates.setup(b.gates, grid, false)
	var lab := Lab.new().setup(b.quest, gates, null, null)
	lab.era = era
	lab.state = state
	if state in ["open", "asking", "told", "done"]:
		gates.open(gates.by_id(MapBuilder.LAB_DOOR))
	if state in ["freed", "fight", "done"]:
		gates.open(gates.by_id(MapBuilder.LAB_CAGE))
	return { "grid": grid, "era": era, "gates": gates, "lab": lab }


static func _free(w: Dictionary) -> void:
	w.lab.free()
	w.gates.free()


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / STEP), floori(p.y / STEP))


static func _mid(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * STEP


static func _flood(grid: WorldGrid, from: Vector2, within: Rect2) -> Dictionary:
	var seen := { _cell(from): true }
	var todo: Array = [_cell(from)]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var p := _mid(c + d)
			if not seen.has(c + d) and within.has_point(p) and grid.is_clear(p.x, p.y, Player.RADIUS):
				seen[c + d] = true
				todo.append(c + d)
	return seen


static func _opened(w: Dictionary) -> void:
	(w.era as EraWorld).ring(BEFORE_IT, EraWorld.LIGHT_R, 1.0)


static func _dark(w: Dictionary) -> void:
	(w.era as EraWorld).ring(BEFORE_IT, 0.0, 0.0)


func test_the_cave_is_one_floor_shut_but_for_its_mouth() -> String:
	var w := _under()
	_opened(w)
	var grid: WorldGrid = w.grid
	var walked := _flood(grid, BEFORE_IT, _room().grow(3.0))
	var err := ""
	var clear := 0
	var reached := 0
	var left: Array = []
	for j in roundi(26.0 / STEP):
		for i in roundi(28.0 / STEP):
			var c := _cell(Vector2(-11.5, 133) + Vector2(i + 0.5, j + 0.5) * STEP)
			var p := _mid(c)
			if grid.is_clear(p.x, p.y, Player.RADIUS) and _room().grow(-0.6).has_point(p):
				clear += 1
				reached += int(walked.has(c))
				if not walked.has(c):
					left.append(p - _room().position)
	for c: Vector2i in walked:
		var p := _mid(c)
		if not _room().has_point(p) and p.x < 16.5:
			err = "he walks out through the rock at %s" % p
	for side: Vector2 in [Vector2(-5.0, 145.0), Vector2(8.0, 150.0)]:
		if not walked.has(_cell(side)):
			err = "from the antechamber he can't reach %s" % side
	_free(w)
	if err != "":
		return err
	return "" if reached == clear and clear * STEP * STEP > 300.0 else "he reaches %d of %d clear spots, not %s" % [reached, clear, left]


func test_no_rock_of_the_cave_shows_through_the_shared_wall() -> String:
	for p: Dictionary in b.pieces:
		if p.group != CaveDress.GROUP or p.kind != "obox":
			continue
		var turned := Basis.from_euler(Vector3(p.rot[0], p.rot[1], p.rot[2]))
		for k in 8:
			var v := turned * (Vector3(p.size[0], p.size[1], p.size[2]) * Vector3(0.5 if k & 1 else -0.5, 0.5 if k & 2 else -0.5, 0.5 if k & 4 else -0.5))
			if float(p.at[0]) + v.x > _room().position.x + 27.855:
				return "rock at %s reaches x %.2f" % [p.at, float(p.at[0]) + v.x]
	return ""


func test_the_name_is_the_caves_in_the_light() -> String:
	var w := _under()
	var here := Whereabouts.new(b.layout)
	here.era = w.era
	var today := here._name(here.place_at(2, 146).area)
	_opened(w)
	var then := here._name(here.place_at(2, 146).area)
	_free(w)
	return "" if today == "Anselm's Laboratory" and then == "The Cave" else "today %s, then %s" % [today, then]
