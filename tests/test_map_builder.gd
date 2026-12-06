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
		var trail: bool = s.size() > 3 and s[3] == "trail"   # (back in the trees, a few metres from its area)
		if b.layout.area_at(float(s[0]), float(s[1])) != (MapLayout.FOREST if trail else s[2]) 				and not (trail and b.layout.area_at(float(s[0]), float(s[1])) == ""):
			return "spawn at %.1f, %.1f is tagged %s but stands in '%s'" % [s[0], s[1], s[2], b.layout.area_at(float(s[0]), float(s[1]))]
		per[s[2]] = int(per.get(s[2], 0)) + 1
	for key: String in RING:
		if int(per.get(key, 0)) < 4:
			return "%s has %d spawns" % [key, int(per.get(key, 0))]
	return ""


func test_buildings_have_their_rooms_and_roofs() -> String:
	var want := { "C": 7, "I": 3, "M": 4 }   # the chapel: the north aisle went into the nave
	for key: String in want:
		if not b.occluders.has(key) or b.occluders[key].rooms.size() != want[key]:
			return "%s occluder rooms: %s" % [key, b.occluders.get(key, {}).get("rooms", []).size()]
		if not b.roofs.has(key):
			return "%s has no roof" % key
	return ""


func test_doors_are_shut_walls_until_bought() -> String:
	# a shut door stops the eye like the wall round it (rooms behind it stay dark); a cell's barred door doesn't
	for g: Dictionary in b.gates:
		if g.building != "" and g.collider.kind != ("bars" if g.style == "cell" else "building"):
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


func test_walls_drop_or_stay_whole() -> String:
	# every piece of a building's walls carries the line it stands on, so the shader drops the ones in
	# front of the hunter and keeps the ones behind, each whole (BhMat bh_front)
	for p: Dictionary in b.pieces:
		if p.group in ["C", "I", "M"] and p.kind in ["wall", "rail", "trim", "post"] and not p.has("line"):
			return "%s %s at %s has no line" % [p.group, p.kind, p.rect]
	# a window's trims stand on its wall's line
	var trims := b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "trim")
	if trims.is_empty() or not trims.all(func(p: Dictionary) -> bool: return int(p.line[0]) in [1, 2]):
		return "window trims off their walls"
	# untagged pieces: read off their shape
	var cases := [
		[{ "rect": [0.0, 5.0, 8.0, 5.3] }, Color(2, 5.15, 0, 0)],
		[{ "rect": [3.0, 0.0, 3.3, 8.0] }, Color(1, 3.15, 0, 0)],
		[{ "rect": [1.0, 1.0, 1.4, 1.4] }, Color(3, 1.2, 1.2, 0)],
		[{ "at": [2.0, 7.0] }, Color(3, 2, 7, 0)],
		[{ "rect": [0.0, 0.0, 4.0, 4.0] }, Color(0, 0, 0, 0)],
	]
	for c: Array in cases:
		var got := MapMeshes.cut_line(c[0])
		if not got.is_equal_approx(c[1]):
			return "%s -> %s, want %s" % [c[0], got, c[1]]
	return ""


## Whether a box sits flush over a face's point (u, v on plane `key`), hiding it from the camera.
static func _covered(boxes: Array, key: String, u: float, v: float) -> bool:
	var at := float(key.substr(1)) / 1000.0 + 0.005
	var p := { "x": Vector3(at, v, u), "z": Vector3(u, v, at), "y": Vector3(u, at, v) }[key[0]] as Vector3
	for x: Array in boxes:
		if p.x > x[0] and p.x < x[2] and p.z > x[1] and p.z < x[3] and p.y > x[4] and p.y < x[5]:
			return true
	return false


## Faces that lie flush with each other in different colours z-fight: they flicker as the camera moves.
## Only faces the camera can see count (up, +x, +z: it looks from the south-east, above).
func test_no_flush_faces_in_different_colours() -> String:
	var boxes: Array = []   # [x0, z0, x1, z1, y0, y1, color, what]
	for p: Dictionary in b.pieces:
		if not p.has("rect") or p.kind in ["ground", "roof", "water"]:
			continue
		var r: Array = p.rect
		var y0 := float(p.y0)
		var y1 := y0 + float(p.h)
		if p.kind in ["floor", "floorseam"]:
			y0 = { "floor": 0.02, "floorseam": 0.03 }[p.kind]
			y1 = y0
		boxes.append([float(r[0]), float(r[1]), float(r[2]), float(r[3]), y0, y1, String(p.color), "%s %s" % [p.group, p.kind]])
	# the shut gates' blocks, as Gates builds them
	var gates := Gates.new()
	var grid := WorldGrid.new(b.colliders.duplicate())
	gates.setup(b.gates, grid, false)
	for g: Dictionary in gates.list:
		if g.style in ["bricks", "sealed", "cage"]:   # (bricks recessed in their gap; the sealed door's leaves and the cage's bars drawn their own way)
			continue
		var mi: MeshInstance3D = g.node.get_child(0)
		var s: Vector3 = (mi.mesh as BoxMesh).size
		var c := mi.position
		boxes.append([c.x - s.x / 2, c.z - s.z / 2, c.x + s.x / 2, c.z + s.z / 2, c.y - s.y / 2, c.y + s.y / 2, "gate%d" % g.id, String(g.name)])
	gates.free()
	var faces := {}   # plane -> [[a0, b0, a1, b1, color, what]]
	var add := func(key: String, f: Array) -> void:
		if f[2] - f[0] > 0.001 and f[3] - f[1] > 0.001:
			if not faces.has(key):
				faces[key] = []
			faces[key].append(f)
	for x: Array in boxes:
		add.call("y%d" % roundi(x[5] * 1000.0), [x[0], x[1], x[2], x[3], x[6], x[7]])
		if x[5] > x[4]:
			add.call("x%d" % roundi(x[2] * 1000.0), [x[1], x[4], x[3], x[5], x[6], x[7]])
			add.call("z%d" % roundi(x[3] * 1000.0), [x[0], x[4], x[2], x[5], x[6], x[7]])
	for key: String in faces:
		var fs: Array = faces[key]
		for i in fs.size():
			for j in range(i + 1, fs.size()):
				var f: Array = fs[i]
				var e: Array = fs[j]
				if f[4] == e[4]:
					continue
				var w := minf(f[2], e[2]) - maxf(f[0], e[0])
				var d := minf(f[3], e[3]) - maxf(f[1], e[1])
				if w > 0.02 and d > 0.02 and not _covered(boxes, key, (maxf(f[0], e[0]) + minf(f[2], e[2])) / 2.0,
						(maxf(f[1], e[1]) + minf(f[3], e[3])) / 2.0):
					return "%s %s and %s %s flush on %s (%.2f x %.2f m): %s / %s" % [f[5], f[4], e[5], e[4], key, w, d,
						f.slice(0, 4), e.slice(0, 4)]
	# paths: neighbours overlap at the joins, so they sit a step apart
	var paths := b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "path")
	for i in range(paths.size() - 1):
		var pa: Dictionary = paths[i]
		var pb: Dictionary = paths[i + 1]
		if Vector2(pa.b[0], pa.b[1]).is_equal_approx(Vector2(pb.a[0], pb.a[1])) and is_equal_approx(float(pa.y0), float(pb.y0)):
			return "path joins at %s flush" % [pa.b]
	return ""


## Underfoot (Slice.floor_surface): each outdoor area's ground, dirt on the paths (mud in the rain), the
## jetty's boards, the chapel's tiles and the inn's and mill's planks; and indoors, where sound rings.
func test_floors_underfoot_and_rooms() -> String:
	var sl := Slice.new()
	sl.use_map(b)
	var err := ""
	var away := func(key: String) -> Vector3:
		for j in 128:
			for i in 128:
				var x := -63.5 + i
				var z := -63.5 + j
				if b.layout.area_at(x, z) == key and b.path_dist(x, z) > 3.0:
					return Vector3(x, 0, z)
		return Vector3.INF
	var want := { "S": "dry_grass", "V": "stone", "G": "lush_grass", "L": "dry_grass", "O": "lush_grass" }
	for key: String in want:
		var p: Vector3 = away.call(key)
		if p == Vector3.INF or sl.floor_surface(p) != want[key] or sl.space_at(p) != "":
			err = "%s off the path: %s, %s" % [key, sl.floor_surface(p), sl.space_at(p)]
	var r: Array = b.route_point_in("S")
	var on_path := Vector3(float(r[0]), 0, float(r[1]))
	if err == "" and sl.floor_surface(on_path) != "dirt":
		err = "the camp path: %s" % sl.floor_surface(on_path)
	sl.raining = true
	if err == "" and sl.floor_surface(on_path) != "mud":
		err = "the camp path in the rain: %s" % sl.floor_surface(on_path)
	var inside := { "C": ["tile", "hall"], "I": ["wood", "room"], "M": ["wood", "room"] }
	for key: String in inside:
		var rm: Array = b.occluders[key].rooms[0]
		var p := Vector3((float(rm[0]) + float(rm[1])) / 2.0, 0, (float(rm[2]) + float(rm[3])) / 2.0)
		if err == "" and [sl.floor_surface(p), sl.space_at(p)] != inside[key]:
			err = "%s: %s, %s" % [key, sl.floor_surface(p), sl.space_at(p)]
	var jetty: Array = b.carve[0]
	var deck := Vector3((float(jetty[0]) + float(jetty[2])) / 2.0, 0, (float(jetty[1]) + float(jetty[3])) / 2.0)
	if err == "" and sl.floor_surface(deck) != "wood":
		err = "the jetty: %s" % sl.floor_surface(deck)
	sl.free()
	return err


## No tree's canopy reaches into a building.
func test_no_tree_grows_into_a_building() -> String:
	for key: String in b.layout.buildings:
		var r: Rect2 = b.layout.buildings[key].rect
		for t: Array in b.trees:
			var c := Vector2(t[0], t[1])
			if c.distance_to(Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))) < float(t[2]):
				return "a tree at %s (r %.1f) in %s" % [c, t[2], b.layout.buildings[key].name]
	return ""


## Decks (the jetty, the mill's bridge) are where feet are (y 0, a few cm up), not over them: walkers
## stay at y 0, and feet sank 0.3 m into the jetty.
func test_decks_are_underfoot() -> String:
	var n := 0
	for p: Dictionary in b.pieces:
		if p.kind == "deck":
			n += 1
			var top := float(p.y0) + float(p.h)
			if top < 0.0 or top > 0.06:
				return "a deck at %s, its top at %.2f" % [p.rect, top]
	return "" if n > 0 else "no deck"


## Every grave (its mound and headstone) well inside the area it's dressed in: none across a fence.
func test_graves_lie_inside_their_area() -> String:
	var l := MapLayout.load_file("res://assets/maps/hallowmere.json")
	for d: Dictionary in l.data.dressing:
		if String(d.kind) != "graves":
			continue
		for p: Vector2 in MapBuilder.grid_cells(d):
			for c: Vector2 in [p, p + Vector2(float(d.size[0]), 0), p + Vector2(0, float(d.size[1])), p + Vector2(float(d.size[0]), float(d.size[1]))]:
				for m: Vector2 in [Vector2(-0.4, -0.4), Vector2(0.4, 0.4)]:
					if l.area_at((c + m).x, (c + m).y) != String(d.area):
						return "the grave at %s reaches '%s'" % [p, l.area_at((c + m).x, (c + m).y)]
	return ""


## The dead come from places in the scenery (MapBuilder.lairs, LairDress): every kind is on the map; a trail's
## back is clear and the trees behind it aren't (it's a notch, not a way through); each outdoor area of the ring
## has some.
func test_lairs_are_built_into_the_scenery() -> String:
	var grid := b.full_grid()
	var kinds := {}
	var per := {}
	for s: Array in b.spawns:
		if s.size() > 3:
			kinds[s[3]] = int(kinds.get(s[3], 0)) + 1
			per[s[2]] = int(per.get(s[2], 0)) + 1
	for k: String in ["trail", "grave", "mire", "strand", "pit", "hatch"]:
		if int(kinds.get(k, 0)) == 0:
			return "no %s lairs (%s)" % [k, kinds]
	for t: Dictionary in b.trails:
		var m: Vector2 = t.mouth
		var dv: Vector2 = t.dir
		var back := m + dv * (MapBuilder.TRAIL_DEEP + 0.4)
		if grid.is_clear(back.x, back.y, 0.2):
			return "the trees behind the trail at %s are open" % m
		var mid := m + dv * 1.5
		if not grid.is_clear(mid.x, mid.y, 0.5):
			return "the trail at %s is blocked" % m
	for key: String in ["S", "V", "G", "L", "O"]:
		if int(per.get(key, 0)) < 3:
			return "%s has %d lairs" % [key, int(per.get(key, 0))]
	return ""


## Nothing stands in the paths (user, 2026-12-06: "a path by definition shouldn't have things in the middle of it"):
## no piece knee high or more, below head height, reaches a hand's breadth into a path's strip. (Trees by their
## trunks: their crowns may hang over; lintels over doorways are above the head.)
func test_nothing_stands_in_the_paths() -> String:
	var paths := b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "path")
	for p: Dictionary in b.pieces:
		if p.kind in ["ground", "tuft", "path", "water", "floor", "floorseam", "glow", "weed", "pad", "inlay", "threshold", "roof",
				"flame", "mound", "doorpost"]:
			continue
		var c := Vector2.INF
		var rad := 0.0
		var y0 := float(p.get("y0", 0.0))
		var y1 := y0 + float(p.get("h", 0.0))
		if p.has("rect"):
			var r: Array = p.rect
			c = Vector2((float(r[0]) + float(r[2])) / 2.0, (float(r[1]) + float(r[3])) / 2.0)
			rad = minf(float(r[2]) - float(r[0]), float(r[3]) - float(r[1])) / 2.0
		elif p.kind == "obox":
			var s: Array = p.size
			c = Vector2(float(p.at[0]), float(p.at[2]))
			rad = minf(float(s[0]), float(s[2])) / 2.0
			y0 = float(p.at[1]) - float(s[1]) / 2.0
			y1 = float(p.at[1]) + float(s[1]) / 2.0
		elif p.has("at") and p.kind != "model":
			c = Vector2(float(p.at[0]), float(p.at[1]))
			rad = 0.3 if p.kind in ["tree", "fruit_tree"] else float(p.get("r", 0.2))
		if c == Vector2.INF or y1 < 0.3 or y0 > 2.0:
			continue
		for q: Dictionary in paths:
			var d := Geometry2D.get_closest_point_to_segment(c, Vector2(q.a[0], q.a[1]), Vector2(q.b[0], q.b[1])).distance_to(c)
			if float(q.w) / 2.0 + rad - d > 0.3:
				return "%s %s at (%.1f, %.1f) stands %.2f m into the %s path" % [p.group, p.kind, c.x, c.y, float(q.w) / 2.0 + rad - d, q.group]
	return ""
