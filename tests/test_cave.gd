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
