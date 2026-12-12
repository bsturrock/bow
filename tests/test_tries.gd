extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const SAY_BY := 3.0
const BACK_DOOR := 9

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


static func _mid(r: Array) -> Vector3:
	return Vector3((float(r[0]) + float(r[2])) / 2.0, 0, (float(r[1]) + float(r[3])) / 2.0)


static func _press(o: Dictionary) -> void:
	if o.has("use"):
		(o.use as Callable).call()


static func _says(system: String, attempt: Callable, events: Callable, line: String) -> String:
	var barks := Barks.new(Dialogue.new())
	var heard: Array = []
	for n in 2:
		(events.call() as Array).clear()
		attempt.call()
		for e: Dictionary in events.call():
			barks.heard(system, e)
		barks.update(SAY_BY)
		heard.append(barks.dialogue.line)
		barks.dialogue.stop()
	barks.dialogue.free()
	return "" if heard == [line, ""] else "%s: heard %s on the first try and %s on the second" % [line, heard[0], heard[1]]


func _gates() -> Gates:
	var gates := Gates.new()
	var grid := WorldGrid.new(b.colliders.duplicate())
	var box: Dictionary = b.world().box
	grid.bounds = Rect2(box.x0, box.z0, float(box.x1) - float(box.x0), float(box.z1) - float(box.z0))
	gates.setup(b.gates, grid, false)
	return gates


func test_the_mill_tries() -> String:
	var errs: Array = []
	var m := Mill.new().setup(b.quest, null, null, false)
	var events := func() -> Array: return m.events
	var at_gate := _mid(m.data.sluice.rect)
	var at_hatch := _mid(m.data.hatch.rect)
	errs.append(_says("mill", func() -> void: _press(m.near(at_gate)), events, "try_floodgate"))
	errs.append(_says("mill", func() -> void: _press(m.near(at_hatch)), events, "race_dry"))
	errs.append(_says("mill", func() -> void: _press(m.near(_mid(m.data.stone.rect))), events, "stone_no_shovel"))
	m.has_key = true
	errs.append(_says("mill", func() -> void: _press(m.near(at_gate)), events, "wheel_idle"))
	m.free()
	return "; ".join(errs.filter(func(e: String) -> bool: return e != ""))


func test_the_dead_doors() -> String:
	var errs: Array = []
	var ml := MonkLock.new().setup(b.quest, null, 3)
	var at_door := _mid(ml.door.rect)
	var events := func() -> Array: return ml.events
	errs.append(_says("monk_lock", func() -> void: _press(ml.near(at_door)), events, "monk_door"))
	ml.solved = true
	errs.append(_says("monk_lock", func() -> void: _press(ml.near(at_door)), events, "door_dead"))
	ml.free()
	var lf := Lift.new().setup(b.quest, null)
	errs.append(_says("lift", func() -> void: lf.try_door(), func() -> Array: return lf.events, "door_dead"))
	lf.free()
	return "; ".join(errs.filter(func(e: String) -> bool: return e != ""))


func test_the_organ_tries() -> String:
	var errs: Array = []
	var o := Odditron.new().setup(b.quest, null)
	var events := func() -> Array: return o.events
	o.fitted = true
	o.state = "charging"
	o.powered = false
	errs.append(_says("odditron", func() -> void:
		for i in 300:
			o.crank(1.0 / 60.0, true), events, "organ_starved"))
	o.powered = true
	var wrong := func() -> void:
		o.state = "charging"
		for i in int((Odditron.CRANK_T + 0.5) / 0.05):
			o.crank(0.05, true)
			o._process(0.05)
		o.play(int(o.order[0]))
		o.play(int(o.order[1]))
		o.play((int(o.order[2]) + 1) % Odditron.NOTES.size())
	errs.append(_says("odditron", wrong, events, "organ_sour"))
	o.free()
	return "; ".join(errs.filter(func(e: String) -> bool: return e != ""))


func test_the_shrine_tries() -> String:
	var errs: Array = []
	var gates := _gates()
	var s := Shrine.new().setup(b.quest, gates, null, null, 3)
	var events := func() -> Array: return s.events
	var f: Vector2 = b.quest.shrine.front
	var front := Vector3(f.x - 0.4, 0, f.y)
	s.has_cell = true
	s.place_cell()
	errs.append(_says("shrine", func() -> void: _press(s.near(front, [])), events, "shrine_marks"))
	var wrong := func() -> void:
		for i in int((Shrine.RING_EVERY + 0.2) / 0.05):
			s._process(0.05)
		s.ring(s.order[1])
	errs.append(_says("shrine", wrong, events, "shrine_wrong"))
	s.free()
	gates.free()
	return "; ".join(errs.filter(func(e: String) -> bool: return e != ""))


func test_the_padlock_the_back_door_and_the_bench() -> String:
	var errs: Array = []
	var gates := _gates()
	var q := Quests.new().setup(b.quest, gates, null, null)
	var events := func() -> Array: return q.events
	var cell_front := Vector3(float(q.cell.at.x), 0, float(q.cell.at.y) + 0.9)
	errs.append(_says("quests", func() -> void: _press(q.near(cell_front)), events, "padlock_rusted"))
	var back: Dictionary = gates.by_id(BACK_DOOR)
	var outside := Vector3(float(back.at.x), 0, float(back.at.y) - 0.6)
	errs.append(_says("quests", func() -> void: _press(q.near(outside)), events, "back_door"))
	q.free()
	gates.free()
	var cr := Crafting.new().setup(b.quest, null)
	var bench: Array = cr.data.bench
	var at_bench := Vector3(float(bench[0]) - 0.5, 0, (float(bench[1]) + float(bench[3])) / 2.0)
	errs.append(_says("crafting", func() -> void: _press(cr.near(at_bench)), func() -> Array: return cr.events, "bench_idle"))
	cr.free()
	return "; ".join(errs.filter(func(e: String) -> bool: return e != ""))
