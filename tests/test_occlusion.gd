extends RefCounted
## Walls lowering, rooms going dark, trees thinning out (Occlusion), and the Slice applying them.

const TO_CAM := Vector3(0.6123724, 0.5, 0.6123724)   # IsoCamera.view_dir()


## A 6 × 6 m one-room house at the origin, walls 0.2 m thick on its edges; door: a 1 m gap in the
## north wall (the side away from the camera) at x 2.5..3.5.
func _house(door := false) -> Occlusion:
	var cols: Array = [
		_wall(-0.1, 0.0, 0.1, 6.0), _wall(5.9, 0.0, 6.1, 6.0), _wall(0.0, 5.9, 6.0, 6.1),
	]
	if door:
		cols.append(_wall(0.0, -0.1, 2.5, 0.1))
		cols.append(_wall(3.5, -0.1, 6.0, 0.1))
	else:
		cols.append(_wall(0.0, -0.1, 6.0, 0.1))
	var occ := { "h0": { "kind": "building", "name": "HOUSE", "h": 2.5, "areas": [[0, 6, 0, 6]], "rooms": [[0, 6, 0, 6]],
		"walls": [] } }
	return Occlusion.new().setup(occ, [], WorldGrid.new(cols))


func _wall(x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	return { "type": "box", "min": [x0, z0], "max": [x1, z1], "h": 2.5, "kind": "building" }


## `secs` < 0: long enough for a room to fog over or clear (Occlusion.DARK_T) and the walls to drop.
func _run(o: Occlusion, at: Vector3, secs := -1.0) -> void:
	if secs < 0.0:
		secs = maxf(0.4, Occlusion.DARK_T + 0.15)
	for i in int(secs * 60.0):
		o.update(1.0 / 60.0, at, TO_CAM)


func test_lowers_when_it_hides_him() -> String:
	var o := _house()
	_run(o, Vector3(-1, 0, -1))   # behind the house: it stands between him and the camera
	if o.cut_for("h0") != Occlusion.CUT or not o.roof_off("h0"):
		return "behind: cut %.2f roof off %s" % [o.cut_for("h0"), o.roof_off("h0")]
	_run(o, Vector3(8, 0, 8), 0.6)  # in front: clear view (it holds, then rises)
	if o.cut_for("h0") < 100.0 or o.roof_off("h0"):
		return "in front: cut %.2f roof off %s" % [o.cut_for("h0"), o.roof_off("h0")]
	_run(o, Vector3(3, 0, 3))     # inside
	return "" if o.cut_for("h0") == Occlusion.CUT else "inside: cut %.2f" % o.cut_for("h0")


func test_lowering_eases() -> String:
	var o := _house()
	o.update(0.05, Vector3(3, 0, 3), TO_CAM)
	var mid := o.cut_for("h0")
	if mid <= Occlusion.CUT or mid >= 3.1:
		return "after 0.05 s cut %.2f" % mid
	o.update(0.1, Vector3(3, 0, 3), TO_CAM)
	return "" if o.cut_for("h0") == Occlusion.CUT else "after 0.15 s cut %.2f" % o.cut_for("h0")


func test_unseen_room_goes_dark() -> String:
	var o := _house()
	_run(o, Vector3(-1, 0, -1))
	if o.dark_at(3, 3) < 1.0:
		return "walled off, dark %.2f" % o.dark_at(3, 3)
	_run(o, Vector3(3, 0, 3))
	return "" if o.dark_at(3, 3) == 0.0 else "inside, dark %.2f" % o.dark_at(3, 3)


func test_sight_grid_agrees_with_wall_between() -> String:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	var g := WorldGrid.new(meta.colliders)
	var o := Occlusion.new().setup(meta.occluders, [], g)
	seed(7)
	var differ := 0
	var tried := 0
	for i in 2000:
		var a := Vector2(randf_range(-20, 28), randf_range(-56, 32))
		var b := a + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 14.0)
		# both ends clear of anything that blocks the eye, like a hunter and a room's sample points
		if g.query(a.x, a.y, 0.4).any(func(c: Dictionary) -> bool: return c.kind == "building" or c.kind == "stone"):
			continue
		if g.query(b.x, b.y, 0.4).any(func(c: Dictionary) -> bool: return c.kind == "building" or c.kind == "stone"):
			continue
		tried += 1
		if o.clear_line(a, b) == g.wall_between(a.x, a.y, b.x, b.y, Occlusion.SEE_Y):
			differ += 1
	print("  sight grid vs wall_between: %d of %d differ" % [differ, tried])
	return "" if differ * 50 <= tried else "%d of %d lines disagree" % [differ, tried]


func test_no_flicker_along_a_wall() -> String:
	# dithering 0.2 m either side of the line where the ray to the camera just grazes the house's
	# north-east corner (x - z = 6 + 2·EDGE): it drops once and stays down
	var o := _house()
	var flips := 0
	var was := false
	for i in 240:
		var wob := 0.2 * sin(float(i) * 0.08)
		var at := Vector3(-2.0 + 6.0 + 2.0 * Occlusion.EDGE + wob, 0, -2.0)
		o.update(1.0 / 60.0, at, TO_CAM)
		var low: bool = o.occ.h0.lowered > 0.0
		if low != was:
			flips += 1
		was = low
	return "" if flips <= 1 else "%d flips" % flips


func test_unseen_rooms_open_black() -> String:
	var o := _house(true)
	o.opened["h0"] = true   # a house he knows (from outside, one he doesn't stays dark: test_sight)
	o.update(1.0 / 60.0, Vector3(3, 0, -1.5), TO_CAM)
	o.rays = 0
	o.update(1.0 / 60.0, Vector3(3, 0, -1.5), TO_CAM)
	return "" if o.rays > 0 else "no sight lines after opening"


func test_door_lets_him_see_in() -> String:
	var o := _house(true)
	o.opened["h0"] = true   # a house he knows (from outside, one he doesn't stays dark: test_sight)
	_run(o, Vector3(3, 0, -1.5))  # behind the house, looking in through the door
	if o.cut_for("h0") != Occlusion.CUT:
		return "not lowered"
	return "" if o.dark_at(3, 3) == 0.0 else "through the door, dark %.2f" % o.dark_at(3, 3)


func test_trees_in_front_thin_out() -> String:
	var o := Occlusion.new().setup({}, [[1.4, 1.4, 1.2, 4.0], [-3.0, -3.0, 1.2, 4.0], [3.0, -3.0, 1.2, 4.0]], null)
	_run(o, Vector3.ZERO, 0.2)
	if o.tree_fade.get(0, 0.0) != 1.0:
		return "tree in front fade %.2f" % o.tree_fade.get(0, 0.0)
	if o.tree_fade.has(1) or o.tree_fade.has(2):
		return "trees behind and beside faded: %s" % o.tree_fade
	_run(o, Vector3(-10, 0, 10), 0.2)
	return "" if o.tree_fade.is_empty() else "still faded after he moved: %s" % o.tree_fade


func test_paints_the_dark_map() -> String:
	var o := _house()
	o.trees = [[-1.0, 8.0, 1.0, 4.0]]
	_run(o, Vector3(-1, 0, -1))
	o.tree_fade[0] = 0.5
	var img := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	o.paint(img, Vector2(-2, -2), 0.25)
	var c := img.get_pixel(20, 20)        # (3, 3): the dark room
	if c.r < 0.99 or absf(c.g - 3.0 / Occlusion.TOP_SCALE) > 0.01:
		return "room texel %s" % c
	if img.get_pixel(2, 2).r != 0.0:      # (-1.5, -1.5): outside
		return "outside texel %s" % img.get_pixel(2, 2)
	var tc := img.get_pixel(4, 40)        # (-1, 8): under the tree
	if absf(tc.b - 0.5) > 0.01 or tc.r != 0.0:
		return "tree texel %s" % tc
	if o.dirty:
		return "still dirty"
	# not been in: its fog hides what's there (A 0); once he has, it shows (A 1)
	if c.a != 0.0:
		return "a room he's never been in shows what's in it"
	_run(o, Vector3(3, 0, 3))
	_run(o, Vector3(-1, 0, -1), Occlusion.SEEN_HOLD + Occlusion.DARK_T + 0.2)   # out again, till it's hidden
	o.paint(img, Vector2(-2, -2), 0.25)
	var after := img.get_pixel(20, 20)
	return "" if after.r > 0.99 and after.a > 0.99 else "been in: room texel %s" % after


func test_sight_lines_stay_in_budget() -> String:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	var o := Occlusion.new().setup(meta.occluders, meta.trees, WorldGrid.new(meta.colliders))
	# walk from the square into the church nave and back out
	var worst := 0
	var worst_ms := 0.0
	var opened := 0
	for i in 600:
		var k := float(i) / 599.0
		var at := Vector3(4, 0, 18).lerp(Vector3(-2, 0, -40), k)
		var before := o.rays
		var was := 0
		for id: String in o.occ:
			was += 1 if o.occ[id].lowered > 0.0 else 0
		var t0 := Time.get_ticks_usec()
		o.update(1.0 / 60.0, at, TO_CAM)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var now := 0
		for id: String in o.occ:
			now += 1 if o.occ[id].lowered > 0.0 else 0
		if now > was:
			opened += 1
		worst = maxi(worst, o.rays - before)
		worst_ms = maxf(worst_ms, ms)
	print("  occlusion walk: worst %d rays %.2f ms a frame, %d openings" % [worst, worst_ms, opened])
	if opened == 0:
		return "never opened the church"
	return "" if worst <= Occlusion.LOS_BUDGET + 12 else "%d sight lines in one frame" % worst


func test_slice_lowers_the_lantern() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var slice := Slice.new()
	root.add_child(slice)
	var inside := Vector3(17, 0, 27)   # THE DROWNED LANTERN
	for i in 30:
		slice.update(1.0 / 60.0, inside)
	var err := ""
	var nodes: Array = slice.occ_nodes.get("b1", [])
	if nodes.is_empty():
		err = "no lowering meshes for b1"
	elif absf(float((nodes[0] as GeometryInstance3D).get_instance_shader_parameter("cut_h")) - Occlusion.CUT) > 1e-4:
		err = "b1 cut_h %s" % (nodes[0] as GeometryInstance3D).get_instance_shader_parameter("cut_h")
	elif slice.roofs.has("b1") and (slice.roofs.b1.nodes as Array).any(func(n: Node3D) -> bool: return n.visible):
		err = "b1 roof still showing"
	elif slice.occ_cut.get("b2", 1000.0) < 100.0:
		err = "the smithy lowered too"
	elif slice.dark_img.get_pixel(int((17.0 - float(slice.meta.box.x0)) / Slice.DARK_TEXEL),
			int((27.0 - float(slice.meta.box.z0)) / Slice.DARK_TEXEL)).r != 0.0:
		err = "his own room is dark"
	if err == "":
		for i in 45:
			slice.update(1.0 / 60.0, Vector3(4, 0, 34))   # off to the south-west, clear in front of it
		if slice.occ_cut.get("b1", 0.0) < 100.0:
			err = "b1 still lowered after he left"
	root.remove_child(slice)
	slice.free()
	return err
