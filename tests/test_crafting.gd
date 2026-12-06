extends RefCounted
## The millwright's bench and the belt lantern; Saint Lucy's Eyes; the journals below and at the organ.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func test_bench_and_parts_where_the_lore_puts_them() -> String:
	var c: Dictionary = b.quest.get("crafting", {})
	if c.is_empty():
		return "no bench"
	var l := b.layout
	var at: Vector3 = c.at
	if l.area_at(at.x, at.z) != "M":
		return "bench in %s" % l.area_at(at.x, at.z)
	var want := { "lamp": "G", "glass": "I", "oil": "L" }
	for id: String in want:
		var p: Vector3 = c.parts[id].at
		if p.y < 0.1 and not b.full_grid().is_clear(p.x, p.z, 0.15):   # on the floor: not inside anything
			return "%s at %s is in something" % [id, p]
		if l.area_at(p.x, p.z) != want[id]:
			return "%s in %s" % [id, l.area_at(p.x, p.z)]
	return ""


func test_bench_makes_the_lantern_from_both_parts() -> String:
	var cr := Crafting.new().setup(b.quest, null)
	var bench: Array = cr.data.bench
	var at_bench := Vector3(float(bench[0]) - 0.5, 0, (float(bench[1]) + float(bench[3])) / 2.0)
	var n := cr.near(at_bench)
	if n.is_empty() or bool(n.ok):
		cr.free()
		return "bench ready with nothing: %s" % [n]
	(n.use as Callable).call()
	if cr.events.is_empty() or String(cr.events[-1].kind) != "wanting" or (cr.events[-1].missing as Array).size() != 3:
		cr.free()
		return "no wanting: %s" % [cr.events]
	for id: String in ["lamp", "glass", "oil"]:
		var p: Vector3 = cr.data.parts[id].at
		var t := cr.near(p)
		if not String(t.get("prompt", "")).begins_with("TAKE"):
			cr.free()
			return "at the %s: %s" % [id, t]
		(t.use as Callable).call()
	n = cr.near(at_bench)
	if not bool(n.ok):
		cr.free()
		return "can't make it with both"
	(n.use as Callable).call()
	var ok := cr.built.has("lantern") and String(cr.events[-1].kind) == "built"
	cr.free()
	return "" if ok else "not made"


func test_lantern_on_his_belt() -> String:
	var ln := Crafting.belt_lantern()
	var lit := ln.get_node_or_null("Light") is OmniLight3D
	ln.free()
	return "" if lit else "no light"


func test_night_vision_buff() -> String:
	if not Buffs.LIST.has("lucy") or Glyphs.lines("lucy").is_empty():
		return "no Saint Lucy's Eyes"
	return ""


func test_journals_by_the_organ_and_the_priest() -> String:
	var lines := {}
	for j: Dictionary in b.quest.get("journals", []):
		lines[String(j.line)] = j
	for id: String in ["journal_organ", "journal_priest"]:
		if not lines.has(id) or not Dialogue.LINES.has(id):
			return "no %s" % id
	var p: Vector2 = lines.journal_priest.at
	if b.layout.area_at(p.x, p.y) != "U":
		return "the priest's journal's not below"
	var h: Vector3 = b.quest.odditron.handle.at
	if Vector2(h.x, h.z).distance_to(p) < 2.0:
		return "the journal's on top of the handle"
	return ""


func test_one_torch_left_below() -> String:
	var n := 0
	for l: Dictionary in b._late_lights:
		if String(l.get("area", "")) == "U" and not l.get("votive", false):   # (the brothers' candles before the door aren't torches)
			n += 1
	return "" if n == 1 else "%d torches lit below" % n


func test_register_in_the_lift_house() -> String:
	for j: Dictionary in b.quest.get("journals", []):
		if j.line == "register_cells":
			var p: Vector2 = j.at
			var r: Array = j.rect
			if b.layout.area_at(p.x, p.y) != "K":
				return "register in %s" % b.layout.area_at(p.x, p.y)
			var hole: Array = b.quest.lift.rect
			if Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]).grow(1.0).intersects(Rect2(hole[0], hole[1], hole[2] - hole[0], hole[3] - hole[1])):
				return "register by the shaft"
			# somewhere to stand to read it (its south side, where the stool is, or beside it)
			for s: Vector2 in [Vector2(p.x, r[3] + 0.5), Vector2(r[0] - 0.5, p.y), Vector2(r[2] + 0.5, p.y)]:
				if b.full_grid().is_clear(s.x, s.y, 0.3):
					return ""
			return "nowhere to stand at the register"
	return "no register"


func test_handle_hidden_out_in_the_world() -> String:
	var h: Dictionary = b.quest.odditron.handle
	var at: Vector3 = h.at
	if b.layout.area_at(at.x, at.z) != "W" or not bool(h.get("pond", false)):
		return "the handle's not in the floodgate house's pond: %s" % at
	for s: Vector3 in [at + Vector3(0, 0, 0.9), at + Vector3(0, 0, -0.9), at + Vector3(-0.9, 0, 0)]:
		if b.full_grid().is_clear(s.x, s.z, 0.3) and Quests._to_rect(h.rect, s) < Odditron.REACH:
			return ""
	return "nowhere to stand and reach it"


func test_power_line_from_the_mill_to_the_lift() -> String:
	var p: Dictionary = b.quest.get("power", {})
	if p.is_empty():
		return "no power line"
	var e: Vector3 = p.engine
	if b.layout.area_at(e.x, e.z) != "M":
		return "the engine's not in the mill"
	# the pipes: one to the organ's foot in the chapel, one into the lake, a thin one down
	var names: Array = (p.pipes as Array).map(func(l: Dictionary) -> String: return String(l.name))
	if names != ["organ", "lake", "below"]:
		return "pipes: %s" % [names]
	var end: Vector3 = (p.pipes[0].pts as Array).back()
	if b.layout.area_at(end.x, end.z) != "C":
		return "the main pipe ends at %s, not in the chapel" % end
	var lake_end: Vector3 = (p.pipes[1].pts as Array).back()
	return "" if lake_end.y < -0.5 else "the lake pipe ends out of the water: %s" % lake_end
