extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0
const VIEW := Rect2(0, 0, 1600, 900)

var b: MapBuilder
var present: WorldGrid
var past: WorldGrid


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	present = WorldGrid.new(b.colliders.duplicate())
	past = WorldGrid.new(b.colliders.duplicate() + b.era_colliders.filter(func(c: Dictionary) -> bool: return int(c.era) & Era.PAST))
	present.bounds = b.layout.bounds()
	past.bounds = b.layout.bounds()


func _in_the_linen_store(fuel := Lantern.BURN) -> Lantern:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("lantern in hand")
	l.events.clear()
	l.fuel = fuel
	return l


func _kinds(l: Lantern) -> Array:
	var out: Array = l.events.map(func(e: Dictionary) -> String: return String(e.kind))
	l.events.clear()
	return out


func test_the_ladder_stands_in_the_linen_store_and_the_hatch_in_the_attic() -> String:
	var q: Dictionary = b.quest.lantern
	for id: String in ["ladder", "attic_hatch", "rafter"]:
		if not q.has(id):
			return "no %s in the quest's data" % id
	if b.layout.area_at(q.ladder.land.x, q.ladder.land.z) != "H" or Whereabouts.new(b.layout).room_at("H", q.ladder.land.x, q.ladder.land.z) != "Linen store":
		return "the ladder isn't in the linen store"
	for id: String in ["attic_hatch", "rafter"]:
		var at: Vector3 = q[id].at
		if b.layout.area_at(at.x, at.z) != "T":
			return "the %s isn't in the attic" % id
	if not past.is_clear(q.ladder.land.x, q.ladder.land.z, Player.RADIUS) or not present.is_clear(q.attic_hatch.land.x, q.attic_hatch.land.z, Player.RADIUS):
		return "a landing is blocked"
	if present.is_clear(q.ladder.at.x, q.ladder.at.z - 0.05, 0.05) == false:
		return "unlit, the ladder's foot still blocks the floor"
	if past.is_clear(q.ladder.at.x, q.ladder.at.z - 0.05, 0.05):
		return "in the light the ladder is not solid"
	return ""


func test_the_ladder_is_offered_only_in_the_light_and_the_hatch_always() -> String:
	var l := _in_the_linen_store()
	var foot: Vector3 = l.data.ladder.land
	if l.near(foot).get("prompt", "") != "CLIMB THE LADDER":
		return "lit, the ladder offers nothing"
	l.fuel = 0.0
	if l.near(foot).get("prompt", "") == "CLIMB THE LADDER":
		return "unlit, the ladder isn't there, yet it's offered"
	l.fuel = Lantern.BURN
	(l.near(foot).use as Callable).call()
	if l.place != "attic" or _kinds(l) != ["climbed"]:
		return "the ladder didn't take him up"
	var top: Vector3 = l.data.attic_hatch.land
	l.fuel = 0.0
	var o := l.near(top)
	if o.get("prompt", "") != "CLIMB DOWN":
		return "unlit in the attic, the hatch offers %s" % o.get("prompt", "nothing")
	(o.use as Callable).call()
	return "" if l.place == "above" and _kinds(l) == ["climbed"] else "the hatch didn't take him down"


func test_the_climb_up_and_down_runs_through_the_trap() -> String:
	var c := Climb.new().setup(b.quest.lantern)
	var err := ""
	for leg: Array in [["ladder", "attic_hatch"], ["attic_hatch", "ladder"]]:
		var from: Dictionary = b.quest.lantern[leg[0]]
		if not c.go(leg[0], leg[1], from.land):
			err = "%s to %s didn't start" % leg
			break
		while c.busy():
			c.update(DT)
		if (c.events[-1].at as Vector3).distance_to(b.quest.lantern[leg[1]].land) > 0.01:
			err = "%s to %s landed off the land" % leg
		c.events.clear()
	c.free()
	return err


func test_the_sleeper_is_seen_on_the_way_from_the_hatch_to_the_rafter() -> String:
	var l := _in_the_linen_store()
	l.place = "attic"
	var a: Vector3 = l.data.attic_hatch.land
	var z: Vector3 = l.data.rafter.at
	var seen := false
	for k in 41:
		l.update(DT, a.lerp(Vector3(z.x, 0, z.z + 1.0), k / 40.0), { "night": true })
		seen = seen or l.seen.has("lantern_attic")
	if not seen:
		return "the sleeper is not seen between the hatch and the rafter"
	l.place = "above"
	l.seen.clear()
	l.update(DT, b.quest.lantern.ladder.land, { "night": true })
	return "" if not l.seen.has("lantern_attic") else "the sleeper is seen from below"


func test_the_rafter_is_offered_lit_or_dark_and_opens_the_close_view() -> String:
	var l := _in_the_linen_store(0.0)
	l.place = "attic"
	var at := Vector3(l.data.rafter.at.x, 0, (l.data.rafter.rect[3] as float) + Player.RADIUS + 0.05)
	if not present.is_clear(at.x, at.z, Player.RADIUS):
		return "nowhere to stand under the rafter"
	var o := l.near(at)
	if o.get("prompt", "") != "LOOK AT THE RAFTER":
		return "dark, the rafter offers %s" % o.get("prompt", "nothing")
	(o.use as Callable).call()
	if _kinds(l) != ["rafter_read"]:
		return "looking at the rafter raised nothing"
	var v := CloseView.new()
	v.open({ "draw": RafterMap.draw, "plan": l.data.rafter_map, "prompt": "E   STEP BACK" }, 100.0)
	if not v.is_open() or v.prompt != "E   STEP BACK":
		return "the close view didn't open"
	v.key(KEY_W)
	if not v.is_open():
		return "walking closed the view"
	v.key(KEY_E)
	if v.is_open():
		return "E didn't close the view"
	v.open({ "draw": RafterMap.draw, "plan": l.data.rafter_map, "prompt": "E   STEP BACK" }, 100.0)
	v.watch(true, 100.0)
	v.watch(true, 90.0)
	return "" if not v.is_open() else "a blow didn't close the view"


func test_the_rafter_marks_each_lamp_in_order_where_it_stands() -> String:
	var p: Dictionary = b.quest.lantern.rafter_map
	var lamps: Array = b.quest.lantern.lamps
	var m := RafterMap.marks(p, VIEW)
	if m.size() != lamps.size() or m.size() != 7:
		return "%d marks for %d lamps" % [m.size(), lamps.size()]
	var bd := RafterMap.board(VIEW)
	var scale := (RafterMap.to_board(p, VIEW, Vector2(1, 0)) - RafterMap.to_board(p, VIEW, Vector2.ZERO)).x
	for i in m.size():
		if int(m[i].notches) != i + 1:
			return "lamp %d has %d notches" % [i + 1, m[i].notches]
		if not bd.grow(-bd.size.y * 0.04).has_point(m[i].at):
			return "lamp %d's mark is off the board" % (i + 1)
		for j in range(i + 1, m.size()):
			var on_board := (m[i].at as Vector2).distance_to(m[j].at)
			var on_map := Lantern._flat(lamps[i], lamps[j]) * scale
			if absf(on_board - on_map) > 0.5:
				return "lamps %d and %d are %.0f px apart on the rafter, %.0f on the map" % [i + 1, j + 1, on_board, on_map]
	if (p.houses as Array).size() < 4 or (p.wells as Array).is_empty() or (p.shore as PackedVector2Array).size() < 10 or p.hook == Vector2.INF:
		return "the rafter misses a landmark: %d houses, %d wells, %d shore points" % [p.houses.size(), p.wells.size(), p.shore.size()]
	return ""

