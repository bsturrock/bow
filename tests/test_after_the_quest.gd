extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const HOSTEL := Rect2(-54, -46, 10, 6)
const ABOVE_THE_RUIN := 2.0
const OUTSIDE_NORTH := Vector2(-49, -48)
const INSIDE := Vector2(-49, -43)
const DROP_FROM := 8.0
const EPS := 0.01

var b: MapBuilder
var slice: Slice


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	slice = Slice.new()
	slice.use_map(b)
	_tree().root.add_child(slice)


func teardown() -> void:
	slice.free()
	LakeGlow.water = []
	LakeGlow.dry = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _changing() -> Array:
	return (b.colliders + b.era_colliders).filter(func(c: Dictionary) -> bool:
		return Era.in_present(c, false) != Era.in_present(c, true) and not c.get("noPhysics", false))


static func _untagged(present: Array) -> Array:
	return present.map(func(d: Dictionary) -> Dictionary:
		var u := d.duplicate()
		u.erase("era")
		return u)


func _built_whole_for(done: bool) -> PhysicsWorld:
	var view := SubViewport.new()
	view.own_world_3d = true
	_tree().root.add_child(view)
	var roofs := {}
	for id: String in b.roofs:
		if Era.in_present(b.roofs[id], done):
			roofs[id] = _untagged([b.roofs[id]])[0]
	var w := PhysicsWorld.new()
	view.add_child(w)
	return w.build(_untagged((b.colliders + b.era_colliders).filter(Era.in_present.bind(done))), roofs)


static func _drop(w: PhysicsWorld, from: Vector3, to: Vector3) -> float:
	var hit := w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, PhysicsWorld.LAYER_WORLD))
	return -INF if hit.is_empty() else (hit.position as Vector3).y if from.y != to.y else (hit.position as Vector3).z


func _same_solids(w: PhysicsWorld, done: bool) -> String:
	var whole := _built_whole_for(done)
	await _tree().physics_frame
	var when := "after" if done else "before"
	var err := ""
	var rays: Array = [[Vector3(OUTSIDE_NORTH.x, ABOVE_THE_RUIN, OUTSIDE_NORTH.y), Vector3(INSIDE.x, ABOVE_THE_RUIN, INSIDE.y), "thrown at the hostel's north wall"]]
	for c: Dictionary in _changing():
		var at := EraWorld.rect_of(c).get_center()
		rays.append([Vector3(at.x, DROP_FROM, at.y), Vector3(at.x, 0.05, at.y), "dropped onto %s at %s" % [c.kind, at]])
	for r: Array in rays:
		var got := _drop(w, r[0], r[1])
		var want := _drop(whole, r[0], r[1])
		if absf(got - want) > EPS and not (is_inf(got) and is_inf(want)):
			err = "%s the quest a body %s stops at %.2f, where the world built whole for that present stops it at %.2f" % [when, r[2], got, want]
			break
	whole.get_parent().free()
	return err


func test_ragdolls_meet_the_standing_hostel_and_not_the_ruin() -> String:
	var w := PhysicsWorld.new()
	_tree().root.add_child(w)
	w.build(b.colliders, b.roofs)
	await _tree().physics_frame
	var err: String = await _same_solids(w, false)
	if err == "":
		var t := Time.get_ticks_usec()
		w.show_era(b.colliders + b.era_colliders, b.roofs, true)
		print("physics show_era: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		await _tree().physics_frame
		err = await _same_solids(w, true)
	w.free()
	return err


func _sheltered(w: Weather, at: Vector2) -> bool:
	return w.get_children().any(func(n: Node) -> bool:
		return n is GPUParticlesCollisionBox3D and not n.is_queued_for_deletion() \
			and AABB((n as Node3D).position - (n as GPUParticlesCollisionBox3D).size / 2.0, (n as GPUParticlesCollisionBox3D).size).has_point(Vector3(at.x, 1.0, at.y)))


func _splash(w: Weather) -> Image:
	return ((w.splash_mat.get_shader_parameter("splash_map") as ImageTexture).get_image())


func _indoors(img: Image, at: Vector2) -> bool:
	var box: Dictionary = slice.world.box
	return img.get_pixel(int((at.x - float(box.x0)) / Weather.SPLASH_CELL), int((at.y - float(box.z0)) / Weather.SPLASH_CELL)).g > 0.5


func test_rain_stops_at_the_standing_hostels_roof() -> String:
	var w := Weather.new()
	_tree().root.add_child(w)
	w.setup(slice)
	var err := ""
	if _sheltered(w, INSIDE) or _indoors(_splash(w), INSIDE):
		err = "before the quest the ruin is roofed against the rain"
	var t := Time.get_ticks_usec()
	w.shelter(true)
	print("weather shelter: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var box: Dictionary = slice.world.box
	var whole := Weather.bake_splash_map(slice.floor_surface, Weather.rooms_of(slice.world, true), Weather.waters_of(slice.world),
		Rect2(float(box.x0), float(box.z0), float(box.x1) - float(box.x0), float(box.z1) - float(box.z0)), Weather.SPLASH_CELL)
	var img := _splash(w)
	if err == "" and not _sheltered(w, INSIDE):
		err = "after the quest rain falls through the hostel's roof"
	elif err == "" and not _indoors(img, INSIDE):
		err = "after the quest rain splashes on the hostel's floor"
	elif err == "" and img.get_data() != whole.get_data():
		err = "after the quest the splash map differs from one baked whole for the after-quest present"
	w.free()
	return err


func test_the_dead_see_the_standing_hostels_walls() -> String:
	var grid := b.full_grid()
	var era := EraWorld.new().setup(grid, {}, b.era_colliders)
	var occ := Occlusion.new().setup(b.occluders, [], grid)
	occ.present = era.present
	if not occ.clear_line(OUTSIDE_NORTH, INSIDE):
		return "before the quest the ruin's knee-high wall blocks the sight line"
	era.finish()
	var t := Time.get_ticks_usec()
	occ.rebuild_sight()
	print("occlusion rebuild_sight: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	if occ.clear_line(OUTSIDE_NORTH, INSIDE):
		return "after the quest the sight line passes through the hostel's wall"
	return ""


func test_the_deads_nav_after_the_quest_is_the_after_present() -> String:
	var grid := b.full_grid()
	var era := EraWorld.new().setup(grid, {}, b.era_colliders)
	var nav := Nav.new(grid, grid.bounds, 1.0, era.present)
	era.on_present_change = nav.rebuild_rect
	var t := Time.get_ticks_usec()
	era.finish()
	print("era finish with nav: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var fresh := Nav.new(grid, grid.bounds, 1.0, era.present)
	if nav.blocked != fresh.blocked:
		return "after the quest the dead's map of walls isn't the after-quest present"
	if nav.edges != fresh.edges:
		return "after the quest the dead's steps between cells aren't the after-quest present"
	return ""


func test_no_grass_grows_through_the_hostels_floor() -> String:
	var floor := HOSTEL.grow(-MapBuilder.RUIN_T)
	for p: Dictionary in b.pieces:
		if p.kind == "tuft" and floor.has_point(Vector2(float(p.at[0]), float(p.at[1]))) and Era.shown(int(p.get("era", 0)), true).y > 0.0:
			return "a tuft at %s grows through the hostel's floor after the quest" % [p.at]
	return ""
