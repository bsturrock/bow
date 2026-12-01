extends RefCounted
## Hallowmere's world data (MapBuilder): the gates hold the ring shut and open it area by area, both
## ways round; railings and water stop feet but not arrows; spawns stand clear in their areas.

const PATH := "res://assets/maps/hallowmere.json"
const RING := ["S", "V", "I", "G", "C", "L", "M", "O"]

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


## Areas nav reaches from the start, with these gates open.
func _reached(open: Array) -> Array:
	var all: Array = b.colliders.duplicate()
	for g: Dictionary in b.gates:
		if not int(g.id) in open:
			all.append(g.collider)
	var grid := WorldGrid.new(all)
	grid.bounds = b.layout.bounds()
	var nav := Nav.new(grid, grid.bounds)
	nav.update(b.layout.start.x, b.layout.start.y)
	var out: Array = []
	for key: String in RING:
		var p: Vector2 = b.homes[key]
		if nav.dist_at(p.x, p.y) < Nav.FAR:
			out.append(key)
	return out


func test_every_area_has_a_home() -> String:
	for key: String in RING:
		if not b.homes.has(key) or b.homes[key] == Vector2.INF:
			return "no clear spot in %s" % key
		if b.layout.area_at(b.homes[key].x, b.homes[key].y) != key:
			return "%s's home is in '%s'" % [key, b.layout.area_at(b.homes[key].x, b.homes[key].y)]
	return ""


func test_shut_gates_keep_him_in_the_camp() -> String:
	var r := _reached([])
	return "" if r == ["S"] else "reached %s" % [r]


func test_gates_open_the_ring_area_by_area() -> String:
	# one way round: camp, village, inn, graveyard, chapel, shore, mill, orchard
	var order := [[1, "V"], [3, "I"], [5, "G"], [7, "C"], [8, "L"], [6, "M"], [4, "O"]]
	var open: Array = []
	var want := ["S"]
	for step: Array in order:
		open.append(step[0])
		want.append(step[1])
		var r := _reached(open)
		var w := want.duplicate()
		r.sort()
		w.sort()
		if r != w:
			return "after gate %d: reached %s, wanted %s" % [step[0], r, w]
	return ""


func test_the_ring_goes_both_ways() -> String:
	# with any one gate shut, every area is still reachable the other way round
	for shut in [1, 2, 3, 4, 5, 6, 7, 8]:
		var open: Array = [1, 2, 3, 4, 5, 6, 7, 8]
		open.erase(shut)
		var r := _reached(open)
		if r.size() != 8:
			return "gate %d shut: reached only %s" % [shut, r]
	return ""


func test_railings_and_water_stop_feet_not_arrows() -> String:
	var grid := b.full_grid()
	# the graveyard's railings at x = 12, and the lake
	for p: Vector2 in [Vector2(12, -10), Vector2(0, -58)]:
		if grid.is_clear(p.x, p.y, 0.3):
			return "a walker fits at %s" % p
	if not grid.ray_segment(Vector3(9, 1.2, -10), Vector3(15, 1.2, -10)).is_empty():
		return "an arrow hit the railings"
	if not grid.ray_segment(Vector3(0, 1.2, -50), Vector3(0, 1.2, -62)).is_empty():
		return "an arrow hit the lake"
	if grid.ray_segment(Vector3(9, 0.3, -10), Vector3(15, 0.3, -10), true).is_empty():
		return "nav would walk through the railings"
	return ""


func test_spawns_stand_clear_in_their_areas() -> String:
	var grid := b.full_grid()
	var per := {}
	for s: Array in b.spawns:
		if not grid.is_clear(float(s[0]), float(s[1]), 0.45):
			return "spawn at %.1f, %.1f is blocked" % [s[0], s[1]]
		if b.layout.area_at(float(s[0]), float(s[1])) != s[2]:
			return "spawn at %.1f, %.1f is tagged %s but stands in '%s'" % [s[0], s[1], s[2], b.layout.area_at(float(s[0]), float(s[1]))]
		per[s[2]] = int(per.get(s[2], 0)) + 1
	for key: String in RING:
		if int(per.get(key, 0)) < 4:
			return "%s has %d spawns" % [key, int(per.get(key, 0))]
	return ""


func test_buildings_have_their_rooms_and_roofs() -> String:
	var want := { "C": 8, "I": 3, "M": 4 }
	for key: String in want:
		if not b.occluders.has(key) or b.occluders[key].rooms.size() != want[key]:
			return "%s occluder rooms: %s" % [key, b.occluders.get(key, {}).get("rooms", []).size()]
		if not b.roofs.has(key):
			return "%s has no roof" % key
	return ""


func test_doors_are_shut_walls_until_bought() -> String:
	# a shut door stops the eye like the wall round it (rooms behind it stay dark)
	for g: Dictionary in b.gates:
		if g.building != "" and g.collider.kind != "building":
			return "gate %d's door is a %s" % [g.id, g.collider.kind]
	return ""


func test_cut_splits_round_a_hole() -> String:
	var parts := MapBuilder.cut([0.0, 0.0, 10.0, 10.0], [[4.0, 4.0, 6.0, 6.0]])
	var area := 0.0
	for p: Array in parts:
		area += (p[2] - p[0]) * (p[3] - p[1])
	return "" if parts.size() == 4 and is_equal_approx(area, 96.0) else "%d parts, %.1f m2" % [parts.size(), area]


func test_meshes_build_with_roofs_and_cutaways() -> String:
	var m := MapMeshes.build(b)
	var err := ""
	for key: String in ["C", "I", "M"]:
		if not m.roof_nodes.has(key) or not m.roof_nodes[key].has("node"):
			err = "%s has no roof mesh" % key
		elif m.occ_nodes.get(key, []).is_empty():
			err = "%s has no walls that drop" % key
	# the lowering reaches to the roof ridge, not up the chapel's tower
	if err == "" and not is_equal_approx(float(m.occ_tops.get("C", 0.0)), 5.4 + 3.2):
		err = "chapel top %.2f" % float(m.occ_tops.get("C", 0.0))
	if err == "" and m.root.get_child_count() < 20:
		err = "%d meshes" % m.root.get_child_count()
	m.root.free()
	return err
