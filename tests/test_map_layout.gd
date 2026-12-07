extends RefCounted
## Hallowmere's layout file (assets/maps/hallowmere.json) holds together: the grid, gates on the
## borders they name, buildings filling their tiles, doors lining up with their gates.

const PATH := "res://assets/maps/hallowmere.json"


func test_grid_is_36_by_40_of_known_tiles() -> String:
	var m := MapLayout.load_file(PATH)
	if m.w != 36 or m.h != 40:
		return "grid %d x %d" % [m.w, m.h]
	for j in m.h:
		if m.rows[j].length() != 36:
			return "row %d is %d long" % [j, m.rows[j].length()]
		for i in m.w:
			var c := m.tile(i, j)
			if not (m.is_area(c) or c in [MapLayout.LAKE, MapLayout.WATER, MapLayout.BOG, MapLayout.FOREST]):
				return "unknown tile '%s' at %d, %d" % [c, i, j]
	# the grid's 144 x 160 m (grown east and south, 2026-12-05: the camp, the graveyard, the village; and the lake
	# north), and what's
	# underground (the Undercroft, the cellar, the passage) and the inn's upper floor off it to the south with room
	# round them (Lift, Upstairs), Anselm's laboratory, and his rooms over the chapel off to the east (2026-12-07)
	var u: Rect2 = m.buildings.U.rect
	var want := Rect2(-64, -80, 144, 160)
	for k: String in ["U", "D", "P", "H", "X", "A"]:
		want = want.merge((m.buildings[k].rect as Rect2).grow(MapLayout.UNDER_MARGIN))
	if m.bounds() != want:
		return "bounds %s" % m.bounds()
	if u.position.y - MapLayout.UNDER_MARGIN < 80.0 + 30.0:
		return "the Undercroft's in sight of the map's south edge: %s" % u
	return ""


func test_eight_areas_eight_gates() -> String:
	var m := MapLayout.load_file(PATH)
	# eight in the ring, and the lift house and the Undercroft off the chapel, the floodgate house off the
	# orchard, the inn's cellar and the old passage from it to the Undercroft, the inn's upper floor (no gates of
	# their own), and the floodgate house's barred back door onto the shore (a short cut, no part of the ring),
	# and Anselm's laboratory beyond the Undercroft's sealed door, and his rooms over the chapel
	var paid := m.gates.filter(func(g: Dictionary) -> bool: return String(g.get("lock", "")) == "")
	if m.areas.size() != 16 or paid.size() != 8 or m.gates.size() != 9:
		return "%d areas, %d gates" % [m.areas.size(), m.gates.size()]
	# a ring: every area has exactly two gates
	var count := {}
	for g: Dictionary in paid:
		for k: String in g.between:
			count[k] = int(count.get(k, 0)) + 1
	for k: String in m.areas:
		if k in ["K", "U", "W", "D", "P", "H", "X", "A"]:
			continue
		if int(count.get(k, 0)) != 2:
			return "%s has %d gates" % [k, int(count.get(k, 0))]
	return ""


func test_gates_sit_between_their_areas() -> String:
	var m := MapLayout.load_file(PATH)
	for g: Dictionary in m.gates:
		var sides := m.gate_sides(g)
		var want: Array = g.between.duplicate()
		sides.sort()
		want.sort()
		if sides != want:
			return "gate %d (%s) is between %s, not %s" % [g.id, g.name, sides, want]
		if g.width < 1.5:
			return "gate %d is %.1f m wide" % [g.id, g.width]
	return ""


func test_buildings_fill_their_tiles() -> String:
	var m := MapLayout.load_file(PATH)
	for key: String in m.buildings:
		var r: Rect2 = m.buildings[key].rect
		for j in m.h:
			for i in m.w:
				var t := m.tile_rect(i, j)
				var inside := r.encloses(t)
				if inside != (m.tile(i, j) == key):
					return "%s: tile %d, %d is '%s' (inside the building: %s)" % [key, i, j, m.tile(i, j), inside]
	return ""


func test_doors_line_up_with_gates() -> String:
	var m := MapLayout.load_file(PATH)
	var doors := 0
	for key: String in m.buildings:
		for id: String in m.buildings[key].doors:
			var g := m.gate(int(id))
			if g.is_empty() or g.building != key:
				return "%s door %s has no gate" % [key, id]
			if m.door_world(key, int(id)).distance_to(g.at) > 0.01:
				return "%s door %s at %s, gate at %s" % [key, id, m.door_world(key, int(id)), g.at]
			doors += 1
	return "" if doors == 7 else "%d building doors" % doors


func test_start_is_in_the_camp() -> String:
	var m := MapLayout.load_file(PATH)
	return "" if m.area_at(m.start.x, m.start.y) == "S" else "start in '%s'" % m.area_at(m.start.x, m.start.y)


func test_borders_read_either_way() -> String:
	var m := MapLayout.load_file(PATH)
	if m.border("L", "G") != "fence" or m.border("G", "L") != "fence" or m.border("S", "G") != "":
		return "borders: %s %s %s" % [m.border("L", "G"), m.border("G", "L"), m.border("S", "G")]
	return ""
