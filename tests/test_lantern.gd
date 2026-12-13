extends RefCounted

const NIGHT := { "night": true }
const DAY := { "night": false }
const ABOVE := 0.0
const BELOW := 200.0
const ATTIC := 400.0
const LAMPS := [Vector3(60, 0, 0), Vector3(70, 0, 0), Vector3(80, 0, 0)]


static func _spot(x: float, z: float) -> Dictionary:
	var at := Vector3(x, 0, z)
	return { "at": at, "rect": [x - 0.3, z - 0.3, x + 0.3, z + 0.3], "land": at + Vector3(0.6, 0, 0) }


static func village() -> Dictionary:
	return { "lantern": {
		"hook": _spot(0, ABOVE), "board": _spot(10, ABOVE), "capstan": _spot(12, ABOVE), "well": _spot(20, ABOVE),
		"stand": _spot(30, ABOVE), "hatch_above": _spot(40, ABOVE), "ladder": _spot(50, ABOVE),
		"rope_below": _spot(0, BELOW), "lantern": _spot(5, BELOW), "pool": _spot(10, BELOW), "chest": _spot(20, BELOW), "hatch_below": _spot(40, BELOW),
		"attic_hatch": _spot(0, ATTIC),
		"lamps": LAMPS,
		"water": [_spot(90, ABOVE), _spot(10, BELOW).merged({ "place": "below" })],
		"sights": [{ "cue": "lantern_reeve", "at": Vector3(100, 0, 0), "reach": 5.5 }],
	} }


static func _wpos(l: Lantern, id: String) -> Vector3:
	return l.data[id].at


static func _prompt(l: Lantern, at: Vector3, ctx := {}) -> String:
	return String(l.near(at, ctx).get("prompt", ""))


static func _press(l: Lantern, at: Vector3, ctx := {}) -> String:
	var o := l.near(at, ctx)
	if o.has("use"):
		(o.use as Callable).call()
	return String(o.get("prompt", ""))


static func _kinds(l: Lantern) -> Array:
	var out: Array = l.events.map(func(e: Dictionary) -> String: return String(e.kind))
	l.events.clear()
	return out


func _fresh() -> Lantern:
	return Lantern.new().setup(village())


func test_the_whole_quest_from_the_hook_to_the_morning_after() -> String:
	var l := _fresh()
	var steps := [
		["hook", {}, "TRY THE HOOK"], ["board", {}, "READ THE BOARD"], ["capstan", {}, "TAKE THE ROPE"], ["well", {}, "LOWER THE ROPE"],
		["well", {}, "CLIMB DOWN"], ["lantern", {}, "TAKE THE LANTERN"], ["pool", {}, "DIP THE LANTERN"], ["chest", {}, "TAKE THE CHEST"], ["rope_below", {}, "CLIMB UP"],
		["stand", {}, "PUT THE CHEST BACK"],
	]
	for s: Array in steps:
		var said := _press(l, _wpos(l, String(s[0])), s[1])
		if said != String(s[2]):
			return "at the %s E said '%s', wanted '%s'" % [s[0], said, s[2]]
	if not l.lit() or l.chest != "returned" or l.place != "above":
		return "after the chest went back: lit %s, chest %s, place %s" % [l.lit(), l.chest, l.place]
	for p: Vector3 in LAMPS:
		if _press(l, p + Vector3(0.5, 0, 0), NIGHT) != "TOUCH THE LAMP":
			return "lamp at %s offered no touch" % p
	if l.round != LAMPS.size():
		return "the round reached %d of %d" % [l.round, LAMPS.size()]
	l.events.clear()
	if _press(l, _wpos(l, "hook")) != "HANG THE LANTERN" or _kinds(l) != ["hung"]:
		return "the hook didn't take the lantern"
	if l.feast != "on" or not l.near(_wpos(l, "hook")).is_empty():
		return "the hook offers something to press on Feast Night"
	if String(l.near(_wpos(l, "well")).get("prompt", "")) != "CLIMB DOWN":
		return "the well's rope isn't free to climb on Feast Night"
	l.update(Lantern.BREATH + 0.1, _wpos(l, "hook"))
	if _kinds(l) != ["feast_breath"]:
		return "no single breath at %.0f s" % Lantern.BREATH
	l.update(Lantern.FEAST, _wpos(l, "hook"))
	if _kinds(l) != ["feast_end"] or not l.done() or l.lamp != "hung":
		return "Feast Night never ended: feast %s, lamp %s" % [l.feast, l.lamp]
	if _press(l, _wpos(l, "hook")) != "TAKE THE LANTERN" or not l.lit():
		return "the morning after, the hook doesn't give the lantern"
	l.update(Lantern.BURN * 3.0, LAMPS[0])
	if not l.lit() or _prompt(l, Vector3(90, 0, 0)) != "":
		return "after the quest it should burn without water, and never be dipped"
	if _press(l, _wpos(l, "hook")) != "HANG THE LANTERN" or l.lamp != "hung" or l.feast != "done":
		return "the morning after, the hook doesn't take it back"
	return ""


func test_each_refusal_changes_nothing_but_says_so() -> String:
	var l := _fresh()
	if _press(l, _wpos(l, "well")) != "TRY THE WELL" or l.rope != "capstan" or _kinds(l) != ["well_dry"]:
		return "the well without a rope"
	if _press(l, _wpos(l, "hatch_above")) != "TRY THE HATCH" or l.place != "above" or _kinds(l) != ["hatch_barred"]:
		return "the bolted hatch from above"
	l.skip_to("lantern in hand")
	l.place = "above"
	l.events.clear()
	if _press(l, LAMPS[0], DAY) != "TOUCH THE LAMP" or l.round != 0 or _kinds(l) != ["day"]:
		return "a lamp by day should only say so"
	if _prompt(l, LAMPS[0], DAY) != "TOUCH THE LAMP":
		return "the prompt should stay by day"
	_press(l, LAMPS[0], NIGHT)
	_press(l, LAMPS[2], NIGHT)
	if l.round != 0 or _kinds(l) != ["lamp_caught", "round_lost"]:
		return "a lamp out of order should put the round out: round %d" % l.round
	if _press(l, _wpos(l, "hook")) != "HANG THE LANTERN" or l.lamp != "carried" or l.feast != "none" or _kinds(l) != ["hang_refused"]:
		return "the hook too early should keep the lantern in hand"
	if _prompt(l, _wpos(l, "stand")) != "":
		return "the stand offers something without the chest"
	return ""


func test_the_hatch_opens_from_below_and_then_goes_both_ways() -> String:
	var l := _fresh()
	l.skip_to("lantern in hand")
	l.place = "below"
	if _press(l, _wpos(l, "hatch_below")) != "CLIMB UP" or l.place != "above" or l.hatch != "open":
		return "up through the hatch from the tunnel"
	var e: Dictionary = l.events.back()
	if e.kind != "climbed" or e.at != l.data.hatch_above.land:
		return "the climb lands him at %s" % [e.get("at")]
	if _press(l, _wpos(l, "hatch_above")) != "CLIMB DOWN" or l.place != "below":
		return "the open hatch from above"
	return ""


func test_the_ladder_is_there_only_in_the_light() -> String:
	var l := _fresh()
	if _prompt(l, _wpos(l, "ladder")) != "":
		return "a ladder in the dark"
	l.skip_to("lantern in hand")
	l.place = "above"
	if _press(l, _wpos(l, "ladder")) != "CLIMB THE LADDER" or l.place != "attic":
		return "up the ladder in the light"
	l.update(Lantern.BURN, _wpos(l, "attic_hatch"))
	if _press(l, _wpos(l, "attic_hatch")) != "CLIMB DOWN" or l.place != "above":
		return "the attic's hatch must let him down, lit or not"
	return ""


func test_the_light_burns_out_and_water_relights_it() -> String:
	var l := _fresh()
	l.skip_to("lantern in hand")
	l.place = "below"
	l.events.clear()
	var at := _wpos(l, "chest")
	l.update(Lantern.BURN - Lantern.EBB / 2.0, at)
	if not l.lit() or not is_equal_approx(l.ebb(), 0.5):
		return "half the last 15 s left: lit %s, ebb %.2f" % [l.lit(), l.ebb()]
	l.update(Lantern.EBB, at)
	if l.lit() or _kinds(l) != ["died"] or l.lamp != "carried":
		return "the light should die and stay in hand"
	if _prompt(l, at) != "":
		return "the chest offered in the dark"
	if _press(l, _wpos(l, "rope_below") + Vector3(10, 0, 0)) != "DIP THE LANTERN" or not is_equal_approx(l.fuel, Lantern.BURN):
		return "the cistern's water should relight it"
	l.update(Lantern.BURN, at)
	if _press(l, at + Vector3(0, 0, 3), { "wet": true }) != "DIP THE LANTERN" or not l.lit():
		return "standing in water should relight it"
	return ""


func test_the_lantern_comes_up_dark_and_only_the_pool_wakes_it() -> String:
	var l := _fresh()
	l.skip_to("rope tied")
	l.place = "below"
	if _prompt(l, _wpos(l, "pool")) != "":
		return "the pool offers '%s' with no lantern to dip" % _prompt(l, _wpos(l, "pool"))
	_press(l, _wpos(l, "lantern"))
	if l.lit() or l.fuel != 0.0 or l.light != "pool":
		return "off its stone: lit %s, fuel %.0f, the light in the %s" % [l.lit(), l.fuel, l.light]
	if _prompt(l, _wpos(l, "chest"), { "wet": true }) != "":
		return "other water offers '%s' before the pool has given up its light" % _prompt(l, _wpos(l, "chest"), { "wet": true })
	l.events.clear()
	if _press(l, _wpos(l, "pool")) != "DIP THE LANTERN" or _kinds(l) != ["woken"] or not l.lit() or not is_equal_approx(l.fuel, Lantern.BURN):
		return "the first dip: lit %s, fuel %.0f" % [l.lit(), l.fuel]
	if l.light != "lantern":
		return "the light is still in the %s" % l.light
	if _press(l, _wpos(l, "pool")) != "DIP THE LANTERN" or _kinds(l) != ["dipped"]:
		return "after the first dip the pool isn't water like any other"
	l.update(Lantern.BURN, _wpos(l, "pool"))
	return "" if l.light == "lantern" and not l.well_glows(true) else "the light went back to the pool when the lantern died"


func test_rain_holds_the_flame_outdoors_only() -> String:
	var l := _fresh()
	l.skip_to("lantern in hand")
	l.update(30.0, Vector3.ZERO, { "rain": true, "outdoors": true })
	if not is_equal_approx(l.fuel, Lantern.BURN):
		return "rain outdoors burned it to %.0f" % l.fuel
	l.update(30.0, Vector3.ZERO, { "rain": true, "outdoors": false })
	if not is_equal_approx(l.fuel, Lantern.BURN - 30.0):
		return "under a roof it should burn: %.0f" % l.fuel
	return ""


func test_the_round_dies_with_the_light_and_with_a_dip() -> String:
	var l := _fresh()
	l.skip_to("lantern in hand")
	l.place = "above"
	_press(l, LAMPS[0], NIGHT)
	_press(l, LAMPS[1], NIGHT)
	l.update(100.0, LAMPS[1], { "rain": true, "outdoors": true })
	if l.round != 2:
		return "rain outdoors put the round out"
	l.events.clear()
	l.update(Lantern.BURN, LAMPS[1], NIGHT)
	if l.round != 0 or _kinds(l) != ["died", "round_lost"]:
		return "the round should die with the light"
	_press(l, _wpos(l, "stand") + Vector3(60, 0, 0))
	_press(l, LAMPS[0], NIGHT)
	l.events.clear()
	if _press(l, _wpos(l, "stand") + Vector3(60, 0, 0)) != "DIP THE LANTERN" or l.round != 0 or _kinds(l) != ["dipped", "round_lost"]:
		return "a dip should drown the round"
	return ""


func test_drawing_the_bow_puts_the_lantern_out_and_the_blade_brings_it_back_dark() -> String:
	var l := _fresh()
	l.skip_to("lantern in hand")
	l.place = "above"
	_press(l, LAMPS[0], NIGHT)
	l.events.clear()
	l.hold(true)
	if not l.events.is_empty() or not l.lit():
		return "keeping the blade drawn did something: %s" % [l.events]
	l.hold(false)
	if l.lamp != "stowed" or l.fuel != 0.0 or l.lit() or l.round != 0 or _kinds(l) != ["put_out", "round_lost"]:
		return "the bow drawn: lamp %s, fuel %.0f, round %d" % [l.lamp, l.fuel, l.round]
	if _prompt(l, Vector3(90, 0, 0)) != "" or _prompt(l, _wpos(l, "hook")) != "":
		return "with the bow drawn the water offers '%s' and the hook '%s'" % [_prompt(l, Vector3(90, 0, 0)), _prompt(l, _wpos(l, "hook"))]
	l.hold(true)
	if l.lamp != "carried" or l.lit() or _kinds(l) != ["drawn"]:
		return "the blade drawn again: lamp %s, lit %s" % [l.lamp, l.lit()]
	l.hold(false)
	if _kinds(l) != ["stowed"]:
		return "a dark lantern put away is heard going out"
	l.hold(true)
	return "" if _press(l, Vector3(90, 0, 0)) == "DIP THE LANTERN" and l.lit() else "water doesn't relight it"


func test_after_the_quest_it_comes_back_burning_and_hangs_with_either_weapon_drawn() -> String:
	var l := _fresh()
	l.skip_to("the morning after")
	_press(l, _wpos(l, "hook"))
	l.hold(false)
	if l.lit():
		return "it burns on his belt"
	l.hold(true)
	if not l.lit():
		return "the blade drawn after the quest, the lantern is dark"
	for drawn: bool in [true, false]:
		l.hold(drawn)
		if _press(l, _wpos(l, "hook")) != "HANG THE LANTERN" or l.lamp != "hung":
			return "with the %s drawn it won't hang" % ("blade" if drawn else "bow")
		_press(l, _wpos(l, "hook"))
	return ""


func test_carrying_the_chest_is_no_sprint() -> String:
	var l := _fresh()
	l.skip_to("chest in hand")
	if not l.no_sprint():
		return "the chest carried and he can sprint"
	l.skip_to("chest returned")
	return "" if not l.no_sprint() else "the chest set down and he still can't sprint"


func test_the_well_glows_at_night_until_the_light_is_in_the_lantern() -> String:
	var l := _fresh()
	var by := _wpos(l, "well") + Vector3(3, 0, 0)
	l.update(0.1, by, DAY)
	if l.well_glows(false) or not l.events.is_empty():
		return "the well glows by day"
	l.update(0.1, _wpos(l, "well") + Vector3(6, 0, 0), NIGHT)
	if not l.events.is_empty():
		return "the glow sighted from 6 m"
	l.update(0.1, by, NIGHT)
	if not l.well_glows(true) or l.events != [{ "kind": "seen", "line": "lantern_well_glow" }]:
		return "the glow not sighted at night within 4 m: %s" % [l.events]
	l.skip_to("rope tied")
	l.take_lantern()
	if not l.well_glows(true):
		return "the glow went with the dark lantern, but its light is still in the pool"
	l.dip()
	return "" if not l.well_glows(true) else "the well still glows with the light in the lantern"


func test_climb_down_only_where_the_level_below_exists() -> String:
	var v := village()
	(v.lantern as Dictionary).erase("rope_below")
	var l := Lantern.new().setup(v)
	l.skip_to("rope tied")
	return "" if _prompt(l, _wpos(l, "well")) == "" else "CLIMB DOWN offered with nowhere to go"


func test_each_line_is_said_once() -> String:
	var l := _fresh()
	var b := Barks.new(Dialogue.new())
	var heard := {}
	var lines := ["lantern_hook", "lantern_board", "lantern_well_dry", "lantern_rope", "lantern_found", "lantern_woken", "lantern_dry", "lantern_chest",
		"lantern_day", "lantern_gutter", "lantern_reeve", "lantern_hung", "lantern_morning", "lantern_well_glow"]
	var said := func() -> void:
		for e: Dictionary in l.events:
			b.heard("lantern", e)
		l.events.clear()
		for i in 40:
			b.update(0.5)
			var now := b.dialogue.line
			if now != "":
				heard[now] = int(heard.get(now, 0)) + 1
				b.dialogue.stop()
	for k in 2:
		_press(l, _wpos(l, "hook"))
		_press(l, _wpos(l, "board"))
		_press(l, _wpos(l, "well"))
		l.update(0.1, _wpos(l, "well") + Vector3(1, 0, 0), NIGHT)
		said.call()
	_press(l, _wpos(l, "capstan"))
	_press(l, _wpos(l, "well"))
	_press(l, _wpos(l, "well"))
	_press(l, _wpos(l, "lantern"))
	_press(l, _wpos(l, "pool"))
	_press(l, _wpos(l, "chest"))
	said.call()
	for k in 2:
		l.update(Lantern.BURN, _wpos(l, "chest"))
		_press(l, _wpos(l, "chest") + Vector3(-10, 0, 0))
		said.call()
	_press(l, _wpos(l, "rope_below"))
	for k in 2:
		_press(l, LAMPS[0], DAY)
		_press(l, _wpos(l, "hook"))
		l.update(0.1, Vector3(101, 0, 0))
		said.call()
	_press(l, _wpos(l, "stand"))
	for p: Vector3 in LAMPS:
		_press(l, p, NIGHT)
	_press(l, _wpos(l, "hook"))
	l.update(Lantern.FEAST, _wpos(l, "hook"))
	said.call()
	b.dialogue.free()
	for id: String in lines:
		if int(heard.get(id, 0)) != 1:
			return "%s said %d times" % [id, int(heard.get(id, 0))]
	return ""


func test_every_fact_stays_in_its_set() -> String:
	var l := _fresh()
	for stage: String in Lantern.STAGES:
		l.skip_to(stage)
		for fact: String in Lantern.FACTS:
			if not (Lantern.FACTS[fact] as Array).has(l.get(fact)):
				return "at '%s' %s is '%s'" % [stage, fact, l.get(fact)]
	return "" if l.done() else "skipping to the morning after didn't finish the quest"


func test_a_round_well_answers_only_about_a_metre_from_its_stone() -> String:
	var v := village()
	v.lantern.well = { "at": Vector3(20, 1, 0), "r": 1.15 }
	var l := Lantern.new().setup(v)
	var diagonal := Vector3(1, 0, 1).normalized()
	if _prompt(l, Vector3(20, 0, 0) + diagonal * (1.15 + 0.8)) != "TRY THE WELL":
		return "no prompt 0.8 m from the stone"
	return "" if _prompt(l, Vector3(20, 0, 0) + diagonal * (1.15 + 1.3)) == "" else "a prompt 1.3 m from the stone, on the diagonal"


func test_the_chest_can_go_back_on_its_table_but_not_once_it_is_home() -> String:
	var l := _fresh()
	l.skip_to("chest in hand")
	l.place = "below"
	l.update(Lantern.BURN, _wpos(l, "chest"))
	l.events.clear()
	if _press(l, _wpos(l, "chest")) != "PUT THE CHEST BACK" or l.chest != "strongroom" or l.no_sprint() or _kinds(l) != ["chest_set"]:
		return "the chest doesn't go back on its table in the dark: chest %s" % l.chest
	if _prompt(l, _wpos(l, "chest")) != "":
		return "the chest offered for taking in the dark"
	_press(l, _wpos(l, "rope_below") + Vector3(10, 0, 0))
	if _press(l, _wpos(l, "chest")) != "TAKE THE CHEST" or l.chest != "carried":
		return "relit, the chest won't come off the table again"
	l.place = "above"
	_press(l, _wpos(l, "stand"))
	l.place = "below"
	if l.chest != "returned" or _prompt(l, _wpos(l, "chest")) != "":
		return "once home in the hostel the strongroom's table offers something: chest %s" % l.chest
	return ""
