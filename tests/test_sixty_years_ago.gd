extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const SHRINE := Vector2(-49, 48)
const CRASH := Vector2(-15, -66)
const TREES := ["tree", "fruit_tree"]

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


static func _in_the_light(p: Dictionary) -> bool:
	return Era.shown(int(p.get("era", Era.ALWAYS)), false).x > 0.5


static func _today(p: Dictionary) -> bool:
	return Era.shown(int(p.get("era", Era.ALWAYS)), false).y > 0.5


func _near(at: Vector2, r: float, keep: Callable) -> Array:
	return b.pieces.filter(func(p: Dictionary) -> bool: return MapBuilder._centre(p).distance_to(at) < r and keep.call(p))


func test_the_shrine_is_gone_in_the_light() -> String:
	var r: Array = b.quest.shrine.rect
	var mid := Vector2((r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0)
	if _near(mid, 2.0, _today).is_empty():
		return "no shrine stands at %s today" % mid
	var left := _near(mid, 2.0, func(p: Dictionary) -> bool: return _in_the_light(p) and not p.kind in TREES + ["ground", "tuft"])
	if not left.is_empty():
		return "%d pieces of the shrine stand in the light, first %s" % [left.size(), left[0]]
	for c: Dictionary in b.colliders:
		if EraWorld.rect_of(c).has_point(mid) and _in_the_light(c):
			return "the shrine still stops him in the light"
	return ""


func test_its_prompts_go_with_it_and_come_back() -> String:
	var gates := Gates.new()
	gates.setup(b.gates, WorldGrid.new(b.colliders.duplicate()), false)
	var shrine := Shrine.new().setup(b.quest, gates, null, null, 1)
	var r: Array = b.quest.shrine.rect
	var at := Vector3(float(r[2]) + 0.3, 0, (r[1] + r[3]) / 2.0)
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-60, 30, 40, 40)
	shrine.era = EraWorld.new().setup(grid, {}, [])
	var dark := shrine.near(at)
	shrine.era.ring(Vector2(at.x, at.z), 5.5, 1.0)
	var lit := shrine.near(at)
	shrine.era.ring(Vector2(at.x, at.z), 0.0, 0.0)
	var after := shrine.near(at)
	shrine.free()
	gates.free()
	if dark.is_empty() or after.is_empty():
		return "unlit, the shrine offers %s then %s" % [dark, after]
	return "" if lit.is_empty() else "in the light it still offers %s" % lit.prompt


func test_every_tree_is_younger_in_the_light() -> String:
	var old := {}
	var young := {}
	for p: Dictionary in b.pieces:
		if p.kind in TREES:
			var at := MapBuilder._centre(p).snapped(Vector2(0.01, 0.01))
			if _today(p) and _in_the_light(p):
				return "the %s at %s is the same in both times" % [p.kind, at]
			(old if _today(p) else young)[at] = p
	if old.size() < 50:
		return "only %d trees today" % old.size()
	for at: Vector2 in old:
		if String(old[at].get("style", "")) == "young":
			if young.has(at):
				return "the sapling at %s was already there sixty years ago" % at
		elif not young.has(at):
			return "no younger tree at %s" % at
		elif float(young[at].h) >= float(old[at].h) * 0.8:
			return "the tree at %s is %.1f m then and %.1f m today" % [at, young[at].h, old[at].h]
	return ""


func test_the_alien_machinery_is_gone_in_the_light() -> String:
	var spots := { "the engine": [b.quest.power.engine, 0.8] }
	for i in b.quest.lab.pylons.size():
		spots["pylon %d" % i] = [b.quest.lab.pylons[i], 0.7]
	spots["the font"] = [b.quest.lab.font, 1.5]
	for id: String in spots:
		var at := Vector2(spots[id][0].x, spots[id][0].z)
		var raised := func(p: Dictionary) -> bool: return p.kind in ["obox", "model"] or float(p.get("h", 0.0)) > 0.3
		if _near(at, spots[id][1], func(p: Dictionary) -> bool: return _today(p) and raised.call(p)).is_empty():
			return "%s isn't there today" % id
		var left := _near(at, spots[id][1], func(p: Dictionary) -> bool: return _in_the_light(p) and raised.call(p) and not p.kind in TREES)
		if not left.is_empty():
			return "%s leaves %s in the light" % [id, left[0]]
		for c: Dictionary in b.colliders:
			if EraWorld.rect_of(c).has_point(at) and _in_the_light(c):
				return "%s still stops him in the light" % id
	return ""


func test_a_machines_live_parts_go_in_the_light_and_come_back_as_they_were() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-40, -40, 80, 80)
	var era := EraWorld.new().setup(grid, {}, [])
	var machine := Node3D.new()
	tree.root.add_child(machine)
	var glow := MeshInstance3D.new()
	glow.mesh = BoxMesh.new()
	glow.material_override = StandardMaterial3D.new()
	var light := OmniLight3D.new()
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	body.material_override = Grey.mat("#ffffff", "", true)
	for n: Node3D in [glow, light, body]:
		machine.add_child(n)
	era.add_thing(machine, Era.PRESENT)
	era.ring(Vector2.ZERO, 5.5, 1.0)
	var err := ""
	if glow.layers != 0 or light.light_cull_mask != 0:
		err = "in the light: glow %d, light %d" % [glow.layers, light.light_cull_mask]
	elif body.get_instance_shader_parameter("bh_era") != Vector2(0, 1):
		err = "its body is drawn %s" % body.get_instance_shader_parameter("bh_era")
	era.ring(Vector2.ZERO, 0.0, 0.0)
	if err == "" and (glow.layers != 1 or light.light_cull_mask == 0):
		err = "unlit again: glow %d, light %d" % [glow.layers, light.light_cull_mask]
	machine.free()
	return err


func test_the_star_is_in_the_air_over_the_lake_in_the_light() -> String:
	var surface := func(p: Dictionary) -> bool: return p.kind == "obox" and p.color == MapBuilder.HULL.trim_prefix("#") or p.get("color", "") == MapBuilder.HULL
	var then := _near(CRASH, 6.0, func(p: Dictionary) -> bool: return surface.call(p) and _in_the_light(p))
	var now := _near(CRASH, 6.0, func(p: Dictionary) -> bool: return surface.call(p) and _today(p))
	if then.is_empty() or now.is_empty():
		return "hull pieces: %d then, %d now" % [then.size(), now.size()]
	for p: Dictionary in now:
		if _height(p) > -4.0:
			return "a piece of today's wreck lies at %.1f m" % _height(p)
	for p: Dictionary in then:
		if _height(p) < -MapBuilder.CRATER_DEEP - 1.0:
			return "a piece of the falling star lies at %.1f m" % _height(p)
	return ""


static func _height(p: Dictionary) -> float:
	return float(p.at[1]) if p.kind == "obox" else float(p.y0)


func test_the_star_shows_only_from_out_on_the_jetty_with_the_lantern_lit() -> String:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-60, -90, 120, 160)
	var era := EraWorld.new().setup(grid, {}, [])
	era.crash = CRASH
	var jetty: Array = b.layout.data.dressing.filter(func(d: Dictionary) -> bool: return d.kind == "jetty")[0].rect
	var across: float = (jetty[0] + jetty[2]) / 2.0
	for c: Array in [["the jetty's end", Vector3(across, 0, jetty[1] + 1.0), true, true], ["the jetty's end", Vector3(across, 0, jetty[1] + 1.0), false, false],
			["the jetty's foot", Vector3(across, 0, jetty[3]), true, false], ["the shore across from it", Vector3(CRASH.x, 0, -48), true, false],
			["the hostel", Vector3(-49, 0, -39), true, false], ["the village square", Vector3(1, 0, 21), true, false],
			["the jetty's end again", Vector3(across, 0, jetty[1] + 1.0), true, true]]:
		era.lit = c[2]
		for i in 180:
			era.update(1.0 / 60.0, c[1])
		if era.lit_at(CRASH) != c[3]:
			return "from %s, lantern lit %s: the star shown %s" % [c[0], c[2], era.lit_at(CRASH)]
	return ""


func test_every_ruin_is_a_building_in_the_light() -> String:
	for d: Dictionary in b.layout.data.dressing:
		if d.kind != "ruin" and d.kind != "drowned_roof":
			continue
		if not d.has("whole"):
			return "%s is still a ruin in the light" % d.get("name", d.kind)
		if not b.roofs.has(String(d.name)) or Era.shown(int(b.roofs[d.name].era), false).x < 0.5:
			return "%s has no roof in the light" % d.name
	return ""


func _walker(living: Living) -> Zombie:
	var horde := Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(horde)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Slice.DIR + "meta.json"))
	horde.setup(WorldGrid.new([]), [], Zombie.load_looks(null), meta.zombie.parts, ZombieClips.load_file())
	horde.living = living
	return horde.spawn_at("walker", Vector3.ZERO, 100.0, false)


func test_the_dead_are_people_in_the_light_whole_or_in_pieces() -> String:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-20, -20, 40, 40)
	var era := EraWorld.new().setup(grid, {}, [])
	var living := Living.new().setup(era)
	var z := _walker(living)
	z.light_eyes(Color.RED)
	var skins: Array = living.bodies[0].skins
	var err := ""
	if skins.size() != z.parts.size():
		err = "%d of %d parts have a living look" % [skins.size(), z.parts.size()]
	era.ring(Vector2.ZERO, 5.5, 1.0)
	living.update()
	for i in skins.size():
		if err != "":
			break
		if not skins[i].visible or skins[i].get_instance_shader_parameter("bh_era") != Vector2(1, 0):
			err = "%s isn't living in the light" % z.parts[i]
		elif z.meshes[i].get_instance_shader_parameter("bh_era") != Vector2(0, 1):
			err = "%s is still dead in the light" % z.parts[i]
	if err == "" and z.eyes.any(func(e: MeshInstance3D) -> bool: return e.layers != 0):
		err = "his eyes still glow in the light"
	var arm := z.mesh_of("armLL")
	var rd := z.sever("armLL")
	living.update()
	if err == "" and (arm == null or not arm.find_children("Living_*", "", true, false).any(func(n: Node) -> bool: return (n as Node3D).visible)):
		err = "a severed arm goes blank in the light"
	era.ring(Vector2.ZERO, 0.0, 0.0)
	living.update()
	if err == "" and (skins.any(func(s: MeshInstance3D) -> bool: return s.visible) or z.eyes.any(func(e: MeshInstance3D) -> bool: return e.layers == 0)):
		err = "unlit, he is still a living man"
	if rd:
		rd.free()
	z.get_parent().free()
	return err

const HYMN_WINDOWS := [9.0, 11.3, 13.6]


func _pieces_of(kind: String, area: Rect2, keep: Callable) -> Array:
	return b.pieces.filter(func(p: Dictionary) -> bool:
		return p.kind == kind and p.has("rect") and area.encloses(Rect2(p.rect[0], p.rect[1], p.rect[2] - p.rect[0], p.rect[3] - p.rect[1])) and keep.call(p))


func test_the_hymn_windows_are_common_glass_in_the_light() -> String:
	var at: Vector2 = b.layout.buildings["C"].rect.position
	for x: float in HYMN_WINDOWS:
		var window := Rect2(at.x + x - 0.6, at.y - 0.2, 1.2, 0.4)
		if _pieces_of("glass", window, _in_the_light).is_empty():
			return "no glass in the window at %.1f in the light" % x
		if not _pieces_of("glass", window, _today).is_empty():
			return "the window at %.1f keeps the old glass behind the hymn today" % x
	var look := OdditronLook.new().setup(b.quest, null, null, null, null)
	var before := look.nave.get_child_count()
	look.build_hymn([0, 1, 2])
	var hymn := look.nave.get_children().slice(before)
	var err := "no hymn glass was built" if hymn.is_empty() else ""
	for n: Node in hymn:
		if not look.today.has(n):
			err = "%s of the hymn stays in the light" % n.name
	look.free()
	return err


func test_the_bells_hang_unmarked_in_the_light() -> String:
	for sym: String in b.quest.bells:
		var at: Vector2 = b.quest.bells[sym].at
		var signs := func(p: Dictionary) -> bool: return p.kind == "obox" and p.color == "#2a2824"
		if _near(at, 0.8, func(p: Dictionary) -> bool: return signs.call(p) and _today(p)).is_empty():
			return "no %s carved by its bell today" % sym
		if not _near(at, 0.8, func(p: Dictionary) -> bool: return signs.call(p) and _in_the_light(p)).is_empty():
			return "the %s is carved by its bell sixty years ago" % sym
	return ""


func _under() -> Array:
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	var era := EraWorld.new()
	var room: Dictionary = b.quest.get("cave", {})
	if not room.is_empty():
		era.cave = room.rect
		era.mouth = room.door
	era.setup(grid, {}, b.era_colliders)
	var gates := Gates.new()
	gates.era = era
	gates.setup(b.gates, grid, false)
	var lab := Lab.new().setup(b.quest, gates, null, null)
	var monks := MonkLock.new().setup(b.quest, null, 1)
	lab.era = era
	monks.era = era
	return [grid, gates, lab, monks, era]


func _free_under(w: Array) -> void:
	for n: Node in [w[2], w[3], w[1]]:
		n.free()


func test_the_labs_door_is_wall_in_the_light_shut_or_open() -> String:
	var w := _under()
	var grid: WorldGrid = w[0]
	var lab: Lab = w[2]
	var era: EraWorld = w[4]
	var door: Vector3 = lab.data.door_at
	var gate := (w[1] as Gates).by_id(MapBuilder.LAB_DOOR)
	var err := ""
	for open: bool in [false, true]:
		if open:
			(w[1] as Gates).open(gate)
		for z: float in [-1.3, 0.0, 1.3]:
			era.ring(Vector2(door.x + 2.0, door.z), 5.5, 1.0)
			if grid.is_clear(door.x, door.z + z, 0.1):
				err = "open %s: he can walk through the wall at %.1f in the light" % [open, z]
			era.ring(Vector2.ZERO, 0.0, 0.0)
			if grid.is_clear(door.x, door.z + z, 0.1) != open:
				err = "open %s: unlit, the doorway at %.1f is %s" % [open, z, "clear" if not open else "blocked"]
	_free_under(w)
	if err != "":
		return err
	var doorway := Rect2(door.x - 0.2, door.z - 1.55, 0.4, 3.1)
	var tall := 0.0
	for p: Dictionary in _pieces_of("wall", doorway, _in_the_light):
		if Rect2(p.rect[0], p.rect[1], p.rect[2] - p.rect[0], p.rect[3] - p.rect[1]).size.y > 2.9:
			tall = maxf(tall, float(p.get("y0", 0.0)) + float(p.h))
	if tall < 3.9:
		return "the wall fills the doorway to %.1f m in the light" % tall
	var metal := func(p: Dictionary) -> bool: return p.kind == "obox" and p.color == UnderDress.METAL_EDGE
	if not _near(Vector2(door.x + 0.5, door.z), 2.5, func(p: Dictionary) -> bool: return metal.call(p) and _in_the_light(p)).is_empty():
		return "the door's metal frame stands in the light"
	return "" if not _near(Vector2(door.x + 0.5, door.z), 2.5, func(p: Dictionary) -> bool: return metal.call(p) and _today(p)).is_empty() else "no metal frame today"


func test_no_prompt_for_a_door_that_is_wall() -> String:
	var w := _under()
	var lab: Lab = w[2]
	var monks: MonkLock = w[3]
	var era: EraWorld = w[4]
	var at: Vector3 = lab.data.door_at + Vector3(0.9, 0, 0)
	lab.solved = true
	lab.powered = true
	var err := ""
	if String(monks.near(at).get("prompt", "")) != "TRY THE DOOR" or String(lab.near(at).get("prompt", "")) != "OPEN THE DOOR":
		err = "unlit, the door offers %s and %s" % [monks.near(at), lab.near(at)]
	era.ring(Vector2(at.x, at.z), 5.5, 1.0)
	if err == "" and not (monks.near(at).is_empty() and lab.near(at).is_empty()):
		err = "in the light the wall offers %s and %s" % [monks.near(at), lab.near(at)]
	if err == "" and not (lab.today as Array).has((w[1] as Gates).by_id(MapBuilder.LAB_DOOR).node):
		err = "the door's leaves stay in the light"
	_free_under(w)
	return err


func test_the_light_is_out_in_the_lab_till_he_is_clear_of_its_door() -> String:
	var w := _under()
	var lab: Lab = w[2]
	var door: Vector3 = lab.data.door_at
	var inside := door + Vector3(-3, 0, 0)
	var err := ""
	for state: String in ["open", "asking", "told", "fight", "done"]:
		lab.state = state
		if not lab.smothers(inside, true):
			err = "the lantern burns in the lab while it is %s" % state
	var on_the_sill := door + Vector3(0.3, 0, 0)
	var against_it := door + Vector3(MapBuilder.WALL_T / 2.0 + Player.RADIUS, 0, 0)
	var against_the_shut_door := door + Vector3(0.45 + Player.RADIUS, 0, 0)
	if err == "" and not (lab.smothers(on_the_sill, false) and lab.smothers(against_it, false)):
		err = "coming out with the light down, the wall would close on him"
	if err == "" and lab.smothers(against_it, true):
		err = "coming up to the wall with the light lit puts it out"
	if err == "" and lab.smothers(against_the_shut_door, false):
		err = "he can't light it standing at the shut door"
	_free_under(w)
	return err


func test_the_lab_is_out_of_sight_behind_the_wall() -> String:
	var w := _under()
	var lab: Lab = w[2]
	var era: EraWorld = w[4]
	var door: Vector3 = lab.data.door_at
	var err := "unlit, the lab is walled off" if lab.walled_off() else ""
	era.ring(Vector2(door.x + 3.0, door.z), 5.5, 1.0)
	if err == "" and not lab.walled_off():
		err = "lit, the lab still shows through the wall"
	era.ring(Vector2(door.x + 9.0, door.z), 5.5, 1.0)
	if err == "" and lab.walled_off():
		err = "the lab is walled off by a light that doesn't reach its door"
	_free_under(w)
	return err


func _doorway_filled(slice: Slice, named: String) -> bool:
	var door: Vector3 = b.quest.lab.door_at
	var across := AABB(Vector3(door.x - 0.1, 0.1, door.z - 1.4), Vector3(0.2, 3.5, 2.8))
	for n: Node3D in slice.map_meshes.root.get_children():
		if n.visible and n is MeshInstance3D and String(n.name).begins_with(named) and (n as MeshInstance3D).get_aabb().encloses(across):
			return true
	return false


func test_the_wall_between_shows_with_the_undercroft_not_the_lab() -> String:
	var slice := Slice.new()
	slice.map_meshes = MapMeshes.build(b)
	slice.add_child(slice.map_meshes.root)
	var in_the_light := "cut_era%d_" % Era.PAST
	slice.show_area("X", false)
	var err := ""
	if not _doorway_filled(slice, in_the_light):
		err = "the lab hidden, the wall across its door goes with it"
	elif not _doorway_filled(slice, "cut_X"):
		err = "the lab hidden, the antechamber's west wall goes with it"
	slice.show_area("U", false)
	if err == "" and (_doorway_filled(slice, in_the_light) or _doorway_filled(slice, "cut_X")):
		err = "the undercroft hidden, its wall stays"
	slice.free()
	return err


func test_a_sapling_never_thins_out_and_a_grown_tree_still_does() -> String:
	var thins := func(p: Dictionary) -> bool:
		var m := MapMeshes.new()
		m._piece(b, p)
		var any := m._buckets.values().any(func(k: Dictionary) -> bool: return (k.mat as ShaderMaterial).shader.code.contains("#define TREE"))
		m.root.free()
		return any
	var tallest := 0.0
	var seen := { true: 0, false: 0 }
	for p: Dictionary in b.pieces:
		if p.kind != "fruit_tree":
			continue
		var sapling: bool = p.style == "young"
		seen[sapling] += 1
		tallest = maxf(tallest, float(p.h)) if sapling else tallest
		if seen[sapling] < 6 and thins.call(p) == sapling:
			return "a %s of %.1f m %s" % [p.style, p.h, "thins out" if sapling else "hides him and never thins"]
	return "" if seen[true] > 10 and seen[false] > 10 and tallest < 3.5 else "%s trees, the tallest sapling %.1f m" % [seen, tallest]
