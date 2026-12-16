extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	LanternBench.put_away(b)


func test_only_the_rope_and_the_well_are_left() -> String:
	var lantern := Lantern.new().setup(b.quest)
	for id: String in Lantern.SPOTS:
		if lantern.data.has(id) != LanternBench.KEPT.has(id):
			return "%s: %s" % [id, "still there" if lantern.data.has(id) else "missing"]
	if not lantern.lamps().is_empty() or lantern.well_glows(true):
		return "a dark lamp or the well's glow is left"
	return "" if lantern.data.climbs.size() == 1 else "%d climbs" % lantern.data.climbs.size()


func test_the_rope_goes_down_the_well_and_back_up() -> String:
	var lantern := Lantern.new().setup(b.quest)
	lantern.near(lantern.data.capstan.at).use.call()
	lantern.near(lantern.data.well.land).use.call()
	lantern.near(lantern.data.well.land).use.call()
	if lantern.place != "below":
		return "he is %s" % lantern.place
	lantern.near(lantern.data.rope_below.land).use.call()
	return "" if lantern.place == "above" else "he is stuck below"


func test_nothing_of_the_past_is_built() -> String:
	for made: Dictionary in b.pieces + b.colliders + b.era_colliders + b.lights + b.roofs.values() + b.occluders.values():
		if not Era.in_present(made):
			return "still there: %s" % [made]
	return ""
