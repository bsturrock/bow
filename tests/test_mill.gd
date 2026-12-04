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
	for p: Vector3 in [q.sluice.at, q.stone.at, q.engine]:
		if l.area_at(p.x, p.z) != "M":
			return "%s not in the mill" % p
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
	var mid: Vector3 = ((m.data.log.a as Vector3) + (m.data.log.b as Vector3)) / 2.0
	var worst := 0.0
	for i in 600:
		m.update(1.0 / 60.0)
		worst = maxf(worst, m.log_n.position.distance_to(mid))
	m.free()
	return "" if worst < 0.5 else "the log strayed %.1f m off the wheel" % worst
