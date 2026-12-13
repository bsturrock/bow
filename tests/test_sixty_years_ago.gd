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


func test_the_crash_shows_from_the_shore_while_the_lantern_burns() -> String:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-40, -90, 80, 80)
	var era := EraWorld.new().setup(grid, {}, [])
	era.crash = CRASH
	var jetty := Vector3(-6, 0, -56)
	for lit: bool in [true, false]:
		era.lit = lit
		era.star_falls = lit
		for i in 180:
			era.update(1.0 / 60.0, jetty)
		if era.lit_at(CRASH) != lit:
			return "lantern lit %s: the crash shown %s" % [lit, era.lit_at(CRASH)]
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
