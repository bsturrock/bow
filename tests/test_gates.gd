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
