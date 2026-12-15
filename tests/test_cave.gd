extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


static func _room() -> Rect2:
	return Rect2(-11.5, 133.0, 28.0, 26.0)


func test_the_lab_is_this_summers() -> String:
	for p: Dictionary in b.pieces:
		if p.group == "X" and Era.shown(int(p.get("era", 0)), false).x > 0.5:
			return "a %s of the lab stands sixty years ago at %s" % [p.kind, MapBuilder._centre(p)]
	for c: Dictionary in b.colliders:
		if _room().grow(-0.2).has_point(EraWorld.rect_of(c).get_center()) and int(c.get("era", 0)) == 0:
			return "a %s in the lab stops him sixty years ago" % c.kind
	for j: Dictionary in b.quest.journals:
		if _room().has_point(j.at) and int(j.get("era", 0)) != Era.PRESENT:
			return "%s lies there sixty years ago" % j.line
	for id: int in [MapBuilder.LAB_DOOR, MapBuilder.LAB_CAGE]:
		var g: Dictionary = b.gates.filter(func(q: Dictionary) -> bool: return int(q.id) == id)[0]
		if int(g.collider.get("era", 0)) != Era.PRESENT:
			return "%s stands sixty years ago" % g.name
	return "" if not b.occluders.X.has("era") and not b.roofs.X.has("era") else "the room itself has a year, so its shared wall won't drop"


func test_a_hidden_lab_has_every_light_off() -> String:
	var era := _small()
	var fires := Firelight.new()
	var lab_lights: Array = []
	for l: Dictionary in b.lights:
		if String(l.get("area", "")) != "X":
			continue
		var node := fires.add(l, false)
		lab_lights.append(node)
		era.add_light(node, int(l.get("era", 0)), Vector2.INF, "X")
	var lit := func() -> int: return lab_lights.filter(func(n: Light3D) -> bool: return n.visible).size()
	era.hidden.X = true
	era.update(DT, Vector3.ZERO)
	var err := "" if lit.call() == 0 else "%d of the sealed lab's lights are on" % lit.call()
	era.hidden.erase("X")
	era.update(DT, Vector3.ZERO)
	if err == "" and (lit.call() != lab_lights.size() or lab_lights.is_empty()):
		err = "%d of %d lights on in the open lab" % [lit.call(), lab_lights.size()]
	fires.free()
	return err


func test_standing_by_a_round_thing_never_moves_him() -> String:
	var tank := { "type": "circle", "pos": [5.0, 5.0], "r": 0.65, "h": 2.5, "kind": "prop", "era": Era.PRESENT }
	var era := _small([tank])
	var by_its_side := Vector3(5, 0, 5) + Vector3(1, 0, 1).normalized() * (0.65 + Player.RADIUS)
	if era.unstuck(by_its_side, Player.RADIUS) != by_its_side:
		return "he's pushed off a tank he only stands beside"
	return "" if era.unstuck(Vector3(5, 0, 5), Player.RADIUS) != Vector3(5, 0, 5) else "he's left inside a tank"


static func _small(solids: Array = []) -> EraWorld:
	var grid := WorldGrid.new(solids.filter(Era.in_present))
	grid.bounds = Rect2(-60, -60, 120, 120)
	var era := EraWorld.new()
	era.cave = Rect2(0, 0, 20, 20)
	era.mouth = Rect2(19, 8, 1, 4)
	return era.setup(grid, {}, solids.filter(func(s: Dictionary) -> bool: return not Era.in_present(s)))


static func _bench() -> Dictionary:
	return { "type": "box", "min": [5.0, 5.0], "max": [7.0, 7.0], "h": 1.0, "kind": "prop", "era": Era.PRESENT }


static func _rock() -> Dictionary:
	return { "type": "box", "min": [10.0, 5.0], "max": [12.0, 7.0], "h": 3.0, "kind": "stone", "era": Era.PAST }


static func _stand(era: EraWorld, at: Vector3, secs: float) -> void:
	for i in roundi(secs / DT):
		era.update(DT, at)


static func _ground(era: EraWorld) -> String:
	var bench := not era.grid.is_clear(6, 6, 0.1)
	var rock := not era.grid.is_clear(11, 6, 0.1)
	return "cave" if rock and not bench else ("lab" if bench and not rock else "both" if bench else "neither")


func test_the_cave_opens_whole_at_the_lights_touch_and_holds() -> String:
	var era := _small([_bench(), _rock()])
	var turns: Array = []
	era.on_cave = func() -> void: turns.append(era.cave_open)
	era.reach = 5.5
	era.lit = true
	_stand(era, Vector3(26, 0, 10), 3.0)
	if era.cave_open or _ground(era) != "lab":
		return "6 m off, the light already turned it: %s" % _ground(era)
	_stand(era, Vector3(24, 0, 10), 1.0)
	if not era.cave_open or _ground(era) != "cave":
		return "the light on the door leaves %s" % _ground(era)
	for i in 600:
		era.reach = 4.25 + 1.25 * sin(i * 0.3)
		era.update(DT, Vector3(25, 0, 10))
	if turns != [true]:
		return "a guttering light turned it %s" % [turns]
	_stand(era, Vector3(30, 0, 10), 1.0)
	return "" if turns == [true, false] and _ground(era) == "lab" else "out of the light's reach: %s, %s" % [turns, _ground(era)]


func test_in_the_cave_the_light_holds_it_and_its_end_closes_it() -> String:
	var era := _small([_bench(), _rock()])
	era.reach = 3.0
	era.lit = true
	_stand(era, Vector3(2, 0, 2), 3.0)
	if not era.cave_open or not era.lit_at(Vector2(19, 19)) or not era.cave_whole():
		return "he's in it with the light, and open %s, its far corner lit %s, whole %s" % [era.cave_open, era.lit_at(Vector2(19, 19)), era.cave_whole()]
	era.lit = false
	_stand(era, Vector3(2, 0, 2), EraWorld.CLOSE_T + 0.1)
	if era.cave_open or _ground(era) != "lab" or era.beyond_r > 0.0:
		return "the light gone: open %s, %s, its disc %.1f m" % [era.cave_open, _ground(era), era.beyond_r]
	return ""


func test_the_deads_map_reads_the_open_cave_as_it_stands() -> String:
	var era := _small([_bench(), _rock()])
	era.lit = true
	_stand(era, Vector3(18, 0, 10), 2.0)
	var seen: Array = []
	era.present(func() -> void: seen.append(_ground(era)))
	return "" if seen == ["cave"] and _ground(era) == "cave" else "the dead's map read %s" % [seen]


func test_a_gate_with_a_year_goes_and_comes_with_the_room() -> String:
	var door := { "type": "box", "min": [18.9, 8.0], "max": [19.9, 12.0], "h": 3.0, "kind": "building", "era": Era.PRESENT }
	var era := _small()
	var blocked := func() -> bool: return not era.grid.is_clear(19.4, 10, 0.1)
	var live := era.stand(door)
	if not blocked.call():
		return "the door doesn't stand"
	era.ring(Vector2(22, 10), 5.5, 1.0)
	if blocked.call():
		return "the door stands in the light"
	era.fall(live)
	era.ring(Vector2.ZERO, 0.0, 0.0)
	if blocked.call():
		return "opened in the light, it's shut again after"
	era.ring(Vector2(22, 10), 5.5, 1.0)
	live = era.stand(door)
	if blocked.call():
		return "shut in the light, it stands in the light"
	era.ring(Vector2.ZERO, 0.0, 0.0)
	return "" if blocked.call() else "shut in the light, it's gone after"


const STEP := 0.25
const BEFORE_IT := Vector2(19.0, 146.0)


func _under(state := "sealed") -> Dictionary:
	var grid := WorldGrid.new(b.colliders)
	grid.bounds = b.layout.bounds()
	var era := EraWorld.new()
	era.cave = b.quest.cave.rect
	era.mouth = b.quest.cave.door
	era.setup(grid, {}, b.era_colliders)
	var gates := Gates.new()
	gates.era = era
	gates.setup(b.gates, grid, false)
	var lab := Lab.new().setup(b.quest, gates, null, null)
	lab.era = era
	lab.state = state
	if state in ["open", "asking", "told", "done"]:
		gates.open(gates.by_id(MapBuilder.LAB_DOOR))
	if state in ["freed", "fight", "done"]:
		gates.open(gates.by_id(MapBuilder.LAB_CAGE))
	return { "grid": grid, "era": era, "gates": gates, "lab": lab }


static func _free(w: Dictionary) -> void:
	w.lab.free()
	w.gates.free()


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / STEP), floori(p.y / STEP))


static func _mid(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * STEP


static func _flood(grid: WorldGrid, from: Vector2, within: Rect2) -> Dictionary:
	var seen := { _cell(from): true }
	var todo: Array = [_cell(from)]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var p := _mid(c + d)
			if not seen.has(c + d) and within.has_point(p) and grid.is_clear(p.x, p.y, Player.RADIUS):
				seen[c + d] = true
				todo.append(c + d)
	return seen


static func _opened(w: Dictionary) -> void:
	(w.era as EraWorld).ring(BEFORE_IT, EraWorld.LIGHT_R, 1.0)


static func _dark(w: Dictionary) -> void:
	(w.era as EraWorld).ring(BEFORE_IT, 0.0, 0.0)


func test_the_cave_is_one_floor_shut_but_for_its_mouth() -> String:
	var w := _under()
	_opened(w)
	var grid: WorldGrid = w.grid
	var walked := _flood(grid, BEFORE_IT, _room().grow(3.0))
	var err := ""
	var clear := 0
	var reached := 0
	var left: Array = []
	for j in roundi(26.0 / STEP):
		for i in roundi(28.0 / STEP):
			var c := _cell(Vector2(-11.5, 133) + Vector2(i + 0.5, j + 0.5) * STEP)
			var p := _mid(c)
			if grid.is_clear(p.x, p.y, Player.RADIUS) and _room().grow(-0.6).has_point(p):
				clear += 1
				reached += int(walked.has(c))
				if not walked.has(c):
					left.append(p - _room().position)
	for c: Vector2i in walked:
		var p := _mid(c)
		if not _room().has_point(p) and p.x < 16.5:
			err = "he walks out through the rock at %s" % p
	for side: Vector2 in [Vector2(-5.0, 145.0), Vector2(8.0, 150.0)]:
		if not walked.has(_cell(side)):
			err = "from the antechamber he can't reach %s" % side
	_free(w)
	if err != "":
		return err
	return "" if reached == clear and clear * STEP * STEP > 300.0 else "he reaches %d of %d clear spots, not %s" % [reached, clear, left]


func test_no_rock_of_the_cave_shows_through_the_shared_wall() -> String:
	for p: Dictionary in b.pieces:
		if p.group != CaveDress.GROUP or p.kind != "obox":
			continue
		var turned := Basis.from_euler(Vector3(p.rot[0], p.rot[1], p.rot[2]))
		for k in 8:
			var v := turned * (Vector3(p.size[0], p.size[1], p.size[2]) * Vector3(0.5 if k & 1 else -0.5, 0.5 if k & 2 else -0.5, 0.5 if k & 4 else -0.5))
			if float(p.at[0]) + v.x > _room().position.x + 27.855:
				return "rock at %s reaches x %.2f" % [p.at, float(p.at[0]) + v.x]
	return ""


func test_the_name_is_the_caves_in_the_light() -> String:
	var w := _under()
	var here := Whereabouts.new(b.layout)
	here.era = w.era
	var today := here._name(here.place_at(2, 146).area)
	_opened(w)
	var then := here._name(here.place_at(2, 146).area)
	_free(w)
	return "" if today == "Anselm's Laboratory" and then == "The Cave" else "today %s, then %s" % [today, then]


const DOOR_OPEN := ["open", "asking", "told", "done"]


func _after_the_light(w: Dictionary, from: Vector3) -> Vector3:
	var lab: Lab = w.lab
	return lab.before_the_door(from) if lab.walls_in(from) else (w.era as EraWorld).unstuck(from, Player.RADIUS)


func _spots_of_the_cave(w: Dictionary) -> Array:
	_opened(w)
	return _flood(w.grid, BEFORE_IT, _room().grow(3.0)).keys().map(_mid).filter((b.quest.cave.rect as Rect2).has_point)


func _left_by_the_light(state: String) -> String:
	var w := _under(state)
	var grid: WorldGrid = w.grid
	var spots := _spots_of_the_cave(w)
	_dark(w)
	var joined := _flood(grid, BEFORE_IT, Rect2(-12, 132, 66, 28))
	var err := "" if spots.size() > 4000 and joined.has(_cell(Vector2(45.0, 146.0))) else "only %d spots swept, or the lift is cut off" % spots.size()
	for p: Vector2 in spots:
		var from := Vector3(p.x, 0, p.y)
		var to := grid.resolve(_after_the_light(w, from), Player.RADIUS)
		if not grid.is_clear(to.x, to.z, Player.RADIUS - 0.03):
			err = "%s: the light gone at %s, he is stuck at %s" % [state, p, to]
		elif not _by(joined, to):
			err = "%s: the light gone at %s, he is cut off at %s" % [state, p, to]
		elif to.distance_to(from) > 4.0 and state != "sealed":
			err = "%s: the light gone at %s throws him %.1f m" % [state, p, to.distance_to(from)]
		elif state == "sealed" and (w.lab as Lab).behind_the_door(to):
			err = "the light gone at %s, he is walled into the lab at %s" % [p, to]
		if err != "":
			break
	_free(w)
	return err


static func _by(joined: Dictionary, at: Vector3) -> bool:
	for i in range(-1, 2):
		for j in range(-1, 2):
			if joined.has(_cell(Vector2(at.x, at.z)) + Vector2i(i, j)):
				return true
	return false


func test_the_light_gone_he_is_never_walled_in() -> String:
	return _left_by_the_light("sealed")


func test_the_light_gone_in_an_open_lab_he_stands_clear_and_can_leave() -> String:
	for state: String in DOOR_OPEN:
		var err := _left_by_the_light(state)
		if err != "":
			return err
	return ""


func test_kindled_at_the_door_and_run_in_no_rock_holds_him() -> String:
	var w := _under("told")
	var grid: WorldGrid = w.grid
	var lab_floor := _flood(grid, BEFORE_IT, _room().grow(3.0))
	_opened(w)
	var joined := _flood(grid, BEFORE_IT, _room().grow(3.0))
	var err := "" if lab_floor.size() > 4000 else "only %d spots of the lab swept" % lab_floor.size()
	for c: Vector2i in lab_floor:
		var p := _mid(c)
		if p.distance_to(Vector2(16.5, 146)) > 4.5:
			continue
		var to := grid.resolve((w.era as EraWorld).unstuck(Vector3(p.x, 0, p.y), Player.RADIUS), Player.RADIUS)
		if not _by(joined, to):
			err = "the cave opens on him at %s and holds him at %s" % [p, to]
	_free(w)
	return err


func test_the_open_cave_has_nothing_of_the_lab() -> String:
	for state: String in ["sealed"] + DOOR_OPEN:
		var w := _under(state)
		var lab: Lab = w.lab
		var era: EraWorld = w.era
		lab.items.ring = Items.LYING
		lab.items.key = Items.CARRIED
		lab.items.stout = Items.CARRIED
		var offers := func() -> int:
			var n := 0
			for j in 26:
				for i in 28:
					n += int(not lab.near(Vector3(-11.0 + i, 0, 133.5 + j)).is_empty())
			return n
		var today: int = offers.call()
		_opened(w)
		var err := "" if offers.call() == 0 else "%s: the lab offers %d things in the cave" % [state, offers.call()]
		if lab.ramble(60.0, lab.data.font, true) != "":
			err = "%s: Edmund rambles in the cave" % state
		for c: Dictionary in (w.grid as WorldGrid).cols:
			if c.has("source") and int(c.source.era) == Era.PRESENT and _room().has_point(EraWorld.rect_of(c.source).get_center()):
				err = "%s: a %s of the lab stands in the cave" % [state, c.kind]
		for j: Dictionary in b.quest.journals:
			if _room().has_point(j.at) and EraWorld.shows(era, int(j.era), j.at):
				err = "%s: %s lies in the cave" % [state, j.line]
		_dark(w)
		if err == "" and offers.call() != today:
			err = "%s: the lab offered %d things, and %d after the cave" % [state, today, offers.call()]
		_free(w)
		if err != "":
			return err
	return ""


func test_a_weapon_laid_in_the_lab_waits_for_the_lab() -> String:
	var laid := LaidWeapons.new()
	var n := Node3D.new()
	laid.add_child(n)
	laid.laid.append({ "weapon": Melee.create("machete"), "at": Vector3(2, 0, 146), "yaw": 0.0, "node": n, "rect": [1.5, 145.5, 2.5, 146.5] })
	var at := Vector3(2, 0, 146)
	laid.put_away(_room(), true)
	var err := "" if laid.near(at).is_empty() and not n.visible else "it lies in the cave"
	laid.put_away(_room(), false)
	if err == "" and (laid.near(at).is_empty() or not n.visible):
		err = "it never comes back"
	laid.free()
	return err


func _nav_over(w: Dictionary) -> Nav:
	var nav := Nav.new(w.grid, b.layout.bounds(), 1.0, (w.era as EraWorld).ground_of_the_dead)
	(w.era as EraWorld).on_cave = func() -> void:
		for strip: Rect2 in Game._strips(b.quest.cave.rect):
			nav.rebuild_rect(strip)
	return nav


func test_the_dead_follow_him_in_and_none_rise_there() -> String:
	var w := _under()
	var nav := _nav_over(w)
	var raining_room := Vector2(-5.0, 145.0)
	nav.update(BEFORE_IT.x, BEFORE_IT.y)
	var err := "" if nav.dist_at(raining_room.x, raining_room.y) >= Nav.FAR else "the dead walk through the sealed door"
	_opened(w)
	nav.update(raining_room.x, raining_room.y)
	if err == "" and nav.dist_at(BEFORE_IT.x, BEFORE_IT.y) >= Nav.FAR:
		err = "the dead have no way in to him"
	var whole := Nav.new(w.grid, b.layout.bounds(), 1.0, (w.era as EraWorld).ground_of_the_dead)
	if err == "" and (whole.blocked != nav.blocked or whole.edges != nav.edges):
		err = "rebuilt in strips, the dead's map isn't the cave's"
	var risen := 0
	for s: Array in b.spawns:
		if String(s[2]) == "X":
			risen += 1
			if err == "" and nav.dist_at(s[0], s[1]) < Nav.FAR:
				err = "the dead rise in the cave at %.1f, %.1f" % [s[0], s[1]]
	_dark(w)
	nav.update(BEFORE_IT.x, BEFORE_IT.y)
	if err == "" and nav.dist_at(raining_room.x, raining_room.y) < Nav.FAR:
		err = "a dead man left in the sealed lab is never given up"
	_free(w)
	return err if err != "" or risen > 0 else "the lab has no spawn points to check"


func _floor_of(state: bool) -> Slice:
	var sl := Slice.new()
	sl.use_map(b)
	sl.era = EraWorld.new()
	sl.era.cave = b.quest.cave.rect
	sl.era.mouth = b.quest.cave.door
	sl.era.setup(WorldGrid.new(b.colliders), {}, b.era_colliders)
	if state:
		sl.era.ring(BEFORE_IT, EraWorld.LIGHT_R, 1.0)
	return sl


func test_the_floor_sounds_as_it_looks() -> String:
	var o := _room().position
	var sfx := Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(sfx)
	var err := ""
	for lit: bool in [true, false]:
		var sl := _floor_of(lit)
		for j in 52:
			for i in 56:
				var p := Vector2(i + 0.5, j + 0.5) * 0.5
				var want := "tile" if not lit else "puddle" if CaveDress.in_puddle(p) else "wet_stone"
				var at := Vector3(o.x + p.x, 0, o.y + p.y)
				if CaveDress.POOL.any(func(c: Array) -> bool: return p.distance_to(CaveDress.FALL + CaveDress.ALONG * float(c[0])) < c[1]):
					continue
				if sl.floor_surface(at) != want or sl.space_at(at) != "hall":
					err = "lit %s, at %s: %s in a %s, not %s" % [lit, p, sl.floor_surface(at), sl.space_at(at), want]
				sfx.played.clear()
				if i % 8 == 0:
					sfx.step(at, false, sl.floor_surface)
					if sfx.played != [{ "tile": "step_tile", "wet_stone": "step_wet_stone", "puddle": "step_puddle" }[want]]:
						err = "a step on %s plays %s" % [want, sfx.played]
		sl.free()
	var no_years := Slice.new()
	no_years.use_map(b)
	if err == "" and no_years.floor_surface(Vector3(-5, 0, 145)) != "tile":
		err = "without the years the lab's floor is %s" % no_years.floor_surface(Vector3(-5, 0, 145))
	no_years.free()
	sfx.free()
	return err


static func _flats() -> Callable:
	return func(p: Dictionary) -> bool: return p.kind == "obox" and float(p.size[1]) < 0.01 and absf(float(p.rot[0])) + absf(float(p.rot[2])) < 0.01


static func _corners(p: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(Vector2(p.at[0], p.at[2]) + (c * Vector2(p.size[0], p.size[2]) / 2.0).rotated(-float(p.rot[1])))
	return out


func test_no_two_wet_tones_lie_at_one_height() -> String:
	var by_top := {}
	for p: Dictionary in b.pieces.filter(_flats()):
		var here := Vector2(p.at[0], p.at[2])
		if not _room().grow(3.0).has_point(here) or not p.group in [CaveDress.GROUP, "U"] or not Era.shown(int(p.get("era", 0)), false)[0] > 0.5:
			continue
		var top := roundi((float(p.at[1]) + float(p.size[1]) / 2.0) * 2000.0)
		if not by_top.has(top):
			by_top[top] = []
		by_top[top].append(p)
	if by_top.size() < 8:
		return "only %d heights laid" % by_top.size()
	for top: int in by_top:
		var ps: Array = by_top[top]
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				if ps[i].color == ps[j].color or Vector2(ps[i].at[0], ps[i].at[2]).distance_to(Vector2(ps[j].at[0], ps[j].at[2])) > 2.5:
					continue
				if not Geometry2D.intersect_polygons(_corners(ps[i]), _corners(ps[j])).is_empty():
					return "%s and %s lie at one height at %s" % [ps[i].color, ps[j].color, ps[i].at]
	return ""


static func _footprint_gap(p: Dictionary, at: Vector2) -> float:
	if p.kind == "model":
		return at.distance_to(Vector2(p.at[0], p.at[2])) - 0.35 * float(p.scale[0])
	var d := (at - Vector2(p.at[0], p.at[2])).rotated(float(p.rot[1])).abs() - Vector2(p.size[0], p.size[2]) / 2.0
	return maxf(d.x, d.y)


static func _stands_in_his_way(p: Dictionary) -> bool:
	if p.kind == "model":
		return p.group == CaveDress.GROUP
	if p.kind != "obox" or not (p.group == CaveDress.GROUP or String(p.get("occ", "")) == "X") or minf(p.size[0], p.size[2]) <= 0.15:
		return false
	var half := float(p.size[1]) / 2.0
	return float(p.at[1]) + half > 0.35 and float(p.at[1]) - half < 1.0


func test_what_stops_him_is_drawn_and_what_is_drawn_stops_him() -> String:
	var w := _under()
	var grid: WorldGrid = w.grid
	var reached := _spots_of_the_cave(w).filter(_room().has_point)
	var rock := b.pieces.filter(_stands_in_his_way)
	var o := _room().position
	var unseen := {}
	var through := {}
	for p: Vector2 in reached:
		if _room().grow(-0.5).has_point(p) and rock.any(func(q: Dictionary) -> bool: return _footprint_gap(q, p) < -0.15):
			through[(p - o).snapped(Vector2(0.5, 0.5))] = true
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var by := p + d * (Player.RADIUS + 0.15)
			if grid.is_clear(by.x, by.y, 0.02) or CaveDress.POOL.any(func(c: Array) -> bool: return by.distance_to(o + CaveDress.FALL + CaveDress.ALONG * float(c[0])) < float(c[1]) + 0.05):
				continue
			if not rock.any(func(q: Dictionary) -> bool: return _footprint_gap(q, by) < 0.35):
				unseen[(by - o).snapped(Vector2(0.5, 0.5))] = true
	_free(w)
	if not unseen.is_empty():
		return "nothing is drawn where he's stopped: %s" % [unseen.keys()]
	return "" if through.is_empty() else "he walks through rock at %s" % [through.keys()]


func test_the_rock_seldom_hides_him() -> String:
	const CELL := 0.5
	const TO_THE_CAMERA := Vector3(0.61237, 0.5, 0.61237)
	var on_screen := func(v: Vector3) -> Vector2: return Vector2((v.x - v.z) * 0.70711, v.y * 0.86603 - (v.x + v.z) * 0.35355)
	var bins := {}
	for p: Dictionary in b.pieces:
		if p.group != CaveDress.GROUP or p.kind != "obox" or p.has("occ") or float(p.size[1]) < 0.01:
			continue
		var at := Vector3(p.at[0], p.at[1], p.at[2])
		var half := Vector3(p.size[0], p.size[1], p.size[2]) / 2.0
		var box := { "xf": Transform3D(Basis.from_euler(Vector3(p.rot[0], p.rot[1], p.rot[2])), at).affine_inverse(), "box": AABB(-half, half * 2.0) }
		var c: Vector2 = on_screen.call(at)
		for i in range(floori((c.x - half.length()) / CELL), floori((c.x + half.length()) / CELL) + 1):
			for j in range(floori((c.y - half.length()) / CELL), floori((c.y + half.length()) / CELL) + 1):
				if not bins.has(Vector2i(i, j)):
					bins[Vector2i(i, j)] = []
				bins[Vector2i(i, j)].append(box)
	var w := _under()
	var spots := _spots_of_the_cave(w)
	_free(w)
	var hidden: Array = []
	for p: Vector2 in spots:
		var covered := 0
		for y: float in [0.3, 0.75, 1.2, 1.65]:
			var eye := Vector3(p.x, y, p.y)
			var s: Vector2 = on_screen.call(eye)
			covered += int(bins.get(Vector2i(floori(s.x / CELL), floori(s.y / CELL)), []).any(func(q: Dictionary) -> bool:
				return (q.box as AABB).intersects_segment((q.xf as Transform3D) * eye, (q.xf as Transform3D) * (eye + TO_THE_CAMERA * 20.0)) != null))
		if covered > 2:
			hidden.append((p - _room().position))
	return "" if hidden.size() < spots.size() / 100 and not bins.is_empty() else "%d of %d spots hide him: %s" % [hidden.size(), spots.size(), hidden.slice(0, 40)]


func test_the_caves_light_is_kept_until_the_mouth() -> String:
	var off := CaveDress.lit_for(4.0)
	var half := CaveDress.lit_for(2.5)
	var on := CaveDress.lit_for(0.0)
	var areas := {}
	for l: Dictionary in b.lights:
		if _room().has_point(Vector2(l.pos[0], l.pos[2])) and int(l.get("era", 0)) == Era.PAST:
			areas[l.area] = int(areas.get(l.area, 0)) + 1
	if areas != { "cave": CaveDress.LIGHTS.size(), "U": 1 }:
		return "the cave's lights: %s" % [areas]
	return "" if off == 0.0 and half > 0.0 and half < 1.0 and on == 1.0 else "from 4 m %.2f, 2.5 m %.2f, inside %.2f" % [off, half, on]


func test_the_caves_water_is_dipped_only_in_the_light() -> String:
	var w := _under()
	var era: EraWorld = w.era
	var lantern := Lantern.new().setup(b.quest)
	lantern.lamp = "carried"
	lantern.light = "lantern"
	var ctx := { "past": era.lit_at }
	var offers := func(p: Vector2) -> bool: return lantern.near(Vector3(p.x, 0, p.y), ctx).get("prompt", "") == "DIP THE LANTERN"
	var spots := _spots_of_the_cave(w).filter(_room().has_point)
	var wet: Array = spots.filter(offers)
	_dark(w)
	var today: Array = spots.filter(offers)
	_free(w)
	if not today.is_empty():
		return "in today's lab he can dip at %s" % today[0]
	var o := _room().position
	for at: Vector2 in [Vector2(6.6, 12.2), Vector2(20.5, 10.5)]:
		if not wet.any(func(p: Vector2) -> bool: return p.distance_to(o + at) < 1.5):
			return "no water to dip in by %s" % at
	return "" if wet.size() < 0.12 * spots.size() else "the prompt lies over %.0f%% of the floor" % (100.0 * wet.size() / spots.size())
