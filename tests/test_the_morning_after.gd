extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const HOSTEL := Rect2(-54, -46, 10, 6)
const INN_SIGN := Vector2(37.2, 20.0)
const TAPROOM := Vector2(34.5, 15)

var b: MapBuilder
var looks: Array = []


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func teardown() -> void:
	for n: Node in looks:
		if is_instance_valid(n):
			n.free()
	looks.clear()


func _era(done: bool) -> EraWorld:
	var grid := WorldGrid.new([])
	grid.bounds = b.layout.bounds()
	var era := EraWorld.new().setup(grid, {}, [])
	if done:
		era.finish()
	return era


func _in_front_of(rect: Array) -> Vector3:
	return Vector3((float(rect[0]) + float(rect[2])) / 2.0, 0, float(rect[3]) + 0.4)


func test_the_hostel_has_a_fletcher_once_it_stands() -> String:
	var hostel: Array = (b.quest.fletchers as Array).filter(func(t: Dictionary) -> bool: return HOSTEL.has_point(t.at))
	if hostel.size() != 1:
		return "%d fletcher's tables in the hostel" % hostel.size()
	var at := _in_front_of(hostel[0].rect)
	if Fletcher.new().setup(b.quest, _era(false)).near(at):
		return "the ruin sells arrows before the quest is done"
	var after := _era(true)
	var f := Fletcher.new().setup(b.quest, after)
	if not f.near(at):
		return "the standing hostel's fletcher doesn't serve"
	var camp: Array = f.tables.filter(func(t: Dictionary) -> bool: return not HOSTEL.has_point(t.at))
	if camp.size() != 1 or not f.near(_in_front_of(camp[0].rect)):
		return "the camp's fletcher stopped serving"
	if not b.full_grid().is_clear(at.x, at.z, Player.RADIUS):
		return "there's no room to stand at the hostel's bench"
	after.lit = true
	after.anchor = at
	for i in 30:
		after.update(1.0 / 30.0, at)
	return "" if not f.near(at) else "in the lantern's light the bench is gone but still sells"


func _hatch_spawns() -> Array:
	return b.spawns.filter(func(s: Array) -> bool: return s.size() > 3 and String(s[3]) == "hatch")


func test_the_reeves_hatch_stops_being_a_lair_once_the_quest_is_done() -> String:
	var hatch := _hatch_spawns()
	if hatch.size() != 1:
		return "%d hatch lairs" % hatch.size()
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	var grid := WorldGrid.new([])
	grid.bounds = b.layout.bounds()
	var h := Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(grid, hatch, looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), meta.zombie.parts, ZombieClips.load_file())
	var hunter := Vector3(float(hatch[0][0]) + 20.0, 0, float(hatch[0][1]))
	h.nav.update(hunter.x, hunter.z)
	var err := ""
	var before := h.spawn("walker", 90.0, hunter)
	if before == null:
		err = "the hatch never let one out before the quest"
	else:
		h.zombies.erase(before)
		before.free()
		h.after = true
		for i in 20:
			if h.spawn("walker", 90.0, hunter) != null:
				err = "the dead still climb out of the hatch after the quest"
				break
	h.free()
	return err


func test_the_inn_is_called_the_lantern_once_it_hangs_again() -> String:
	var w := Whereabouts.new(MapLayout.load_file(PATH))
	w.era = _era(false)
	w.update(1.0, 34.5, 22)
	var before: Array = []
	for i in 10:
		var said := w.update(0.1, TAPROOM.x, TAPROOM.y)
		if said != "":
			before.append(said)
	w.update(1.0, 34.5, 22)
	w.era = _era(true)
	var after: Array = []
	for i in 10:
		var said := w.update(0.1, TAPROOM.x, TAPROOM.y)
		if said != "":
			after.append(said)
	if before != ["THE DROWNED LANTERN"] or after != ["THE LANTERN"]:
		return "before %s, after %s" % [before, after]
	return ""


func test_the_sign_gains_a_lit_lantern_after_and_reads_as_always_before() -> String:
	var before := 0
	var after := 0
	for p: Dictionary in b.pieces:
		if p.kind != "obox" or Vector2(float(p.at[0]), float(p.at[2])).distance_to(INN_SIGN) > 1.7 or float(p.at[1]) < 1.5:
			continue
		var era := int(p.get("era", 0))
		if Era.shown(era, false).y > 0.5:
			before += 1
		if Era.shown(era, true).y > 0.5:
			after += 1
		if era != 0 and era != Era.AFTER:
			return "a piece of the sign has era %d" % era
	if after - before != InnDress.SIGN_LIT_LANTERN.size():
		return "the sign has %d pieces before and %d after" % [before, after]
	var flames := b.pieces.filter(func(p: Dictionary) -> bool:
		return p.kind == "glow" and int(p.get("era", 0)) == Era.AFTER and float(p.y0) > 1.5 \
			and Vector2((float(p.rect[0]) + float(p.rect[2])) / 2.0, (float(p.rect[1]) + float(p.rect[3])) / 2.0).distance_to(INN_SIGN) < 1.7)
	if flames.size() != 1:
		return "the painted lantern on the sign has %d flames that glow after" % flames.size()
	return ""
