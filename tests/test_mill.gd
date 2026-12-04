extends RefCounted
## The Weir Mill's quest (2026-12-03): the sluice, the stone (the shovel), the log (the bow), the belt; the power
## to the organ and the sealed door.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _mill() -> Mill:
	return Mill.new().setup(b.quest, null, null, false)


func test_its_places() -> String:
	var q: Dictionary = b.quest.get("mill", {})
	if q.is_empty():
		return "no mill"
	var l := b.layout
	for p: Vector3 in [q.stone.at, q.engine]:
		if l.area_at(p.x, p.z) != "M":
			return "%s not in the mill" % p
	if l.area_at(q.sluice.at.x, q.sluice.at.z) != "W" or q.pond.is_empty() or l.area_at(q.pond.at.x, q.pond.at.z) != "W":
		return "the floodgate (%s) or its pond not in the floodgate house" % q.sluice.at
	if l.area_at(q.key.at.x, q.key.at.z) != "U":
		return "the key's not under the church"
	# through the bars: from the passage side, in reach, and clear to stand
	var kp := Vector3(q.key.at.x, 0, q.key.at.z + 0.9)
	if Quests._to_rect(q.key.rect, kp) >= Mill.REACH or not b.full_grid().is_clear(kp.x, kp.z, 0.3):
		return "the key's out of reach from %s" % kp
	var g := b.full_grid()
	# each can be reached from somewhere clear within reach of it
	for r: Array in [q.sluice.rect, q.stone.rect, q.engine_rect]:
		var ok := false
		for dx in range(-6, 7):
			for dz in range(-6, 7):
				var p := Vector3((float(r[0]) + float(r[2])) / 2.0 + dx * 0.25, 0, (float(r[1]) + float(r[3])) / 2.0 + dz * 0.25)
				if Quests._to_rect(r, p) < Mill.REACH and g.is_clear(p.x, p.z, 0.3):
					ok = true
		if not ok:
			return "nowhere to stand at %s" % [r]
	return ""


func test_runs_only_with_all_four() -> String:
	var m := _mill()
	var q := m.data
	var at_sluice := Vector3((float(q.sluice.rect[0]) + float(q.sluice.rect[2])) / 2.0, 0, (float(q.sluice.rect[1]) + float(q.sluice.rect[3])) / 2.0)
	var n0 := m.near(at_sluice)
	(n0.use as Callable).call()
	if m.sluice_open or bool(n0.ok):
		m.free()
		return "opened without the key: %s" % n0
	var kat: Vector3 = q.key.at
	(m.near(Vector3(kat.x, 0, kat.z + 0.9)).use as Callable).call()
	(m.near(at_sluice).use as Callable).call()
	m.update(5.0)
	if not m.sluice_open or m.turning() or m.spin != 0.0:
		m.free()
		return "sluice alone: open %s turning %s" % [m.sluice_open, m.turning()]
	var at_hatch := Vector3((float(q.hatch.rect[0]) + float(q.hatch.rect[2])) / 2.0, 0, (float(q.hatch.rect[1]) + float(q.hatch.rect[3])) / 2.0)
	# the stone: not by hand
	var at_stone := Vector3(float(q.stone.rect[2]) + 0.2, 0, q.stone.at.z)
	var n := m.near(at_stone)
	if bool(n.get("ok", true)):
		m.free()
		return "the stone by hand: %s" % n
	(n.use as Callable).call()
	if m.stone_out:
		m.free()
		return "prised out bare handed"
	m.has_shovel = func() -> bool: return true
	(m.near(at_stone).use as Callable).call()
	# the log: an arrow through it
	var a: Vector3 = q.log.a
	var lb: Vector3 = q.log.b
	var mid := (a + lb) / 2.0
	if m.shot(mid + Vector3(3, 0, 3), mid + Vector3(2, 0, 2)):
		m.free()
		return "an arrow wide of it broke it"
	if not m.shot(mid + Vector3(0.5, 0, 0.5), mid - Vector3(0.5, 0, 0.5)):
		m.free()
		return "an arrow through it missed"
	if m.turning():
		m.free()
		return "turning without the hatch up"
	(m.near(at_hatch).use as Callable).call()
	if not m.turning() or m.powered():
		m.free()
		return "turning %s powered %s without the belt" % [m.turning(), m.powered()]
	var e := Vector3(q.engine.x + 1.0, 0, q.engine.z)
	(m.near(e).use as Callable).call()
	for i in 60:
		m.update(1.0 / 6.0)
	var ok := m.powered() and m.spin > 0.0 and m.events.any(func(ev: Dictionary) -> bool: return ev.kind == "powered")
	m.free()
	return "" if ok else "not powered"


func test_organ_starved_without_it() -> String:
	var o := Odditron.new().setup(b.quest, null)
	o.fitted = true
	o.state = "charging"
	o.powered = false
	for i in 600:
		o.crank(1.0 / 60.0, true)
	var starved := o.charge <= Odditron.STARVED + 0.001 and o.state == "charging" and o.events.any(func(ev: Dictionary) -> bool: return ev.kind == "starved")
	o.powered = true
	for i in 600:
		o.crank(1.0 / 60.0, true)
	var full := o.state != "charging"
	o.free()
	return "" if starved and full else "starved %s, full %s (charge %.2f)" % [starved, full, o.charge]


func test_door_barred_when_powered() -> String:
	var lf := Lift.new().setup(b.quest, null, true)
	var at: Vector3 = lf.data.door.at + Vector3(1.0, 0, 0)
	lf.powered = true
	var n := lf.near(at)
	(n.use as Callable).call()
	var ok := String(n.prompt).contains("BARRED") and lf.events.any(func(ev: Dictionary) -> bool: return ev.kind == "barred")
	lf.free()
	return "" if ok else "door: %s" % n


## Straining against it, the log shudders where it's jammed (it jumped to the world's origin: user, 2026-12-03,
## "the wheel is catching on something still" with no log to be seen).
func test_log_stays_on_the_wheel_while_it_strains() -> String:
	var m := Mill.new().setup(b.quest, null, null, true)
	m.has_key = true
	m.open_sluice()
	m.open_hatch()
	var mid: Vector3 = ((m.data.log.a as Vector3) + (m.data.log.b as Vector3)) / 2.0
	var worst := 0.0
	for i in 600:
		m.update(1.0 / 60.0)
		worst = maxf(worst, m.log_n.position.distance_to(mid))
	m.free()
	return "" if worst < 0.5 else "the log strayed %.1f m off the wheel" % worst


## The floodgate (2026-12-03): opened, the pond behind it drains, and only then can the handle in its mud be
## reached (Odditron.handle_reachable).
func test_pond_drains_and_shows_the_handle() -> String:
	var m := Mill.new().setup(b.quest, null, null, false)
	var od := Odditron.new().setup(b.quest, null)
	od.handle_reachable = m.drained
	var h: Dictionary = b.quest.odditron.handle
	var stand := Vector3(float(h.rect[0]) - 0.5, 0, (float(h.rect[1]) + float(h.rect[3])) / 2.0)
	var out := ""
	if not b.full_grid().is_clear(stand.x, stand.z, 0.3):
		out = "nowhere to stand by the handle: %s" % stand
	elif not od.near(stand, "bow", {}).is_empty():
		out = "reachable under the water"
	else:
		m.has_key = true
		m.open_sluice()
		for i in 60 * 10:
			m.update(1.0 / 60.0)
		if not m.drained():
			out = "not drained"
		elif String(od.near(stand, "bow", {}).get("prompt", "")) != "TAKE THE IRON HANDLE":
			out = "can't take it once drained: %s" % od.near(stand, "bow", {})
	m.free()
	od.free()
	return out


## The floodgate house is walked into from the orchard (an open doorway, no gate), and its far side over the
## footbridge.
func test_floodgate_house_reached_on_foot() -> String:
	var g := b.full_grid()
	var nav := Nav.new(g, g.bounds)
	var w: Vector3 = b.quest.mill.sluice.at
	nav.update(w.x - 0.6, w.z)
	var bo: Vector2 = MapLayout._v2(b.layout.buildings.W.at)
	for p: Vector2 in [Vector2(-22.0, -4.0), bo + Vector2(2.0, 2.0)]:   # the orchard outside; the house's north side
		if nav.dist_at(p.x, p.y) >= Nav.FAR:
			return "can't walk from the floodgate to %s" % p
	return ""


## The log up on the wheel can be shot from the ground (2026-12-04: "no way to hit the log"): a ray onto it from
## above (the camera's) finds it, and an arrow from the bow at chest height loosed at that point, falling as
## arrows do, breaks it free.
func test_the_log_can_be_shot_from_the_ground() -> String:
	var m := _mill()
	var a: Vector3 = m.data.log.a
	var c: Vector3 = (a + (m.data.log.b as Vector3)) / 2.0
	var cam_from := c + Vector3(20, 25, 20)
	var on := m.log_under(cam_from, cam_from + (c - cam_from) * 3.0)
	if on == Vector3.INF:
		m.free()
		return "the cursor on the log doesn't find it"
	var origin := Vector3(c.x - 7.0, 1.4, c.z + 1.0)
	var v := Player.lead(origin, on, 0.0, 40.0, 40.0) * 40.0
	var p := origin
	var hit := false
	for i in 120:
		var p1 := p + v / 60.0
		v.y -= Arrows.GRAVITY / 60.0
		if m.shot(p, p1):
			hit = true
			break
		p = p1
	m.free()
	return "" if hit else "an arrow loosed at the log from the ground missed it"


## The floodgate never starts the power (user, 2026-12-04: it "turns on the power and also gives you the crank -
## not ideal"): the hatch's lever does nothing on a dry race, and with all else done the floodgate alone
## doesn't turn the wheel; the lever does.
func test_the_floodgate_never_powers_it() -> String:
	var m := _mill()
	var h: Dictionary = m.data.hatch
	var at := Vector3((float(h.rect[0]) + float(h.rect[2])) / 2.0, 0, (float(h.rect[1]) + float(h.rect[3])) / 2.0)
	var out := ""
	var n := m.near(at)
	if bool(n.get("ok", true)):
		out = "the lever works on a dry race: %s" % n
	else:
		(n.use as Callable).call()
		m.stone_out = true
		m.log_out = true
		m.belted = true
		m.has_key = true
		m.open_sluice()
		if m.hatch_open or m.turning() or m.powered():
			out = "the floodgate powered it (hatch %s)" % m.hatch_open
		else:
			(m.near(at).use as Callable).call()
			if not m.powered():
				out = "the lever didn't power it"
	var stand := false
	for dx in range(-6, 7):
		for dz in range(-6, 7):
			var p := at + Vector3(dx * 0.2, 0, dz * 0.2)
			stand = stand or (Quests._to_rect(h.rect, p) < Mill.REACH and b.full_grid().is_clear(p.x, p.z, 0.3))
	if out == "" and not stand:
		out = "nowhere to stand at the lever: %s" % at
	m.free()
	return out


## The floodgate house's back door (2026-12-04): barred, lifted only from inside, and only once the lake shore's
## been reached the long way (it mustn't be a way round the paid doors).
func test_the_back_door_is_only_a_short_cut() -> String:
	var gs := Gates.new().setup(b.gates, b.full_grid(), false)
	var qs := Quests.new().setup(b.quest, gs, null, null)
	var g: Dictionary = {}
	for x: Dictionary in gs.list:
		if int(x.id) == 9:
			g = x
	var out := ""
	if g.is_empty():
		out = "no back door"
	else:
		var c: Dictionary = g.collider
		var mx := (float(c.min[0]) + float(c.max[0])) / 2.0
		var inside := Vector3(mx, 0, float(c.max[1]) + 0.5)
		var outside := Vector3(mx, 0, float(c.min[1]) - 0.5)
		if String(qs.near(outside).get("prompt", "")) != "BARRED FROM INSIDE":
			out = "from outside: %s" % qs.near(outside)
		elif String(qs.near(inside).get("prompt", "")) == "LIFT THE BAR":
			out = "lifts before the shore's reached"
		else:
			for x: Dictionary in gs.list:
				if int(x.id) == 8:
					gs.open(x)
			var n := qs.near(inside)
			if String(n.get("prompt", "")) != "LIFT THE BAR":
				out = "won't lift once reached: %s" % n
			else:
				(n.use as Callable).call()
				if not g.open:
					out = "didn't open"
	qs.free()
	gs.free()
	return out
