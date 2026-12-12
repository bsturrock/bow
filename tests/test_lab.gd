extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 30.0

var b: MapBuilder
var looks: Array = []
var defs: Array = []
var clips: ZombieClips


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for l: Node in looks:
		if is_instance_valid(l):
			l.free()


func _world() -> Array:
	var grid := WorldGrid.new(b.colliders.duplicate())
	grid.bounds = b.layout.bounds()
	var gates := Gates.new()
	gates.setup(b.gates, grid, false)
	return [grid, gates]


func _lab(gates: Gates) -> Lab:
	var lab := Lab.new().setup(b.quest, gates, null, null)
	(Engine.get_main_loop() as SceneTree).root.add_child(lab)
	return lab


static func _walk(grid: WorldGrid, a: Vector2, b_: Vector2, far := 30.0) -> bool:
	var step := 0.25
	var seen := { Vector2i(roundi(a.x / step), roundi(a.y / step)): true }
	var todo: Array = [a]
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		if p.distance_to(b_) < 0.35:
			return true
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var key := Vector2i(roundi(q.x / step), roundi(q.y / step))
			if seen.has(key) or q.distance_to(b_) > far or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[key] = true
			todo.append(q)
	return false


func test_the_lab_lies_beyond_the_sealed_door() -> String:
	var lab: Dictionary = b.quest.get("lab", {})
	if lab.is_empty() or not b.layout.buildings.has("X"):
		return "no laboratory"
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var ante := Vector2(19.0, 146.0)
	var inside := Vector2(10.0, 146.0)
	if b.layout.area_at(ante.x, ante.y) != "U" or b.layout.area_at(inside.x, inside.y) != "X":
		return "the antechamber '%s', the lab '%s'" % [b.layout.area_at(ante.x, ante.y), b.layout.area_at(inside.x, inside.y)]
	var err := ""
	if _walk(grid, ante, inside):
		err = "walked into the lab with the door shut"
	else:
		for g: Dictionary in gates.list:
			if int(g.id) == MapBuilder.LAB_DOOR:
				gates.open(g)
		if not _walk(grid, ante, inside):
			err = "can't walk into the lab with the door open"
	gates.free()
	return err


func test_underground_out_of_sight() -> String:
	var r: Rect2 = b.layout.buildings["X"].rect
	var off: Vector2 = MapLayout._v2(b.layout.data.lift.under)
	var up := r.get_center() - off
	if b.layout.area_at(up.x, up.y) in ["U", "D", "H", "P"]:
		return "the lab's under another underground room"
	for k: String in ["U", "D", "H", "P"]:
		if (b.layout.buildings[k].rect as Rect2).grow(-0.01).intersects(r.grow(-0.01)):
			return "the lab overlaps %s" % k
	return ""


func test_the_door_opens_only_with_the_lock_and_the_power() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	var at: Vector3 = lab.data.door_at + Vector3(1.2, 0, 0)
	var err := ""
	for c: Array in [[false, false], [true, false], [false, true]]:
		lab.solved = c[0]
		lab.powered = c[1]
		if not lab.near(at).is_empty():
			err = "the door offered with solved %s, powered %s" % c
	lab.solved = true
	lab.powered = true
	var q := lab.near(at)
	if err == "" and String(q.get("prompt", "")) != "OPEN THE DOOR":
		err = "the door: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
		var open := gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.LAB_DOOR and g.open)
		if lab.state != "open" or open.is_empty():
			err = "not opened (%s)" % lab.state
	lab.free()
	gates.free()
	return err


func test_his_things_can_be_reached() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var items: Dictionary = b.quest.lab.items
	var homes := { "stout": "D", "key": "A", "ring": "X" }
	for id: String in ["stout", "key", "ring"]:
		if not items.has(id):
			return "no %s" % id
		var r: Array = items[id].rect
		var at: Vector3 = items[id].at
		if b.layout.area_at(at.x, at.z) != homes[id]:
			return "the %s lies in '%s'" % [id, b.layout.area_at(at.x, at.z)]
		var found := false
		for k in 48:
			var a := TAU * k / 48.0
			for d: float in [0.5, 0.8, 1.1]:
				var p := Vector3(at.x + cos(a) * (d + 0.4), 0, at.z + sin(a) * (d + 0.4))
				if grid.is_clear(p.x, p.z, 0.3) and Quests._to_rect(r, p) < Lab.REACH and b.layout.area_at(p.x, p.z) == homes[id]:
					found = true
		if not found:
			return "nowhere to stand by the %s" % id
	w[1].free()
	return ""


func test_the_ale_the_dead_on_the_bars_the_key() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	lab.solved = true
	lab.powered = true
	lab.open_door()
	var inside: Vector3 = lab.data.cage + Vector3(2.4, 0, 2.6)
	lab.update(DT, inside)
	var err := ""
	if lab.state != "asking" or lab.fed() != 0:
		err = "walked in: %s, %d pylons lit" % [lab.state, lab.fed()]
	lab.take("stout")
	var q := lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "GIVE HIM THE LANTERN STOUT":
		err = "with the ale: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
	if err == "" and lab.state != "told":
		err = "the ale given: %s" % lab.state
	lab.take("key")
	if err == "" and lab.items.key != "hidden":
		err = "the key taken from the shut safe"
	lab.reveal("key")
	lab.take("key")
	q = lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "UNLOCK THE CAGE":
		err = "the key, the bars live: %s" % [q]
	for k in Lab.CELLS:
		lab.arc(_at_bars(lab))
	q = lab.near(inside)
	if err == "" and String(q.get("prompt", "")) != "UNLOCK THE CAGE":
		err = "the bars dead, the key: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
	var cage := gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.LAB_CAGE)
	if err == "" and (lab.state != "freed" or cage.is_empty() or not cage[0].open):
		err = "unlocked: %s, the cage %s" % [lab.state, cage]
	var door := gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == MapBuilder.LAB_DOOR)
	if err == "" and (door.is_empty() or door[0].open or lab.alarm_t < 0.0):
		err = "the trap: the door open %s, alarm %.1f" % [door[0].open if not door.is_empty() else "?", lab.alarm_t]
	for k in int((Lab.WAKE_AFTER + 0.2) / DT):
		lab.update(DT, inside)
	if err == "" and lab.fed() != 3:
		err = "out: %d pylons woke" % lab.fed()
	lab.finish()
	if err == "" and (not door[0].open or lab.alarm_t >= 0.0):
		err = "he's dead and the door's still shut (or the alarm still going)"
	lab.free()
	gates.free()
	return err


func _told(gates: Gates) -> Lab:
	var lab := _lab(gates)
	lab.solved = true
	lab.powered = true
	lab.open_door()
	lab.update(DT, _inside(lab))
	lab.take("stout")
	lab.give("stout")
	lab.reveal("key")
	lab.take("key")
	lab.events.clear()
	return lab


static func _inside(lab: Lab) -> Vector3:
	return lab.data.cage + Vector3(2.4, 0, 2.6)


static func _at_bars(lab: Lab) -> Vector3:
	return lab.data.cage + Vector3(0, 0, (lab.data.cage_half as Vector2).y + 0.4)


static func _lit(lab: Lab) -> int:
	return lab.cells.count(0.0)


static func _kinds(lab: Lab) -> Array:
	return lab.events.map(func(e: Dictionary) -> String: return String(e.kind))


static func _pass(lab: Lab, secs: float) -> void:
	for k in roundi(secs / DT):
		lab.update(DT, _inside(lab))


func test_a_body_at_the_bars_burns_a_cell_and_one_away_does_not() -> String:
	var w := _world()
	var lab := _told(w[1])
	var err := ""
	var far := _at_bars(lab) + Vector3(0, 0, 1.0)
	if lab.arc(far) or _lit(lab) != Lab.CELLS or not lab.events.is_empty():
		err = "a body a metre off the bars burnt a cell: %d lit, %s" % [_lit(lab), _kinds(lab)]
	elif not lab.arc(_at_bars(lab)) or _lit(lab) != Lab.CELLS - 1 or not "arc" in _kinds(lab):
		err = "a body at the bars: %d lit, %s" % [_lit(lab), _kinds(lab)]
	elif not lab.cage_live:
		err = "one body killed the bars"
	lab.free()
	w[1].free()
	return err


func test_the_cell_nearest_the_body_is_the_one_it_burns() -> String:
	var w := _world()
	var lab := _told(w[1])
	var c: Vector3 = lab.data.cage
	var h: Vector2 = lab.data.cage_half
	var east_end := c + Vector3(h.x - 0.2, 0, h.y + 0.5)
	var west_end := c + Vector3(-h.x + 0.2, 0, h.y + 0.5)
	var last := Lab.CELLS - 1
	var err := ""
	lab.arc(east_end)
	if float(lab.cells[last]) == 0.0 or _lit(lab) != Lab.CELLS - 1:
		err = "a body at the east end left the east cell lit: %s" % [lab.cells]
	elif not lab.events.any(func(e: Dictionary) -> bool: return e.kind == "arc" and int(e.get("cell", -1)) == last):
		err = "the arc didn't say which cell it spent: %s" % [lab.events]
	lab.arc(east_end)
	if err == "" and float(lab.cells[last - 1]) == 0.0:
		err = "a second body there didn't take the next cell along: %s" % [lab.cells]
	lab.arc(west_end)
	if err == "" and float(lab.cells[0]) == 0.0:
		err = "a body at the west end left the west cell lit: %s" % [lab.cells]
	lab.free()
	w[1].free()
	return err


func _lamp_lines(lab: Lab) -> int:
	return lab.events.filter(func(e: Dictionary) -> bool: return e.kind == "say_after" and e.line == "edmund_bars").size()


func test_edmund_speaks_of_the_five_lamps_once_when_the_bars_bite_and_the_hunter_holds_the_key() -> String:
	var w := _world()
	var lab := _told(w[1])
	var err := ""
	lab.arc(_at_bars(lab))
	if _lamp_lines(lab) != 1:
		err = "the bars bit with the key in his hand and Edmund said it %d times" % _lamp_lines(lab)
	lab.arc(_at_bars(lab))
	if err == "" and _lamp_lines(lab) != 1:
		err = "a second bite and Edmund said it again"
	lab.free()
	w[1].free()
	return err


func test_edmund_keeps_the_lamps_to_himself_without_the_key_or_with_the_hunter_away() -> String:
	var w := _world()
	var lab := _lab(w[1])
	lab.solved = true
	lab.powered = true
	lab.open_door()
	lab.update(DT, _inside(lab))
	var err := ""
	lab.arc(_at_bars(lab))
	if _lamp_lines(lab) != 0:
		err = "no key yet and Edmund gave the lamps away"
	lab.reveal("key")
	lab.take("key")
	lab.update(DT, (lab.data.door_at as Vector3) + Vector3(-40, 0, 0))
	lab.arc(_at_bars(lab))
	if err == "" and _lamp_lines(lab) != 0:
		err = "the hunter was out of the room and Edmund spoke to nobody"
	lab.update(DT, _inside(lab))
	lab.arc(_at_bars(lab))
	if err == "" and _lamp_lines(lab) != 1:
		err = "back in the room with the key, the bars bit and Edmund said nothing"
	lab.free()
	w[1].free()
	return err


func _said(lab: Lab, kind: String, line: String) -> int:
	return lab.events.filter(func(e: Dictionary) -> bool: return e.kind == kind and e.get("line", "") == line).size()


func test_the_ale_loosens_his_tongue_about_the_key_once() -> String:
	var w := _world()
	var lab := _lab(w[1])
	lab.solved = true
	lab.powered = true
	lab.open_door()
	lab.update(DT, _inside(lab))
	lab.take("stout")
	lab.events.clear()
	lab.give("stout")
	var err := ""
	if _said(lab, "say_after", "edmund_free") != 1:
		err = "he drank and said where the key went %d times" % _said(lab, "say_after", "edmund_free")
	lab.free()
	w[1].free()
	return err


func test_the_key_before_the_ale_gets_a_refusal_not_a_dead_cage() -> String:
	var w := _world()
	var lab := _lab(w[1])
	lab.solved = true
	lab.powered = true
	lab.open_door()
	lab.update(DT, _inside(lab))
	lab.reveal("key")
	lab.take("key")
	lab.cut_power()
	lab.events.clear()
	var at := _at_bars(lab)
	var offer := lab.near(at)
	var err := ""
	if offer.is_empty():
		err = "with the key in his hand and no ale given, the cage offers nothing"
	else:
		(offer.use as Callable).call()
		if lab.state != "asking" or lab.items.key != Items.CARRIED:
			err = "the key worked before the ale: state %s, key %s" % [lab.state, lab.items.key]
		elif _said(lab, "say", Lab.WANTS_ALE) != 1:
			err = "he didn't ask for his ale: %s" % [_kinds(lab)]
		else:
			(lab.near(at).use as Callable).call()
			if _said(lab, "say", Lab.WANTS_ALE) != 1:
				err = "a second try and he said the same line again"
	lab.free()
	w[1].free()
	return err


func test_a_burnt_cell_relights() -> String:
	var w := _world()
	var lab := _told(w[1])
	var err := ""
	lab.arc(_at_bars(lab))
	_pass(lab, Lab.CELL_BACK - 0.5)
	if _lit(lab) != Lab.CELLS - 1:
		err = "relit early: %d lit" % _lit(lab)
	_pass(lab, 1.0)
	if err == "" and _lit(lab) != Lab.CELLS:
		err = "never relit: %d lit" % _lit(lab)
	lab.free()
	w[1].free()
	return err


func test_five_bodies_inside_the_window_kill_the_bars_for_good() -> String:
	var w := _world()
	var lab := _told(w[1])
	var err := ""
	var gap := Lab.CELL_BACK / Lab.CELLS * 1.3
	for k in Lab.CELLS:
		lab.arc(_at_bars(lab))
		_pass(lab, gap)
	if not lab.cage_live or _lit(lab) == 0:
		err = "five bodies spread past the window killed the bars: %d lit" % _lit(lab)
	lab.free()
	if err != "":
		w[1].free()
		return err
	lab = _told(w[1])
	for k in Lab.CELLS:
		lab.arc(_at_bars(lab))
		_pass(lab, 1.0)
	if lab.cage_live or not "power_cut" in _kinds(lab):
		err = "five bodies a second apart: bars live %s, %d lit, %s" % [lab.cage_live, _lit(lab), _kinds(lab)]
	_pass(lab, Lab.CELL_BACK * 2.0)
	if err == "" and (lab.cage_live or _lit(lab) != 0):
		err = "the bars came back: %d lit" % _lit(lab)
	var q := lab.near(_inside(lab))
	if err == "" and String(q.get("prompt", "")) != "UNLOCK THE CAGE":
		err = "the bars dead, the key: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
		if lab.state != "freed":
			err = "unlocked: %s" % lab.state
	lab.free()
	w[1].free()
	return err


func test_dead_bars_arc_nothing() -> String:
	var w := _world()
	var lab := _told(w[1])
	for k in Lab.CELLS:
		lab.arc(_at_bars(lab))
	lab.events.clear()
	var err := ""
	if lab.cage_live:
		err = "five arcs at once left the bars live"
	elif lab.arc(_at_bars(lab)) or not lab.events.is_empty():
		err = "dead bars arced: %s" % [_kinds(lab)]
	lab.free()
	w[1].free()
	return err


func test_the_hunters_touch_burns_a_cell_and_costs_him() -> String:
	var w := _world()
	var lab := _told(w[1])
	var err := ""
	var q := lab.near(_inside(lab))
	if String(q.get("prompt", "")) != "UNLOCK THE CAGE":
		err = "the key, the bars live: %s" % [q]
	else:
		(q.use as Callable).call()
		var shocked := lab.events.filter(func(e: Dictionary) -> bool: return e.kind == "shocked")
		if _lit(lab) != Lab.CELLS - 1 or shocked.size() != 1 or float(shocked[0].dmg) != Lab.TOUCH_DMG:
			err = "touched: %d lit, %s" % [_lit(lab), lab.events]
		elif lab.state != "told" or lab.items.get("key", "") != Items.CARRIED:
			err = "the live bars let him unlock: %s, the key %s" % [lab.state, lab.items.get("key", "")]
	lab.free()
	w[1].free()
	return err


func test_the_arena_goes_round_the_font() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var lab: Dictionary = b.quest.lab
	var f: Vector3 = lab.font
	for k in 24:
		var a := TAU * k / 24.0
		var p := Vector2(f.x + cos(a) * 4.4, f.z + sin(a) * 4.4)
		var q := Vector2(f.x + cos(a + TAU / 24.0) * 4.4, f.z + sin(a + TAU / 24.0) * 4.4)
		if not _walk(grid, p, q, 8.0):
			w[1].free()
			return "the ring round the font is cut at %s" % p
	w[1].free()
	return ""


func _edmund(gates: Gates, grid: WorldGrid) -> Array:
	var h := Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(grid, [], looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), defs, clips)
	var lab := _lab(gates)
	var c: Vector3 = lab.data.cage
	var z := Edmund.make(h, c, c + Vector3(1, 0, 1))
	var ed := Edmund.new().setup(z, lab)
	h.add_child(ed)
	var pl := Player.new()
	pl.pos = (lab.data.font as Vector3) + Vector3(0, 0, 6.0)
	return [ed, lab, h, pl]


func _ctx(pl: Player, grid: WorldGrid) -> Dictionary:
	return { "player": pl, "grid": grid, "hurt_player": func(_d: float, _z: Zombie) -> void: pass, "others": [] }


func test_the_boss_feels_nothing_while_fed() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.release((lab.data.font as Vector3) + Vector3(-3.5, 0, 0))
	ed.turn(10000.0)
	var ctx := _ctx(pl, grid)
	for k in int((Edmund.TURN_T + 0.5) / DT):
		z.update(DT, ctx)
	var err := ""
	if ed.mode != "boss" or z.body_scale <= float(Zombie.VARIANTS.hulk.scale[1]) or float(Edmund.SPEEDS[0]) >= float(Zombie.VARIANTS.hulk.speed[0]):
		err = "%s, %.2fx, %.1f m/s" % [ed.mode, z.body_scale, float(Edmund.SPEEDS[0])]
	lab.start_fight()
	z.update(DT, ctx)
	z.hp -= 1000.0
	if err == "" and absf(z.hp - (10000.0 - 1000.0 * Edmund.FED_TAKE)) > 30.0:
		err = "fed, a 1000 blow took %.0f" % (10000.0 - z.hp)
	if err == "" and (z.launch(Vector3.UP * 5.0) or not z.heavy):
		err = "thrown"
	for i in lab.pylons.size():
		lab.overload(i)
	z.update(DT, ctx)
	var was := z.hp
	z.hp -= 1000.0
	if err == "" and (lab.fed() != 0 or lab.pain_t <= 0.0 or absf(was - z.hp - 1000.0) > 1.0):
		err = "all three down: fed %d, pain %.1f, a 1000 blow took %.0f" % [lab.fed(), lab.pain_t, was - z.hp]
	for k in int((Lab.PAIN_T + 0.5) / DT):
		lab.update(DT, pl.pos, ed.chest())
	if err == "" and lab.fed() != 3:
		err = "after the pain: %d up" % lab.fed()
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


func test_his_charge_breaks_a_pylon() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.turn(10000.0)
	ed.mode = "boss"
	ed._grow(Edmund.SCALE)
	lab.start_fight()
	var p: Vector3 = lab.pylons[0].at
	var from := p + Vector3(0, 0, 5.0)
	z.pos = from
	ed.dir = Vector2(0, -1)
	ed._start("charge", Edmund.CHARGE_T)
	pl.pos = p + Vector3(0, 0, -12.0)
	var ctx := _ctx(pl, grid)
	for k in int(1.5 / DT):
		z.update(DT, ctx)
		if ed.st == "stunned":
			break
	var err := ""
	if lab.pylons[0].up or ed.st != "stunned":
		err = "charged into pylon 0: up %s, %s" % [lab.pylons[0].up, ed.st]
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


func test_his_charge_bursts_a_tank() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.turn(10000.0)
	ed.mode = "boss"
	ed._grow(Edmund.SCALE)
	lab.start_fight()
	var t: Vector3 = lab.data.tanks[1]
	z.pos = t + Vector3(4.5, 0, 0)
	ed.dir = Vector2(-1, 0)
	ed._start("charge", Edmund.CHARGE_T)
	pl.pos = t + Vector3(14.0, 0, 6.0)
	var ctx := _ctx(pl, grid)
	var goo := 0.0
	for k in int(1.5 / DT):
		z.update(DT, ctx)
		for e: Dictionary in ed.events:
			if String(e.kind) == "goo":
				goo += float(e.k)
		ed.events.clear()
		if ed.st == "stunned":
			break
	var err := ""
	if not lab._tanks[1].burst or ed.st != "stunned" or absf(ed.st_len - Edmund.GOO_STUN) > 0.01 or absf(goo - Edmund.GOO_DMG) > 1e-4:
		err = "into tank 1: burst %s, %s for %.1f s, goo %.2f" % [lab._tanks[1].burst, ed.st, ed.st_len, goo]
	elif lab.tank_near(t, 1.0) != -1:
		err = "the burst tank still offered"
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


func test_his_leap() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.turn(10000.0)
	ed.mode = "boss"
	ed._grow(Edmund.SCALE)
	lab.start_fight()
	var f: Vector3 = lab.data.font
	z.pos = f + Vector3(-6.0, 0, 6.0)
	pl.pos = z.pos + Vector3(3.0, 0, 0.5)
	var start := z.pos
	pl.alive = true
	for k: String in ed.cds:
		ed.cds[k] = 99.0
	ed.cds.leap = 0.0
	var hurt := [0.0]
	ed.hurt_player = func(d: float, _z: Zombie) -> void: hurt[0] += d
	var ctx := _ctx(pl, grid)
	var err := ""
	var leapt := false
	var high := 0.0
	for k in int(8.0 / DT):
		z.update(DT, ctx)
		leapt = leapt or ed.st == "leap"
		high = maxf(high, z.pos.y)
		if leapt and ed.st == "chase":
			break
	var moved := Vector2(z.pos.x - start.x, z.pos.z - start.z).length()
	if not leapt or high < 2.0:
		err = "no leap (%s, up %.1f m)" % [ed.st, high]
	elif moved > 0.3 or hurt[0] < Edmund.LEAP_DMG - 0.1 or z.pos.y > 0.01:
		err = "came down %.1f m from where he went up, hurt %.0f, y %.2f" % [moved, hurt[0], z.pos.y]
	elif float(ed.cds.leap) < Edmund.LEAP_CD * 0.5:
		err = "no cooldown after: %.1f" % float(ed.cds.leap)
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


func test_the_line_runs_out() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var lab: Lab = all[1]
	var pl: Player = all[3]
	var z := ed.z
	ed.turn(10000.0)
	ed.mode = "boss"
	ed._grow(Edmund.SCALE)
	var f: Vector3 = lab.data.font
	z.pos = f + Vector3(-5.0, 0, -5.0)
	pl.pos = z.pos + Vector3(5.0, 0, 0)
	pl.alive = true
	var hurt := [0.0]
	ed.hurt_player = func(d: float, _z: Zombie) -> void: hurt[0] += d
	ed._wind_rift(grid, Vector2(1, 0))
	ed._erupt(pl)
	var err := ""
	if hurt[0] > 0.0:
		err = "hurt the moment he landed"
	var raised := 0
	for k in int(3.5 / DT):
		ed._wave_frame(DT, pl)
		raised = maxi(raised, ed._pillars.filter(func(p: Array) -> bool: return float(p[2]) >= 0.0).size())
	if err == "" and absf(hurt[0] - Edmund.RIFT_DMG) > 0.1:
		err = "hurt %.0f when it reached him (want %.0f, once)" % [hurt[0], Edmund.RIFT_DMG]
	elif err == "" and raised < 3:
		err = "only %d pillars up at once" % raised
	elif err == "" and ed._marks.any(func(m: MeshInstance3D) -> bool: return m.visible):
		err = "the cracks still there after they'd glowed"
	all[2].queue_free()
	lab.queue_free()
	gates.free()
	return err


func test_no_melt_and_always_seen() -> String:
	var w := _world()
	var grid: WorldGrid = w[0]
	var gates: Gates = w[1]
	var all := _edmund(gates, grid)
	var ed: Edmund = all[0]
	var z := ed.z
	z.heavy = true
	z.max_hp = 10000.0
	z.hp = 10000.0
	var fx := Effects.new()
	fx.roll = func() -> float: return 0.0
	fx.combat = Combat.new()
	fx.acid(z, 100.0)
	var err := ""
	if not z.alive or z.melting or z.acid <= 0.0:
		err = "acid on him: alive %s, melting %s, corroding %.1f" % [z.alive, z.melting, z.acid]
	var sight := Sight.new()
	sight.on = true
	sight.update(0.1, z.pos + Vector3(0, 0, 20.0), Vector2(0, 1), [z])
	if err == "" and (not z.seen_want or not z.visible):
		err = "facing away from him, he's hidden"
	fx.free()
	all[2].queue_free()
	all[1].queue_free()
	gates.free()
	return err


func test_the_penitent() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	var at: Vector3 = (lab.data.font as Vector3) + Vector3(0, 0, 5.0)
	lab.finish(at)
	var err := ""
	var q := lab.near(at + Vector3(0.6, 0, 0))
	if String(q.get("prompt", "")) != "TAKE THE PENITENT":
		err = "by his body: %s" % [q]
	else:
		(q.use as Callable).call()
		if lab.items.get("penitent", "") != "carried" or not lab.events.any(func(e: Dictionary) -> bool: return e.kind == "took" and e.id == "penitent"):
			err = "not taken"
	var pw: Dictionary = Melee.WEAPONS.get("penitent", {})
	if err == "" and (pw.is_empty() or not pw.get("shock", false) or not pw.get("element_plus", false) or float(pw.dmg) <= float(Melee.WEAPONS.machete.dmg) or Melee.LADDERS.has("penitent")):
		err = "the weapon: %s" % [pw]
	if err == "":
		var all := _edmund(gates, w[0])
		var z: Zombie = all[0].z
		var fx := Effects.new()
		fx.roll = func() -> float: return 0.2
		fx.post_hit({ "shock": true, "dmg": 100.0, "element_plus": true }, z, z.pos)
		var plus_locked := z.shock > 0.0
		z.shock = 0.0
		fx.post_hit({ "shock": true, "dmg": 100.0 }, z, z.pos)
		if not plus_locked or z.shock > 0.0:
			err = "+ odds: locked %s, plain locked %s" % [plus_locked, z.shock > 0.0]
		fx.free()
		all[2].queue_free()
		all[1].queue_free()
	lab.free()
	gates.free()
	return err


func test_he_sheds_arrows() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var all := _edmund(gates, w[0])
	var z: Zombie = all[0].z
	var arrows := Arrows.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(arrows)
	var torso := z.mesh_of("torso")
	for k in 25:
		var node := MeshInstance3D.new()
		arrows.add_child(node)
		arrows._stick_to({ "node": node, "recoverable": true }, torso.global_position, Vector3.FORWARD, 0.1, torso)
	var fell := arrows.shed(z, 20, w[0])
	var still := arrows.stuck.filter(func(r: Dictionary) -> bool: return r.get("riding", false)).size()
	var loose := arrows.stuck.filter(func(r: Dictionary) -> bool: return not r.get("riding", false) and not r.live and (r.at as Vector3).y < 0.2).size()
	var err := "" if fell == 5 and still == 20 and loose == 5 else "fell %d, still in him %d, on the floor %d" % [fell, still, loose]
	arrows.queue_free()
	all[2].queue_free()
	all[1].queue_free()
	gates.free()
	return err



static func _shown(n: Node) -> bool:
	while n:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


func test_the_cage_bars_drop_away() -> String:
	var w := _world()
	var gates: Gates = w[1]
	var lab := _lab(gates)
	var cage := gates.by_id(MapBuilder.LAB_CAGE)
	var err := ""
	if not _shown(lab._bars):
		err = "the bars are hidden before the cage opens"
	gates.open(cage)
	for k in int(Gates.CAGE_T / DT) + 2:
		gates._process(DT)
	if err == "" and _shown(lab._bars):
		err = "the bars still stand after the cage opened"
	gates.close(cage)
	for k in int(Gates.CAGE_T / DT) + 2:
		gates._process(DT)
	if err == "" and not _shown(lab._bars):
		err = "the bars didn't come back when the cage shut"
	lab.free()
	gates.free()
	return err


func test_a_burst_tank_splashes() -> String:
	var gates := Gates.new()
	var s := Sfx.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(s)
	var lab := Lab.new().setup(b.quest, gates, s, null)
	root.add_child(lab)
	lab.smash_tank(0)
	var heard := s.played.duplicate()
	lab.queue_free()
	s.queue_free()
	gates.free()
	return "" if heard.has("splash_large") else "a tank burst to %s" % [heard]
