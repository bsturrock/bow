extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0
const SQUARE := Vector3(4, 0, 24)
const FAR_CORNER := Vector3(-60, 0, -70)

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


static func _ready_light() -> DrownedLight:
	var d := DrownedLight.new()
	d.receive()
	_pass(d, float(DrownedLight.LASTS.coming) + 0.1)
	d.events.clear()
	return d


static func _pass(d: DrownedLight, secs: float) -> void:
	for i in ceili(secs / DT):
		d.update(DT)


static func _kinds(d: DrownedLight) -> Array:
	var out: Array = d.events.map(func(e: Dictionary) -> String: return String(e.kind))
	d.events.clear()
	return out


func _after_the_quest() -> EraWorld:
	var era := EraWorld.new().setup(b.full_grid(), {}, b.era_colliders)
	era.finish()
	return era


static func _play(d: DrownedLight, era: EraWorld, at: Vector3, secs: float) -> void:
	for i in ceili(secs / DT):
		d.update(DT)
		era.everywhere = d.shows_past()
		era.drawn = d.shows_past()
		era.lit = d.shows_past()
		era.reach = d.radius(era.farthest(Vector2(at.x, at.z)))
		era.update(DT, at)


func test_it_comes_once_then_goes_round_open_and_gathering() -> String:
	var d := DrownedLight.new()
	d.kindle(false)
	if d.state != "none" or not d.events.is_empty():
		return "before he has it F does something: %s" % d.state
	d.receive()
	d.kindle(false)
	_pass(d, float(DrownedLight.LASTS.coming) + 0.1)
	d.receive()
	if _kinds(d) != ["coming", "ready"] or not d.his():
		return "it didn't come to him once: %s" % d.state
	for turn in 2:
		d.kindle(false)
		_pass(d, float(DrownedLight.LASTS.kindling) + 0.05)
		if not d.shows_past():
			return "kindled, the past doesn't open: %s" % d.state
		_pass(d, float(DrownedLight.LASTS.open) - 0.2)
		if d.state != "open":
			return "it lasted less than %.0f s" % DrownedLight.LASTS.open
		_pass(d, 0.3 + float(DrownedLight.LASTS.closing))
		if d.shows_past():
			return "it never closed: %s" % d.state
		_pass(d, float(DrownedLight.LASTS.gathering) - 0.2)
		if d.state != "gathering":
			return "it was his again too soon"
		_pass(d, 0.4)
		if _kinds(d) != ["kindling", "open", "closing", "gathering", "ready"]:
			return "turn %d went wrong and ended %s" % [turn, d.state]
	return ""


func test_a_refusal_says_so_and_costs_nothing() -> String:
	var d := _ready_light()
	d.kindle(true)
	if d.state != "ready" or _kinds(d) != ["refused"]:
		return "smothered it went %s" % d.state
	d.kindle(false)
	_pass(d, float(DrownedLight.LASTS.kindling) + float(DrownedLight.LASTS.open) + float(DrownedLight.LASTS.closing) + 10.0)
	d.events.clear()
	var gathered := d.t
	d.kindle(false)
	if d.state != "gathering" or d.t != gathered or _kinds(d) != ["refused"]:
		return "asked while it gathers it went %s, %.1f s in" % [d.state, d.t]
	return ""


func test_asked_again_while_it_is_open_nothing_changes() -> String:
	var d := _ready_light()
	d.kindle(false)
	_pass(d, 10.0)
	var was := d.t
	d.events.clear()
	for smothered: bool in [false, true]:
		d.kindle(smothered)
	return "" if d.state == "open" and d.t == was and d.events.is_empty() else "it went %s at %.1f s" % [d.state, d.t]


func test_the_past_reaches_every_corner_from_anywhere_and_leaves_none() -> String:
	for at: Vector3 in [SQUARE, FAR_CORNER]:
		var era := _after_the_quest()
		var d := _ready_light()
		d.kindle(false)
		_play(d, era, at, float(DrownedLight.LASTS.kindling) + DT)
		var last := era.radius
		var gain := 0.0
		for i in ceili(DrownedLight.RUSH_T / DT):
			_play(d, era, at, DT)
			if era.radius < last - 1e-3:
				return "from %s the rush falls back at %.1f m" % [at, last]
			if era.radius < 60.0:
				if era.radius - last < gain - 0.02:
					return "from %s the rush slows at %.1f m" % [at, era.radius]
				gain = era.radius - last
			last = era.radius
		for c: Dictionary in era._cols:
			if EraWorld._stands(c) != (Era.shown(c.era, true).x > 0.5):
				return "from %s the %s at %s is still the present's" % [at, c.source.get("kind", "thing"), c.rect]
		for corner: Vector2 in [era.grid.bounds.position, era.grid.bounds.end]:
			if not era.lit_at(corner):
				return "from %s the past doesn't reach the corner %s" % [at, corner]
		_play(d, era, at, float(DrownedLight.LASTS.open) + float(DrownedLight.LASTS.closing))
		if era.strength > 0.0 or era.radius > 0.0:
			return "from %s it leaves %.2f m of the past" % [at, era.radius]
		for c: Dictionary in era._cols:
			if EraWorld._stands(c) != (Era.shown(c.era, true).y > 0.5):
				return "from %s the %s at %s never came back" % [at, c.source.get("kind", "thing"), c.rect]
	return ""


func test_the_deads_nav_goes_back_with_the_map_and_returns_with_it() -> String:
	var era := _after_the_quest()
	var nav := Nav.new(era.grid, era.grid.bounds, 1.0, era.ground_of_the_dead)
	var patrol := Nav.new(era.grid, era.grid.bounds, 2.0, era.ground_of_the_dead)
	nav.mirror = patrol
	era.on_present_change = nav.rebuild_rect
	var kept: Array = [nav.blocked.duplicate(), nav.edges.duplicate(), patrol.blocked.duplicate()]
	var d := _ready_light()
	d.kindle(false)
	var worst := 0
	for i in ceili((float(DrownedLight.LASTS.kindling) + DrownedLight.RUSH_T + 0.5) / DT):
		var from := Time.get_ticks_usec()
		_play(d, era, SQUARE, DT)
		worst = maxi(worst, Time.get_ticks_usec() - from)
	var t := Time.get_ticks_usec()
	nav.update(SQUARE.x, SQUARE.z)
	print("the rush's worst frame %.2f ms, the dead's paths filled again in %.2f ms" % [worst / 1000.0, (Time.get_ticks_usec() - t) / 1000.0])
	var past := Nav.new(era.grid, era.grid.bounds)
	if nav.blocked == kept[0]:
		return "with the past everywhere the dead still walk by the present's walls"
	if nav.blocked != past.blocked or nav.edges != past.edges:
		return "the dead's map of the past isn't the past"
	_play(d, era, SQUARE, float(DrownedLight.LASTS.open) + float(DrownedLight.LASTS.closing))
	if nav.blocked != kept[0] or nav.edges != kept[1] or patrol.blocked != kept[2]:
		return "the present is back and the dead still walk by the past's walls"
	return ""


func test_cut_short_the_deads_nav_is_the_presents() -> String:
	var era := _after_the_quest()
	var nav := Nav.new(era.grid, era.grid.bounds, 1.0, era.ground_of_the_dead)
	era.on_present_change = nav.rebuild_rect
	var kept := nav.blocked.duplicate()
	var d := _ready_light()
	d.kindle(false)
	_play(d, era, SQUARE, 5.0)
	era.everywhere = false
	return "" if nav.blocked == kept else "the dead kept the past's walls when the past let go of them"


func test_what_comes_back_on_top_of_him_puts_him_beside_it() -> String:
	var era := _after_the_quest()
	var returning: Array = era._cols.filter(func(c: Dictionary) -> bool:
		return Era.shown(c.era, true) == Vector2(0, 1) and c.rect.size.x > 0.3 and c.rect.size.y > 0.3)
	if returning.is_empty():
		return "nothing stands only in the present after the quest"
	for c: Dictionary in returning:
		var mid: Vector2 = c.rect.get_center()
		var at := Vector3(mid.x, 0, mid.y)
		var d := _ready_light()
		d.kindle(false)
		_play(d, era, at, 5.0)
		if EraWorld._stands(c):
			return "the %s at %s stands in the past" % [c.source.kind, mid]
		_play(d, era, at, float(DrownedLight.LASTS.open) + 2.0)
		var out := era.unstuck(at, Player.RADIUS)
		if not era.grid.is_clear(out.x, out.z, Player.RADIUS):
			return "the %s at %s came back with him in it" % [c.source.kind, mid]
	return ""


func test_the_attics_ladder_and_the_pasts_sights_answer_to_it() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("the morning after")
	l.events.clear()
	var at: Vector3 = l.data.ladder.at
	if l.near(at, {}).get("prompt", "") == "CLIMB THE LADDER":
		return "in the present the ladder is there to climb"
	var opened := { "opened": true, "past": func(_p: Vector2) -> bool: return true }
	var o := l.near(at, opened)
	if o.get("prompt", "") != "CLIMB THE LADDER":
		return "in the light's past the ladder can't be climbed"
	(o.use as Callable).call()
	if l.place != "attic" or l.near(l.data.attic_hatch.at, {}).get("prompt", "") != "CLIMB DOWN":
		return "the past closed on him in the attic and there's no way down"
	l.place = "above"
	l.seen.clear()
	l.events.clear()
	var seen: Dictionary = (l.data.sights as Array).filter(func(s: Dictionary) -> bool: return String(s.get("place", "above")) == "above" and not s.has("rect"))[0]
	l.update(DT, seen.at, {})
	if not l.events.is_empty():
		return "in the present he sees what the past holds"
	l.update(DT, seen.at, opened)
	return "" if l.events.size() == 1 and l.events[0].line == seen.cue else "in the light's past he doesn't see %s" % seen.cue


func test_it_gutters_at_the_end_and_fills_as_it_gathers() -> String:
	var d := _ready_light()
	if d.fill() != 1.0 or d.ebb() != 0.0:
		return "ready it is %.2f full and %.2f gone" % [d.fill(), d.ebb()]
	d.kindle(false)
	_pass(d, float(DrownedLight.LASTS.kindling) + 15.0)
	if absf(d.fill() - 0.5) > 0.02 or d.ebb() != 0.0:
		return "half way it is %.2f full and %.2f gone" % [d.fill(), d.ebb()]
	_pass(d, 13.0)
	if absf(d.ebb() - 0.5) > 0.03:
		return "two seconds from the end it is %.2f gone" % d.ebb()
	_pass(d, 3.2)
	if d.state != "gathering" or d.fill() > 0.02:
		return "spent, it is %s and %.2f full" % [d.state, d.fill()]
	_pass(d, 45.0)
	return "" if absf(d.fill() - 0.5) < 0.02 else "half gathered it is %.2f full" % d.fill()
