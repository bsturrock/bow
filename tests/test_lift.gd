extends RefCounted
## The lift down to the Undercroft (2026-12-03): broken till its parts are found, the ride, the switch half way.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _lift() -> Lift:
	return Lift.new().setup(b.quest, null, true)


func test_broken_at_the_start() -> String:
	var lf := Lift.new().setup(b.quest, null)
	var ok := not lf.fixed() and String(lf.near(lf.data.top).get("prompt", "")) == "THE LIFT IS BROKEN"
	lf.free()
	return "" if ok else "works at the start"


func test_the_gaoler_has_the_cog() -> String:
	var q: Dictionary = b.quest.lift
	if q.parts.keys() != ["cog"] or String(q.parts.cog.get("held", "")) != "gaoler":
		return "parts: %s" % q.parts
	if not q.has("gaoler") or b.layout.area_at((q.gaoler.beat as Vector2).x, (q.gaoler.beat as Vector2).y) == "":
		return "no beat"
	var lf := _lift()
	var ok: bool = lf.held() and lf.parts.cog == "held" and lf.near(Vector3.ZERO).is_empty()
	lf.drop("cog", Vector3(40, 0, -30))
	ok = ok and not lf.held() and String(lf.near(Vector3(40, 0, -30)).get("prompt", "")) == "TAKE THE IRON COG"
	lf.free()
	return "" if ok else "not held, or not dropped"


func test_its_places() -> String:
	var q: Dictionary = b.quest.get("lift", {})
	if q.is_empty():
		return "no lift"
	var l := b.layout
	var top: Vector3 = q.top
	var bottom: Vector3 = q.bottom
	if l.area_at(top.x, top.z) != "K" or l.area_at(bottom.x, bottom.z) != "U":
		return "top in %s, bottom in %s" % [l.area_at(top.x, top.z), l.area_at(bottom.x, bottom.z)]
	for id: String in q.parts:
		var p: Vector3 = q.parts[id].at
		if l.area_at(p.x, p.z) == "" or not b.full_grid().is_clear(p.x, p.z + 0.9, 0.35):
			return "%s at %s can't be reached" % [id, p]
	return ""


func test_broken_till_both_parts_fitted() -> String:
	var lf := _lift()
	lf.drop("cog", Vector3(40, 0, -30))   # (off the gaoler)
	var top: Vector3 = lf.data.top
	if lf.near(top).get("ok", true) or lf.fixed():
		return "rides unmended: %s" % lf.near(top)
	var w: Array = lf.data.winch
	var at_winch := Vector3(float(w[0]) - 0.4, 0, (float(w[1]) + float(w[3])) / 2.0)
	for id: String in lf.parts:
		var p: Vector3 = lf.data.parts[id].at
		var n := lf.near(p)
		if not String(n.get("prompt", "")).begins_with("TAKE"):
			return "at the %s: %s" % [id, n]
		(n.use as Callable).call()
		if id == lf.parts.keys()[0] and lf.parts.size() > 1:
			(lf.near(at_winch).use as Callable).call()   # fit the first alone
			if lf.fixed():
				lf.free()
				return "mended with one part"
	(lf.near(at_winch).use as Callable).call()
	var ok := lf.fixed() and String(lf.near(top).get("prompt", "")) == "LOWER THE LIFT"
	lf.free()
	return "" if ok else "not mended"


func test_ride_down_and_the_switch() -> String:
	var lf := _lift()
	lf.mend()
	lf.grid = b.full_grid()
	lf.ride()
	var prev := lf.at()
	var swapped := 0
	var worst := 0.0
	var at_switch := []
	while lf.riding():
		var f := lf.frame()
		lf.update(1.0 / 60.0)
		var p := lf.at()
		if lf.frame() != f:
			swapped += 1
			# the platform and what's drawn round it are the same either side of the switch: the same height
			# under the cut, the same floor
			at_switch = [prev.y, p.y, lf.cut() - p.y, lf.floor_cut() - p.y]
		else:
			worst = maxf(worst, absf(p.y - prev.y))
		prev = p
	var hole := not lf.grid.is_clear(lf.data.top.x, lf.data.top.z, 0.3)
	var ok := swapped == 1 and lf.level == "down" and lf.at().is_equal_approx(lf.data.bottom) and worst < 0.1 and hole
	if not ok:
		lf.free()
		return "swaps %d, level %s at %s, worst step %.2f, hole %s" % [swapped, lf.level, lf.at(), worst, hole]
	# the switch: the same depth along the shaft, the platform 10 m apart in height (one frame's travel apart)
	var depth := lf.depth()
	if absf((at_switch[1] - at_switch[0]) - depth) > 0.2 or absf(float(at_switch[3]) - (float(lf.data.ceiling) - at_switch[1])) > 0.2:
		lf.free()
		return "at the switch: %s" % [at_switch]
	# back up: the hole's closed again
	lf.ride()
	while lf.riding():
		lf.update(1.0 / 60.0)
	var clear := lf.grid.is_clear(lf.data.top.x, lf.data.top.z, 0.3)
	var lv := lf.level
	lf.free()
	return "" if lv == "up" and clear else "back: %s, clear %s" % [lv, clear]


func test_cut_sweeps_down_and_off_at_rest() -> String:
	var lf := _lift()
	lf.mend()
	if lf.cut() < 1000.0 or lf.floor_cut() > -1000.0 or lf.under() != 0.0:
		lf.free()
		return "cut at rest: %.1f / %.1f" % [lf.cut(), lf.floor_cut()]
	lf.ride()
	var last := INF
	var gone_at := -1.0
	while lf.riding() and lf.frame() == "up":
		lf.update(1.0 / 60.0)
		if lf.frame() != "up":
			break   # the switch: below, the cut rides the other end's frame
		var c := lf.cut()
		if c > last + 0.001:
			lf.free()
			return "the cut went back up on the way down"
		last = c
		if gone_at < 0.0 and c < 0.0:
			gone_at = lf.d()
	var u := lf.under()
	lf.free()
	# everything above ground gone by LEAVE m down, the light underground
	return "" if gone_at > 0.0 and gone_at <= Lift.LEAVE + 0.1 and u == 1.0 else "ground gone at %.2f m, under %.2f" % [gone_at, u]


func test_rider_cant_be_hurt() -> String:
	var p := Player.new()
	p.riding = true
	var hp := p.hp
	p.hurt(50.0)
	p.riding = false
	return "" if p.hp == hp else "hurt riding"


func test_sealed_door() -> String:
	var lf := _lift()
	var d: Dictionary = lf.data.get("door", {})
	if d.is_empty():
		lf.free()
		return "no door"
	var at: Vector3 = d.at + Vector3(1.0, 0, 0)
	var n := lf.near(at)
	var l := b.layout
	lf.free()
	if l.area_at(at.x, at.z) != "U":
		return "the door's not in the Undercroft"
	return "" if not n.is_empty() and not bool(n.ok) and String(n.prompt).contains("POWER") else "door: %s" % n


## The gaoler's hand bell (2026-12-04): it hangs on the gibbet's post (Crafting's part), and the lift house's
## hook takes it only carried; hung, it rings once a round; and rung, the gaoler walks the next round for sure.
func test_the_gaolers_hand_bell() -> String:
	var hb := HandBell.new().setup(b.quest, null)
	var c := Crafting.new().setup(b.quest, null)
	var out := ""
	if not c.parts.has("bell") or hb.hook == Vector3.INF:
		out = "no bell (%s) or hook (%s)" % [c.parts.keys(), hb.hook]
	var at := hb.hook + Vector3(0, 0, 0.6)
	at.y = 0.0
	if out == "" and not b.full_grid().is_clear(at.x, at.z, 0.3):
		out = "nowhere to stand at the hook"
	if out == "" and not hb.near(at, false, 3).is_empty():
		out = "the empty hook does something"
	if out == "":
		var n := hb.near(at, true, 3)
		if String(n.get("prompt", "")) != "HANG THE GAOLER'S HAND BELL":
			out = "carried, no hanging: %s" % n
		else:
			(n.use as Callable).call()
	if out == "":
		(hb.near(at, false, 3).use as Callable).call()
		if hb.rung_round != 3 or bool(hb.near(at, false, 3).get("ok", true)):
			out = "rang %d, again: %s" % [hb.rung_round, hb.near(at, false, 3)]
	if out == "":
		var h := Horde.new()
		h.roll = func() -> float: return 0.99
		h.gaoler_called = true
		h.start_wave(4)
		if not h.gaoler_walks:
			out = "called, and he doesn't walk"
		h.start_wave(5)
		if out == "" and h.gaoler_walks:
			out = "still called the round after"
		h.free()
	hb.free()
	c.free()
	return out
