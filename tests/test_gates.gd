extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _gates() -> Gates:
	var grid := WorldGrid.new(b.colliders)
	grid.bounds = b.layout.bounds()
	return Gates.new().setup(b.gates, grid, false)


func test_buying_needs_the_points() -> String:
	var gs := _gates()
	var g := gs.near(Vector3(2, 0, 38))
	var err := ""
	if g.is_empty() or int(g.id) != 1:
		err = "no barricade in reach: %s" % [g.get("id")]
	elif gs.buy(g, 500) != 0 or g.open:
		err = "opened with 500 points"
	elif gs.buy(g, 1000) != 750 or not g.open:
		err = "didn't open with 1000"
	elif gs.grid.cols.has(g.live):
		err = "its collider is still in the grid"
	elif gs.buy(g, 1000) != 0:
		err = "charged twice"
	gs.free()
	return err


func test_either_side_and_out_of_reach() -> String:
	var gs := _gates()
	var err := ""
	var g := gs.near(Vector3(2, 0, 34))
	if g.is_empty() or int(g.id) != 1:
		err = "barricade not in reach from the village side"
	elif not gs.near(Vector3(2, 0, 48)).is_empty():
		err = "a gate in reach from the campfire"
	gs.free()
	return err


func test_opening_lets_nav_through() -> String:
	var gs := _gates()
	var nav := Nav.new(gs.grid, gs.grid.bounds)
	gs.nav = nav
	var v: Vector2 = b.homes["V"]
	nav.update(b.layout.start.x, b.layout.start.y)
	var err := ""
	if nav.dist_at(v.x, v.y) < Nav.FAR:
		err = "the village is reachable with the barricade up"
	else:
		var seen := []
		gs.opened.connect(func(g: Dictionary) -> void: seen.append(g.id))
		gs.open(gs.list[0])
		nav.update(b.layout.start.x + 0.01, b.layout.start.y)
		if nav.dist_at(v.x, v.y) >= Nav.FAR:
			err = "the village is still cut off"
		elif seen != [1]:
			err = "opened signal: %s" % [seen]
		elif gs.shut_count() != gs.list.size() - 1:
			err = "%d shut" % gs.shut_count()
	gs.free()
	return err


func test_any_door_closes_again() -> String:
	var gs := _gates()
	var nav := Nav.new(gs.grid, gs.grid.bounds)
	gs.nav = nav
	var v: Vector2 = b.homes["V"]
	var g: Dictionary = gs.list[0]
	gs.open(g)
	gs.close(g)
	nav.update(b.layout.start.x, b.layout.start.y)
	var err := ""
	if g.open or not gs.grid.cols.has(g.live):
		err = "the barricade didn't come back"
	elif nav.dist_at(v.x, v.y) < Nav.FAR:
		err = "the village is still reachable"
	elif gs.shut_count() != gs.list.size():
		err = "%d shut" % gs.shut_count()
	elif not (g.label as Label3D).visible:
		err = "its price is hidden"
	gs.free()
	return err


func _tip(g: Dictionary, k: int) -> Vector3:
	var hinge: Node3D = g.swings[k].node
	return (g.node as Node3D).transform * hinge.transform * Vector3(1, 0, 0)


func _settle(gs: Gates) -> void:
	for k in 180:
		gs._process(1.0 / 60.0)


func test_every_door_swings_away_from_him_and_shuts_again() -> String:
	var gs := _gates()
	var err := ""
	for g: Dictionary in gs.list:
		if g.style in ["cell", "sealed", "bricks", "cage"]:
			continue
		for side: float in [-1.0, 1.0]:
			var from := Gates.mid(g, 0.0) + (g.normal as Vector3) * side * 1.5
			var shut := _tip(g, 0)
			gs.open(g, from)
			_settle(gs)
			for k in (g.swings as Array).size():
				if (_tip(g, k) - Gates.mid(g, 0.0)).dot(g.normal) * side > -0.8:
					err = "%s leaf %d didn't swing away from side %d" % [g.name, k, side]
			gs.close(g)
			_settle(gs)
			if _tip(g, 0).distance_to(shut) > 0.01:
				err = "%s didn't shut flat" % g.name
	gs.free()
	return err


func test_a_cleared_barricade_leaves_the_way_low_enough_to_walk() -> String:
	var gs := _gates()
	var err := ""
	for id: int in [1, 2]:
		var g := gs.by_id(id)
		gs.open(g, Gates.mid(g, 0.0) + (g.normal as Vector3) * 1.5)
		_settle(gs)
		for c: Dictionary in g.get("chunks", []):
			var mi: MeshInstance3D = c.node
			if (mi.transform * mi.get_aabb()).end.y > 0.35:
				err = "%s: debris stands %.2f m high" % [g.name, (mi.transform * mi.get_aabb()).end.y]
		for c: Dictionary in g.get("clumps", []):
			if absf((c.node as Node3D).position.x) < float(g.width) / 2.0 - 0.3:
				err = "%s: brambles still in the way" % g.name
	gs.free()
	return err
