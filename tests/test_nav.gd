extends RefCounted
## Flow field, steering and wall checks.


func _box(x0: float, z0: float, x1: float, z1: float, kind := "building", h := 2.5) -> Dictionary:
	return { "type": "box", "min": [x0, z0], "max": [x1, z1], "h": h, "kind": kind }


func _grid(cols: Array) -> WorldGrid:
	var g := WorldGrid.new(cols)
	g.bounds = Rect2(-12, -12, 24, 24)
	return g


## Walk the flow field from `from` in 0.25 m steps; returns the path (stops at the goal or after n).
func _walk(nav: Nav, grid: WorldGrid, from: Vector3, goal: Vector3, n := 200) -> Array:
	var p := from
	var path := [p]
	for i in n:
		if Vector2(p.x - goal.x, p.z - goal.z).length() < 1.2:
			break
		var d := nav.dir_to(p.x, p.z)
		if d == Vector2.ZERO:
			break
		p = grid.resolve(p + Vector3(d.x, 0, d.y) * 0.25, 0.3)
		path.append(p)
	return path


func test_routes_through_gap() -> String:
	# wall across the map with a doorway at x 3..5
	var grid := _grid([_box(-12, 0, 3, 0.3), _box(5, 0, 12, 0.3)])
	var nav := Nav.new(grid, grid.bounds)
	var goal := Vector3(0, 0, 5)
	nav.update(goal.x, goal.z)
	var path := _walk(nav, grid, Vector3(0, 0, -5), goal)
	var end: Vector3 = path[-1]
	if Vector2(end.x - goal.x, end.z - goal.z).length() > 1.2:
		return "stuck at %s after %d steps" % [end, path.size()]
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		if a.z < 0.15 and b.z >= 0.15 and (b.x < 3.0 or b.x > 5.0):
			return "crossed the wall at %s" % b
	return ""


func test_no_corner_cutting() -> String:
	var grid := _grid([_box(0, 0, 1, 1)])
	var nav := Nav.new(grid, grid.bounds)
	nav.update(-1.5, 2.5)
	# from the cell below-right of the block, the diagonal past its corner is not allowed
	var d := nav.dir_to(0.5, -0.5)
	if d == Vector2.ZERO:
		return "no route"
	return "" if not (d.x < -0.3 and d.y > 0.3) else "cut the corner: %s" % d


func test_unreachable() -> String:
	# the goal sealed in a room
	var grid := _grid([_box(-3, -3, 3, -2.7), _box(-3, 2.7, 3, 3), _box(-3, -3, -2.7, 3), _box(2.7, -3, 3, 3)])
	var nav := Nav.new(grid, grid.bounds)
	nav.update(0, 0)
	if nav.dir_to(8, 8) != Vector2.ZERO:
		return "found a way in"
	return "" if nav.dist_at(8, 8) >= Nav.FAR else "dist %d" % nav.dist_at(8, 8)


func test_dist_counts_cells() -> String:
	var grid := _grid([])
	var nav := Nav.new(grid, grid.bounds)
	nav.update(0.5, 0.5)
	return "" if nav.dist_at(5.5, 0.5) == 5 else "dist %d" % nav.dist_at(5.5, 0.5)


func test_steer_turns_off_post() -> String:
	var grid := _grid([{ "type": "circle", "pos": [0, 1.4], "r": 0.5, "h": 2.0, "kind": "tree" }])
	var s := grid.steer(Vector3.ZERO, 0, 1, 0.36, 1.4)
	if s.is_equal_approx(Vector2(0, 1)):
		return "went straight into the post"
	return "" if s.y > 0.3 else "turned too far: %s" % s


func test_steer_straight_when_open() -> String:
	var grid := _grid([])
	var s := grid.steer(Vector3.ZERO, 0.6, 0.8, 0.36, 1.4)
	return "" if s.is_equal_approx(Vector2(0.6, 0.8)) else "got %s" % s


func test_wall_between() -> String:
	var grid := _grid([
		_box(-1, 2, 1, 2.3),                        # house wall
		_box(4, 2, 6, 2.6, "prop", 0.8),            # table
		_box(8, 2, 9, 2.4, "stone", 1.0),           # grave
		_box(-8, 2, -6, 2.4, "stone", 5.4),         # church wall
	])
	if not grid.wall_between(0, 0, 0, 4):
		return "house wall missed"
	if grid.wall_between(5, 0, 5, 4):
		return "table counted"
	if grid.wall_between(8.5, 0, 8.5, 4):
		return "grave counted"
	return "" if grid.wall_between(-7, 0, -7, 4) else "church wall missed"
