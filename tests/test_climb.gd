extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0

var spots: Dictionary


func setup() -> void:
	spots = MapBuilder.build(MapLayout.load_file(PATH)).quest.lantern


func _run(c: Climb, from: String, to: String, hunter: Vector3) -> Dictionary:
	var out := { "kinds": [], "swap_t": -1.0, "landed_t": -1.0, "darkest": 0.0, "dark_at_swap": 0.0, "lowest": INF, "sound": "", "path": [] }
	if not c.go(from, to, hunter):
		return out
	var t := 0.0
	for i in 2000:
		c.update(DT)
		t += DT
		out.darkest = maxf(out.darkest, c.dark())
		if c.busy():
			out.lowest = minf(out.lowest, c.pose().y)
			(out.path as Array).append(c.pose())
		for e: Dictionary in c.events:
			(out.kinds as Array).append(e.kind)
			match String(e.kind):
				"start":
					out.sound = e.sound
				"swap":
					out.swap_t = t
					out.swap_at = e.at
					out.dark_at_swap = c.dark()
				"landed":
					out.landed_t = t
					out.landed_at = e.at
		c.events.clear()
		if not c.busy():
			break
	return out


func test_every_climb_runs_both_ways_from_its_data() -> String:
	if (spots.climbs as Array).size() != 3:
		return "climbs in the data: %s" % [spots.climbs]
	for l: Dictionary in spots.climbs:
		for dir: Array in [[l.ends[0], l.ends[1]], [l.ends[1], l.ends[0]]]:
			var from: String = dir[0]
			var to: String = dir[1]
			var c := Climb.new().setup(spots)
			var hunter: Vector3 = spots[from].land
			var r := _run(c, from, to, hunter)
			c.free()
			if r.kinds != ["start", "swap", "landed"]:
				return "%s to %s: events %s" % [from, to, r.kinds]
			if String(r.sound) != String(l.sound):
				return "%s to %s plays %s, the data says %s" % [from, to, r.sound, l.sound]
			if absf(float(r.landed_t) - float(l.t)) > 2.0 * DT:
				return "%s to %s took %.2f s, the data says %.2f" % [from, to, r.landed_t, l.t]
			if (r.landed_at as Vector3).distance_to(spots[to].land) > 0.01:
				return "%s to %s landed at %s, not on the %s's land" % [from, to, r.landed_at, to]
			if (r.swap_at as Vector3).distance_to(spots[to].way[0]) > 0.1 or float(r.dark_at_swap) < 0.95:
				return "%s to %s: the swap to %s is not in the dark (%.2f)" % [from, to, r.swap_at, r.dark_at_swap]
			if ((r.path as Array)[0] as Vector3).distance_to(Vector3(hunter.x, 0, hunter.z)) > 0.2:
				return "%s to %s jumped from where he stood" % [from, to]
			if from in ["well", "hatch_above", "attic_hatch"] and float(r.lowest) > -0.5:
				return "%s to %s never goes down into the hole" % [from, to]
	return ""


func test_a_climb_with_no_link_or_while_climbing_does_nothing() -> String:
	var c := Climb.new().setup(spots)
	var err := ""
	if c.go("well", "hatch_below", Vector3.ZERO) or c.busy():
		err = "a climb started between ends no link joins"
	elif not c.go("well", "rope_below", spots.well.land):
		err = "the rope climb didn't start"
	elif c.go("hatch_below", "hatch_above", spots.hatch_below.land):
		err = "a second climb started mid-climb"
	c.free()
	return err


func test_he_cannot_be_hurt_while_he_climbs() -> String:
	var p := Player.new()
	var hp := p.hp
	p.riding = true
	p.hurt(50.0)
	return "" if is_equal_approx(p.hp, hp) else "hurt mid-climb: hp %.0f of %.0f" % [p.hp, hp]
