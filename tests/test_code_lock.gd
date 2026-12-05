extends RefCounted
## The sealed door's code (CodeLock): four different signs, each one's place cut in the church beside it; every
## mark can be read from somewhere a body can stand; the dials set right, the lock gives (and only then).

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))


func test_four_marks_in_the_church_say_the_code() -> String:
	var cl := CodeLock.new().setup(b.quest, null, 5)
	var err := ""
	var uniq := {}
	for s: String in cl.code:
		uniq[s] = true
	if cl.code.size() != 4 or uniq.size() != 4:
		err = "code %s" % [cl.code]
	var clues: Array = b.quest.code_lock.clues
	var grid := b.full_grid()
	var places := {}
	for i in clues.size():
		var at: Vector3 = clues[i].at
		if err == "" and b.layout.area_at(at.x, at.z) != "C":
			err = "mark %d is in '%s', not the church" % [i, b.layout.area_at(at.x, at.z)]
		var stand := false
		for k in 16:
			var p := at + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * 0.9
			if grid.is_clear(p.x, p.z, 0.3) and not cl.near(Vector3(p.x, 0, p.z)).is_empty():
				stand = true
		if err == "" and not stand:
			err = "mark %d can't be read from anywhere" % i
		cl.look(i)
		var e: Dictionary = cl.events.pop_back()
		places[int(e.n)] = String(e.sym)
	if err == "" and (places.size() != 4 or [places[1], places[2], places[3], places[4]] != cl.code):
		err = "the marks say %s, the code is %s" % [places, cl.code]
	cl.free()
	return err


func test_the_dials_set_right_open_the_lock() -> String:
	var cl := CodeLock.new().setup(b.quest, null, 9)
	var err := ""
	var door: Dictionary = b.quest.code_lock.door
	var by := Vector3((float(door.rect[0]) + float(door.rect[2])) / 2.0 + 0.9, 0, (float(door.rect[1]) + float(door.rect[3])) / 2.0)
	if String(cl.near(by).get("prompt", "")) != "TURN THE DIALS":
		err = "at the door: %s" % [cl.near(by)]
	else:
		cl.turn(0)
		if cl.solved:
			err = "solved by one turn"
		for k in 4:
			while cl.showing()[k] != cl.code[k]:
				cl.turn(k)
		if err == "" and not cl.solved:
			err = "set to %s, code %s, not solved" % [cl.showing(), cl.code]
		elif err == "" and not String(cl.near(by).get("prompt", "")).begins_with("THE LOCK HAS GIVEN"):
			err = "solved: %s" % [cl.near(by)]
	cl.free()
	return err
