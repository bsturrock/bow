extends RefCounted

const CAMP := Vector2(2, 53)
const SQUARE := Vector2(34.5, 22)
const TAPROOM := Vector2(34.5, 15)
const KITCHEN := Vector2(50, 15)
const FOREST := Vector2(78, -20)
const STEP := 0.1


func _walk(w: Whereabouts, at: Vector2, seconds: float) -> Array:
	var said: Array = []
	for i in roundi(seconds / STEP):
		var name := w.update(STEP, at.x, at.y)
		if name != "":
			said.append(name)
	return said


func _fresh() -> Whereabouts:
	return Whereabouts.new(MapLayout.load_file("res://assets/maps/hallowmere.json"))


func test_the_starting_place_is_named_once_after_he_settles() -> String:
	var w := _fresh()
	var early := _walk(w, CAMP, Whereabouts.SETTLE - STEP * 2)
	var later := _walk(w, CAMP, 5.0)
	if not early.is_empty() or later != ["POACHER'S CAMP"]:
		return "early %s, later %s" % [early, later]
	return ""


func test_in_and_out_of_a_building_and_between_its_rooms() -> String:
	var w := _fresh()
	_walk(w, SQUARE, 1.0)
	var said := _walk(w, TAPROOM, 1.0) + _walk(w, KITCHEN, 1.0) + _walk(w, TAPROOM, 1.0) + _walk(w, SQUARE, 1.0)
	var want := ["THE DROWNED LANTERN", "KITCHEN", "TAPROOM", "VILLAGE SQUARE"]
	if said != want:
		return "said %s, want %s" % [said, want]
	return ""


func test_wobbling_on_a_threshold_names_nothing() -> String:
	var w := _fresh()
	_walk(w, SQUARE, 1.0)
	var said: Array = []
	for i in 40:
		said += _walk(w, TAPROOM if i % 2 == 0 else SQUARE, Whereabouts.SETTLE - STEP)
	if not said.is_empty():
		return "a threshold wobble said %s" % [said]
	return ""


func test_nowhere_is_never_named_and_coming_back_is_not_news() -> String:
	var w := _fresh()
	_walk(w, SQUARE, 1.0)
	var said := _walk(w, FOREST, 2.0) + _walk(w, SQUARE, 2.0)
	if not said.is_empty():
		return "said %s" % [said]
	return ""
