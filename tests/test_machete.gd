extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 30.0

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _quest() -> Array:
	var cr := Crafting.new().setup(b.quest, null)
	var m := Machete.new().setup(b.quest, cr, null, false)
	return [cr, m]


func _free(pair: Array) -> void:
	for n: Node in pair:
		n.free()


func _stand(r: Array, reach: float) -> Vector3:
	var g := b.full_grid()
	var c := Vector3((float(r[0]) + float(r[2])) / 2.0, 0, (float(r[1]) + float(r[3])) / 2.0)
	var best := Vector3.INF
	for dx in range(-12, 13):
		for dz in range(-12, 13):
			var p := c + Vector3(dx * 0.2, 0, dz * 0.2)
			if Quests._to_rect(r, p) < reach - 0.1 and g.is_clear(p.x, p.z, 0.3) and (best == Vector3.INF or p.distance_to(c) < best.distance_to(c)):
				best = p
	return best


func _ticks(m: Machete, secs: float, held: bool) -> void:
	for i in roundi(secs / DT):
		m.update(DT, held)


func test_its_places() -> String:
	var q: Dictionary = b.quest.get("machete", {})
	if q.is_empty():
		return "no machete quest"
	var l := b.layout
	var sm: Array = b.quest.smithy.rect
	var in_smithy := func(p: Vector3) -> bool: return p.x > float(sm[0]) and p.x < float(sm[2]) and p.z > float(sm[1]) and p.z < float(sm[3])
	var hang: Vector3 = q.hang
	if not in_smithy.call(hang) or Quests._to_rect(q.forge, hang) > 0.05 or hang.y < 2.2:
		return "the pattern hangs at %s, not high over the hearth" % hang
	var parts: Dictionary = b.quest.crafting.parts
	if Quests._to_rect(q.forge, parts.pattern.at) > 0.0 or absf(float(parts.pattern.at.y) - 0.9) > 0.01:
		return "the pattern falls to %s, not onto the hearth" % parts.pattern.at
	var seep: Array = q.seep
	var c := Vector3((float(seep[0]) + float(seep[2])) / 2.0, 0, (float(seep[1]) + float(seep[3])) / 2.0)
	if l.tile_at(c.x, c.z) != MapLayout.BOG:
		return "the seep at %s is not in the bog" % c
	if l.area_at(parts.antler.at.x, parts.antler.at.z) != "S":
		return "the antler is in %s, not the camp" % l.area_at(parts.antler.at.x, parts.antler.at.z)
	if not in_smithy.call(Vector3(float(q.bellows[0]), 0, float(q.bellows[1]))) or not in_smithy.call(Vector3(float(q.bellows[2]), 0, float(q.bellows[3]))):
		return "the bellows are out of the smithy"
	var bench: Array = b.quest.crafting.bench
	var lay: Vector3 = q.lay
	if not (lay.x > float(bench[0]) and lay.x < float(bench[2]) and lay.z > float(bench[1]) and lay.z < float(bench[3])):
		return "a weapon laid at %s is off the bench" % lay
	for r: Array in [seep, q.forge, q.bellows, q.anvil, parts.antler.rect, parts.pattern.rect, parts.blade.rect]:
		if _stand(r, Machete.REACH) == Vector3.INF:
			return "nowhere to stand within reach of %s" % [r]
	return ""


func test_the_pattern_comes_down_only_to_an_arrow_through_its_cord() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var at_lip := _stand(cr.data.parts.pattern.rect, Crafting.REACH)
	if String(cr.near(at_lip).get("prompt", "")) == "TAKE THE SMITH'S PATTERN":
		_free(pair)
		return "the hung pattern is offered from the floor"
	var a: Vector3 = m.data.cord[0]
	var lo: Vector3 = m.data.cord[1]
	var mid := (a + lo) / 2.0
	if m.shot(mid + Vector3(3, 0, 1), mid + Vector3(2, 0, 1)):
		_free(pair)
		return "an arrow wide of the cord cut it"
	if m.strike_under(mid + Vector3(5, 3, 5), mid - Vector3(5, 3, 5)).distance_to(mid) > 0.05:
		_free(pair)
		return "the aim doesn't settle on the cord"
	if not m.shot(mid + Vector3(0.6, -0.1, 0), mid - Vector3(0.6, -0.1, 0)):
		_free(pair)
		return "an arrow through the cord missed"
	var falling := String(cr.parts.pattern) == Machete.FALLING
	_ticks(m, Machete.FALL_T + 0.1, false)
	var n := cr.near(at_lip)
	if not falling or String(n.get("prompt", "")) != "TAKE THE SMITH'S PATTERN":
		_free(pair)
		return "fell %s, then offered %s" % [falling, n]
	(n.use as Callable).call()
	var ok: bool = cr.parts.pattern == Items.CARRIED and not m.shot(mid + Vector3(0.6, 0, 0), mid - Vector3(0.6, 0, 0))
	_free(pair)
	return "" if ok else "not carried, or cut twice"


func test_the_seep_wants_the_shovel() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var at := _stand(m.data.seep, Machete.REACH)
	var n := m.near(at)
	(n.use as Callable).call()
	if String(n.get("prompt", "")) != "TRY THE RED MUD" or cr.parts.iron != Machete.IN_SEEP or not m.events.any(func(e: Dictionary) -> bool: return e.kind == "mired"):
		_free(pair)
		return "bare handed: %s, the iron %s" % [n, cr.parts.iron]
	cr.parts.shovel = Items.CARRIED
	n = m.near(at)
	(n.use as Callable).call()
	var ok: bool = String(n.get("prompt", "")) == "DIG IN THE RED MUD" and cr.parts.iron == Items.CARRIED and m.near(at).is_empty()
	var listed := Items.carried(cr.parts).has("iron")
	_free(pair)
	return "" if ok and listed else "with the shovel: %s, the iron %s" % [n, cr.parts.iron]


func test_the_iron_goes_in_at_the_forge_and_not_at_the_workbench() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var wb := Workbench.new().setup(b.quest)
	var front: Vector2 = b.quest.smithy.bench_front
	var at_bench := Vector3(front.x, 0, front.y)
	var at_forge := _stand(m.data.forge, Machete.REACH)
	cr.parts.iron = Items.CARRIED
	var here := m.near(at_bench)
	var there := m.near(at_forge)
	_free(pair)
	if not wb.near(at_bench):
		return "the workbench is out of reach from in front of it"
	if not here.is_empty():
		return "at the workbench the quest offers %s" % here
	if at_forge == Vector3.INF or wb.near(at_forge):
		return "before the forge at %s he is at the workbench" % at_forge
	return "" if String(there.get("prompt", "")) == "PUT THE BOG IRON IN THE FORGE" else "before the forge: %s" % there


func test_the_smithy_offers_nothing_through_its_wall() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var behind := func(r: Array) -> Vector3: return Vector3((float(r[0]) + float(r[2])) / 2.0, 0, float(b.quest.smithy.rect[1]) - 0.45)
	cr.parts.iron = Items.CARRIED
	var iron := m.near(behind.call(m.data.forge))
	m.put_in()
	var bellows := m.near(behind.call(m.data.bellows))
	_free(pair)
	return "" if iron.is_empty() and bellows.is_empty() else "from the lane behind the smithy: %s / %s" % [iron, bellows]


func test_the_forge_smelts_only_under_the_bellows() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var at_hearth := _stand(m.data.forge, Machete.REACH)
	var at_bellows := _stand(m.data.bellows, Machete.REACH)
	if not m.near(at_hearth).is_empty() or not m.near(at_bellows).is_empty():
		_free(pair)
		return "the cold forge offers %s / %s" % [m.near(at_hearth), m.near(at_bellows)]
	cr.parts.iron = Items.CARRIED
	var n := m.near(at_hearth)
	if String(n.get("prompt", "")) != "PUT THE BOG IRON IN THE FORGE":
		_free(pair)
		return "carrying the iron at the hearth: %s" % n
	(n.use as Callable).call()
	var hold := m.near(at_bellows)
	if not bool(hold.get("hold", false)) or not String(hold.prompt).contains("WORK THE BELLOWS"):
		_free(pair)
		return "the bellows offer %s" % hold
	_ticks(m, 8.0, false)
	if m.forge != Machete.SMELTING or m.melt > 0.0:
		_free(pair)
		return "smelted with nobody at the bellows"
	_ticks(m, 1.5, true)
	var warm := m.heat
	_ticks(m, 1.0, false)
	if m.heat >= warm:
		_free(pair)
		return "the heat held when let go"
	_ticks(m, 12.0, true)
	var ok: bool = m.forge == Machete.BLOOM and m.events.any(func(e: Dictionary) -> bool: return e.kind == "bloom") and m.near(at_bellows).is_empty()
	_free(pair)
	return "" if ok else "no bloom: forge %s, melt %.2f, heat %.2f" % [m.forge, m.melt, m.heat]


func test_the_bloom_hammered_is_a_blade_once_it_cools() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var at_anvil := _stand(m.data.anvil, Machete.REACH)
	if not m.near(at_anvil).is_empty():
		_free(pair)
		return "the anvil offers before the bloom"
	m.forge = Machete.BLOOM
	var n := m.near(at_anvil)
	if String(n.get("prompt", "")) != "HAMMER THE BLOOM" or not n.has("hammer"):
		_free(pair)
		return "at the anvil with the bloom: %s" % n
	(n.use as Callable).call()
	if String(cr.near(at_anvil).get("prompt", "")) == "TAKE THE BLADE":
		_free(pair)
		return "offered while still glowing"
	_ticks(m, Machete.COOL_T + 0.2, false)
	n = cr.near(at_anvil)
	if String(n.get("prompt", "")) != "TAKE THE BLADE":
		_free(pair)
		return "cooled, the anvil offers %s" % n
	(n.use as Callable).call()
	var ok: bool = cr.parts.blade == Items.CARRIED and m.forge == Machete.SPENT and m.near(at_anvil).is_empty()
	_free(pair)
	return "" if ok else "the blade %s" % cr.parts.blade


func test_the_bench_makes_the_machete_from_the_three_parts_it_was_given() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	var at_bench := _stand(cr.data.bench, Crafting.REACH)
	var n := cr.near(at_bench)
	(n.use as Callable).call()
	var want: Dictionary = cr.events[-1] if not cr.events.is_empty() else {}
	if String(n.get("prompt", "")) != "WORK AT THE BENCH" or not bool(n.get("idle", false)) or String(want.get("id", "")) != "lantern":
		_free(pair)
		return "carrying nothing: %s, %s" % [n, want]
	var at_antler := _stand(cr.data.parts.antler.rect, Crafting.REACH)
	var t := cr.near(at_antler)
	if String(t.get("prompt", "")) != "TAKE THE STAG ANTLER":
		_free(pair)
		return "at the skull: %s" % t
	(t.use as Callable).call()
	m.give(["pattern"])
	n = cr.near(at_bench)
	(n.use as Callable).call()
	want = cr.events[-1]
	if String(n.get("prompt", "")) != "WORK AT THE BENCH" or String(want.get("id", "")) != "machete" or (want.missing as Array) != ["blade"]:
		_free(pair)
		return "two of three: %s, %s" % [n, want]
	m.give(["blade"])
	n = cr.near(at_bench)
	if String(n.get("prompt", "")) != "MAKE THE MACHETE" or n.has("idle"):
		_free(pair)
		return "all three: %s" % n
	(n.use as Callable).call()
	var made := cr.built.has("machete") and not cr.built.has("lantern") and String(cr.events[-1].id) == "machete"
	var spent := ["pattern", "blade", "antler"].all(func(id: String) -> bool: return cr.parts[id] == "used")
	_free(pair)
	return "" if made and spent else "made %s, spent %s" % [made, spent]


func test_a_ready_lantern_outranks_a_half_carried_machete() -> String:
	var pair := _quest()
	var cr: Crafting = pair[0]
	var m: Machete = pair[1]
	for id: String in ["lamp", "glass", "oil"]:
		cr.parts[id] = Items.CARRIED
	m.give(["pattern", "antler"])
	var n := cr.near(_stand(cr.data.bench, Crafting.REACH))
	_free(pair)
	return "" if String(n.get("prompt", "")) == "MAKE THE BELT LANTERN" else "offered %s" % n
