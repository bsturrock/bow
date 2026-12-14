extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const HOSTEL := [-54.0, -46.0, -44.0, -40.0]
const WHOLE := Era.PAST | Era.AFTER
const REEVES_HOUSE := Rect2(59, 21, 8, 6.5)
const SQUARE := Rect2(-12, 12, 26, 19)
const TAPROOM := Rect2(28, 0, 17, 20)
const INN_SIGN := Rect2(36.5, 20, 1.4, 2)
const LINEN_STORE := Rect2(-43, 151.5, 5, 8.5)
const STEP := 0.05
const DT := 1.0 / 60.0
const PACES := { "a walk": Player.WALK, "a sprint": Player.SPRINT, "a Stride sprint": Player.SPRINT * Buffs.STRIDE_SPRINT }
const FULL := EraWorld.LIGHT_R
const SMALLEST := LanternLook.RING_LOW - LanternLook.GUTTER * 0.5

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func test_the_era_table() -> String:
	var table := [
		[0, false, Vector2(1, 1)], [0, true, Vector2(1, 1)],
		[Era.PAST, false, Vector2(1, 0)], [Era.PAST, true, Vector2(1, 0)],
		[Era.BEFORE | Era.AFTER, false, Vector2(0, 1)], [Era.BEFORE | Era.AFTER, true, Vector2(0, 1)],
		[Era.BEFORE, false, Vector2(0, 1)], [Era.BEFORE, true, Vector2(0, 0)],
		[WHOLE, false, Vector2(1, 0)], [WHOLE, true, Vector2(1, 1)],
		[Era.AFTER, false, Vector2(0, 0)], [Era.AFTER, true, Vector2(0, 1)],
	]
	for row: Array in table:
		var got := Era.shown(row[0], row[1])
		if got != row[2]:
			return "tag %d done %s: (inside, outside) %s, want %s" % [row[0], row[1], got, row[2]]
	if Era.meet(Era.BEFORE, WHOLE) or not Era.meet(0, Era.PAST) or not Era.meet(Era.AFTER, WHOLE):
		return "which eras are drawn together is wrong"
	return ""


static func _wall(tag: int) -> Dictionary:
	return { "type": "box", "min": [-2.0, 4.0], "max": [2.0, 4.6], "h": 2.0, "kind": "stone", "era": tag }


static func _world(tag: int) -> EraWorld:
	var w := _wall(tag)
	var grid := WorldGrid.new([w] if Era.in_present(w) else [])
	grid.bounds = Rect2(-20, -20, 40, 40)
	return EraWorld.new().setup(grid, {}, [] if Era.in_present(w) else [w])


static func _walk_north(era: EraWorld, lit: bool) -> float:
	era.lit = lit
	var p := Vector3.ZERO
	for i in 200:
		era.update(1.0 / 60.0, p)
		p = era.grid.resolve(p + Vector3(0, 0, STEP), Player.RADIUS)
	return p.z


func test_a_before_blocker_stops_him_unlit_and_lets_him_through_lit() -> String:
	var dark := _walk_north(_world(Era.BEFORE), false)
	var lit := _walk_north(_world(Era.BEFORE), true)
	if dark > 4.0 - Player.RADIUS + 0.01:
		return "unlit he got to z %.2f, past the rubble at 4" % dark
	if lit < 6.0:
		return "lit he stopped at z %.2f; the rubble isn't there in the light" % lit
	return ""


func test_a_past_solid_lets_him_through_unlit_and_stops_him_lit() -> String:
	var dark := _walk_north(_world(Era.PAST), false)
	var lit := _walk_north(_world(Era.PAST), true)
	if dark < 6.0:
		return "unlit he stopped at z %.2f on a wall that stands only in the past" % dark
	if lit > 4.0 - Player.RADIUS + 0.01:
		return "lit he got to z %.2f through the past's wall" % lit
	return ""


static func _open_ground() -> EraWorld:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-200, -200, 400, 400)
	return EraWorld.new().setup(grid, {}, [])


static func _stand(era: EraWorld, at: Vector3, secs: float) -> void:
	for i in roundi(secs / DT):
		era.update(DT, at)


static func _lit_up(reach := FULL) -> EraWorld:
	var era := _open_ground()
	era.lit = true
	era.reach = reach
	_stand(era, Vector3.ZERO, 2.0)
	return era


static func _there_and_back(pace: float, i: int) -> float:
	var turns := pingpong(float(i) * DT, 4.0)
	return pace * turns


func test_between_pulses_the_past_stands_still_and_a_pulse_repaints_it_round_him() -> String:
	var era := _lit_up()
	while era.since > 0.0:
		era.update(DT, Vector3.ZERO)
	_stand(era, Vector3.ZERO, 1.0)
	var at := Vector3(2.5, 0, 0)
	_stand(era, at, 0.5)
	var behind := Vector2(-5.0, 0)
	var ahead := Vector2(7.5, 0)
	if era.centre != Vector2.ZERO or not era.lit_at(behind) or era.lit_at(ahead):
		return "he walked 2.5 m between pulses: centre %s, the past behind him %s, ahead %s" % [era.centre, era.lit_at(behind), era.lit_at(ahead)]
	var order: Array = []
	for i in roundi(EraWorld.PULSE_T / DT):
		era.update(DT, at)
		if era.lit_at(Vector2(6.0, 0)) and not order.has("near"):
			order.append("near")
		if era.lit_at(ahead) and not order.has("ahead"):
			order.append("ahead")
		if not era.lit_at(behind) and not order.has("behind"):
			order.append("behind")
	if order != ["near", "ahead", "behind"]:
		return "the pulse from 2.5 m on reached %s, want 3.5 m ahead, then 5 m ahead, then 7.5 m behind" % [order]
	return "" if era.centre == Vector2(2.5, 0) else "the past stands round %s, not him" % era.centre


func test_lit_the_past_is_always_under_him_at_any_pace() -> String:
	for reach: float in [FULL, SMALLEST]:
		for pace: String in PACES:
			for back: bool in [false, true]:
				var era := _lit_up(reach)
				for i in 1200:
					var x := _there_and_back(PACES[pace], i) if back else float(PACES[pace]) * DT * i
					era.update(DT, Vector3(x, 0, 0))
					if not era.lit_at(Vector2(x, 0)):
						return "reach %.2f, %s%s: the present is under him %.2f m on, the pulse %.2f m off" % [reach, pace,
							" and back" if back else "", x, era.centre.distance_to(Vector2(x, 0))]
	return ""


func test_lit_every_blocker_of_the_present_opens_before_he_touches_it() -> String:
	for pace: String in PACES:
		for back: bool in [false, true]:
			var blockers: Array = []
			for k in 40:
				var x := 6.0 + 2.3 * k
				blockers.append({ "type": "box", "min": [x, -2.0], "max": [x + 0.5, 2.0], "h": 2.0, "kind": "stone", "era": Era.BEFORE })
			var grid := WorldGrid.new(blockers)
			grid.bounds = Rect2(-200, -200, 400, 400)
			var era := EraWorld.new().setup(grid, {}, [])
			era.lit = true
			_stand(era, Vector3.ZERO, 2.0)
			for i in 900:
				var x := _there_and_back(PACES[pace], i) if back else float(PACES[pace]) * DT * i
				if not era.grid.is_clear(x, 0.0, Player.RADIUS):
					return "at %s%s he runs into a blocker at %.2f m" % [pace, " and back" if back else "", x]
				era.update(DT, Vector3(x, 0, 0))
	return ""


func _beats(pace: float, secs: float) -> int:
	var era := _lit_up()
	var n := 0
	var last := era.since
	for i in roundi(secs / DT):
		era.update(DT, Vector3(pace * DT * i, 0, 0))
		if era.since < last:
			n += 1
		last = era.since
	return n


func test_standing_still_it_beats_every_two_and_a_half_seconds_and_quickens_as_he_goes() -> String:
	var still := _beats(0.0, 24.0)
	var walking := _beats(Player.WALK, 24.0)
	var sprinting := _beats(Player.SPRINT, 24.0)
	if absi(still - roundi(24.0 / EraWorld.PULSE_T)) > 1:
		return "standing 24 s it beat %d times" % still
	return "" if still < walking and walking < sprinting else "beats in 24 s: still %d, walking %d, sprinting %d" % [still, walking, sprinting]


func _reaches(era: EraWorld, at: Vector3, p: Vector2) -> float:
	var t := 0.0
	while not era.lit_at(p) and t < 5.0:
		era.update(DT, at)
		t += DT
	return t


func test_lighting_up_the_first_wave_runs_out_slowly_from_the_lantern() -> String:
	var first := _open_ground()
	first.lit = true
	var near := _reaches(first, Vector3.ZERO, Vector2(1.5, 0))
	var far := near + _reaches(first, Vector3.ZERO, Vector2(5.0, 0))
	if near < 0.1 or far < 2.0 * near:
		return "from dark the past reached 1.5 m in %.2f s and 5 m in %.2f s" % [near, far]
	_stand(first, Vector3.ZERO, 2.0)
	while first.since > 0.0:
		first.update(DT, Vector3(2.0, 0, 0))
	var later := _reaches(first, Vector3(2.0, 0, 0), Vector2(7.0, 0))
	return "" if later < 0.7 * far else "the first wave took %.2f s to 5 m, a later one %.2f s" % [far, later]


func test_put_out_and_lit_again_on_the_run_the_light_answers_at_once_and_keeps_ahead_of_him() -> String:
	for dark: float in [0.05, 0.1, 0.3, 1.0]:
		for pace: String in PACES:
			var era := _lit_up()
			var x := 0.0
			for i in roundi(dark / DT):
				era.lit = false
				x += PACES[pace] * DT
				era.update(DT, Vector3(x, 0, 0))
			era.lit = true
			var answered := INF
			for i in 300:
				x += PACES[pace] * DT
				era.update(DT, Vector3(x, 0, 0))
				if era.since == 0.0:
					answered = minf(answered, i * DT)
				if i * DT >= 0.2 and not era.lit_at(Vector2(x, 0)):
					return "out for %.2f s at %s, %.2f s after lighting the present is under him" % [dark, pace, i * DT]
			if answered > 0.2:
				return "out for %.2f s at %s, its first pulse left %.2f s after lighting" % [dark, pace, answered]
	return ""


func test_put_out_and_lit_again_standing_still_the_past_answers_at_once() -> String:
	for burned: float in [0.1, 0.3, 0.6, 3.0]:
		for dark: float in [0.1, 0.3, 0.6, 1.0]:
			var era := _open_ground()
			era.lit = true
			_stand(era, Vector3.ZERO, burned)
			era.lit = false
			_stand(era, Vector3.ZERO, dark)
			era.lit = true
			var under := _reaches(era, Vector3.ZERO, Vector2(0.3, 0))
			if under > 0.2:
				return "lit %.1f s, out %.1f s, lit again: the present stayed under him for %.2f s" % [burned, dark, under]
	return ""


func test_put_out_in_the_middle_of_a_wave_the_past_only_closes() -> String:
	for burned: float in [0.1, 0.3, 0.6, 1.0]:
		var era := _open_ground()
		era.lit = true
		_stand(era, Vector3.ZERO, burned)
		var widest := era.radius + EraWorld.FIRST_WAVE * DT
		era.lit = false
		for i in 60:
			era.update(DT, Vector3.ZERO)
			if era.radius > widest:
				return "put out after %.1f s at %.2f m, the past still grew to %.2f m" % [burned, widest, era.radius]
		if era.radius > 0.0:
			return "a second after it went out the past is %.2f m wide" % era.radius
	return ""


func test_the_light_shrinks_at_once_and_grows_back_on_a_pulse() -> String:
	var era := _lit_up()
	while era.since > 0.0:
		era.update(DT, Vector3.ZERO)
	_stand(era, Vector3.ZERO, 1.0)
	var edge := Vector2(5.0, 0)
	era.reach = 4.5
	era.update(DT, Vector3.ZERO)
	if era.lit_at(edge):
		return "the light sank to 4.5 m and the past still shows at 5 m"
	era.reach = FULL
	era.update(DT, Vector3.ZERO)
	if era.lit_at(edge):
		return "the light grew back without a pulse"
	_stand(era, Vector3.ZERO, EraWorld.PULSE_T)
	if not era.lit_at(edge):
		return "the next pulse didn't push the light back out"
	era.reach = 2.5
	era.update(DT, Vector3.ZERO)
	era.reach = FULL
	era.update(DT, Vector3.ZERO)
	return "" if era.since == 0.0 else "fresh oil in a light sunk to 2.5 m waits %.1f s for its pulse" % (EraWorld.PULSE_T - era.since)


func test_carried_off_somewhere_else_it_lights_up_there_and_leaves_nothing_behind() -> String:
	var era := _lit_up()
	var there := Vector3(60, 0, 163)
	_stand(era, there, 0.1)
	if era.lit_at(Vector2.ZERO):
		return "the past still stands where he left"
	_stand(era, there, 2.0)
	return "" if era.lit_at(Vector2(there.x + 5.0, there.z)) and era.centre == Vector2(there.x, there.z) else "the past didn't come up round him there"


func test_the_lanterns_light_kicks_with_each_pulse_and_never_jumps() -> String:
	var look := LanternLook.new()
	look.era = _lit_up()
	var last := look.beat()
	var most := 0.0
	var top := 0.0
	var leaves := 0.0
	for i in 600:
		look.era.update(DT, Vector3(Player.SPRINT * DT * i if i > 300 else 0.0, 0, 0))
		if look.era.since == 0.0:
			leaves = look.beat()
		if absf(look.era.since - EraWorld.KICK_T) < DT:
			top = look.beat() - leaves
		most = maxf(most, absf(look.beat() - last))
		last = look.beat()
	look.free()
	if most > LanternLook.BEAT * 0.6:
		return "the lantern's light jumped by %.3f in a frame" % most
	return "" if top > LanternLook.BEAT * 0.5 else "the lantern's light rose only %.3f as a pulse left" % top


func test_the_shaders_edge_is_the_worlds() -> String:
	return "" if BhMat.HEADER.contains("BH_RING_EDGE = %s;" % EraWorld.EDGE) else "the shader's dithered edge isn't EraWorld.EDGE"


func test_finish_makes_the_after_world_solid_and_drawn() -> String:
	var after := _wall(Era.AFTER)
	var before := { "type": "box", "min": [-2.0, -4.6], "max": [2.0, -4.0], "h": 2.0, "kind": "stone", "era": Era.BEFORE }
	var grid := WorldGrid.new([before])
	grid.bounds = Rect2(-20, -20, 40, 40)
	var shown := MeshInstance3D.new()
	var gone := MeshInstance3D.new()
	var era := EraWorld.new().setup(grid, { Era.AFTER: [shown], Era.BEFORE: [gone] }, [after])
	var rebuilt: Array = []
	era.on_present_change = func(r: Rect2) -> void: rebuilt.append(r)
	var err := ""
	if shown.get_instance_shader_parameter("bh_era") != Vector2(0, 0) or gone.get_instance_shader_parameter("bh_era") != Vector2(0, 1):
		err = "before the end: after %s, before %s" % [shown.get_instance_shader_parameter("bh_era"), gone.get_instance_shader_parameter("bh_era")]
	era.finish()
	var north := Vector3(0, 0, 3.0)
	var south := Vector3(0, 0, -3.0)
	if err == "" and shown.get_instance_shader_parameter("bh_era") != Vector2(0, 1):
		err = "after the end the AFTER piece is drawn %s outside the ring" % shown.get_instance_shader_parameter("bh_era")
	elif err == "" and gone.get_instance_shader_parameter("bh_era") != Vector2(0, 0):
		err = "after the end the BEFORE piece is still drawn %s" % gone.get_instance_shader_parameter("bh_era")
	elif err == "" and grid.is_clear(0, 4.3, Player.RADIUS):
		err = "the AFTER wall isn't solid"
	elif err == "" and not grid.is_clear(0, -4.3, Player.RADIUS):
		err = "the BEFORE wall is still solid"
	elif err == "" and rebuilt.size() != 2:
		err = "the dead's nav was told of %d changes, want 2" % rebuilt.size()
	elif err == "" and grid.resolve(north + Vector3(0, 0, 1.2), Player.RADIUS).z > 4.0:
		err = "walked through the AFTER wall"
	elif err == "" and grid.resolve(south + Vector3(0, 0, -1.2), Player.RADIUS).z > -4.0:
		err = "the BEFORE wall still stops him"
	shown.free()
	gone.free()
	return err


func test_the_deads_nav_keeps_to_the_present_when_the_light_changes() -> String:
	var era := _world(Era.BEFORE)
	var nav := Nav.new(era.grid, era.grid.bounds)
	var blocked := nav.blocked.duplicate()
	var edges := nav.edges.duplicate()
	era.lit = true
	for i in 60:
		era.update(1.0 / 60.0, Vector3(0, 0, 1.0))
	if era.grid.is_clear(0, 4.3, Player.RADIUS) == false:
		return "the light didn't take the rubble away for him"
	if nav.blocked != blocked or nav.edges != edges:
		return "the dead's nav changed with the light"
	nav.update(0, 0)
	if nav.dist_at(0, 6) < Nav.FAR and nav.dist_at(0, 6) <= 6:
		return "the dead path straight through the rubble the light hides"
	return ""


func _a_ruin_wall(c: Dictionary) -> bool:
	var m := EraWorld.rect_of(c).get_center()
	return int(c.get("era", 0)) == Era.BEFORE and c.kind == "stone" and float(c.h) < 3.0 and _in_hostel(m.x, m.y)


func test_the_whole_hostel_stands_on_the_ruins_walls() -> String:
	var ruin := b.colliders.filter(_a_ruin_wall)
	var whole := b.era_colliders.filter(func(c: Dictionary) -> bool: return int(c.get("era", 0)) == WHOLE and c.kind == "building")
	var key := func(c: Dictionary) -> String: return "%.2f %.2f %.2f %.2f" % [c.min[0], c.min[1], c.max[0], c.max[1]]
	var a: Array = ruin.map(key)
	var w: Array = whole.map(key)
	a.sort()
	w.sort()
	if a.size() != 5 or a != w:
		return "ruin walls %s, whole walls %s" % [a, w]
	for c: Dictionary in b.colliders:
		if int(c.get("era", 0)) & Era.PAST and not (int(c.era) & Era.BEFORE):
			return "a collider of the past stands in the present: %s" % c
	if int(b.roofs.hostel.get("era", 0)) != WHOLE or Era.in_present(b.roofs.hostel):
		return "the hostel's roof has era %s" % b.roofs.hostel.get("era", 0)
	return ""


func test_inside_the_whole_hostel_its_roof_goes_and_front_walls_drop() -> String:
	var m := MapMeshes.build(b)
	var err := ""
	var cut: Array = m.occ_nodes.get("hostel", [])
	if cut.is_empty() or not m.roof_nodes.has("hostel") or not m.roof_nodes.hostel.has("node"):
		err = "the hostel has %d dropping wall meshes, roof %s" % [cut.size(), m.roof_nodes.has("hostel")]
	elif not cut.all(func(n: Node) -> bool: return (m.era_nodes.get(WHOLE, []) as Array).has(n)):
		err = "a dropping wall of the hostel isn't drawn by era"
	elif not (m.era_nodes.get(WHOLE, []) as Array).has(m.roof_nodes.hostel.node):
		err = "the hostel's roof isn't drawn by era"
	elif (m.era_nodes.get(Era.BEFORE, []) as Array).is_empty():
		err = "the ruin isn't drawn by era"
	m.root.free()
	if err != "":
		return err
	var o := Occlusion.new().setup(b.occluders, [], null, {})
	var inside := Vector3(-49.0, 0, -43.0)
	for i in 30:
		o.update(1.0 / 60.0, inside, IsoCamera.view_dir())
	if not o.roof_off("hostel"):
		return "standing in the hostel its roof stays on"
	if o.cut_for("hostel") > 1.0:
		return "standing in the hostel its front walls stay up (cut %.2f)" % o.cut_for("hostel")
	for r: Dictionary in o.rooms:
		if r.occ == "hostel":
			return "the hostel darkens rooms, which would dim the ruin in the present"
	return ""


func test_only_what_the_years_changed_has_an_era() -> String:
	var r := func(a: Array) -> Rect2: return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])
	var places := {
		"the watch post": r.call([-14.5, 47.6, -8.5, 53.6]).grow(1.5),
		"the burnt house": r.call([-20, 16, -14, 21.5]).grow(1.5),
		"the eel catcher's house": r.call([-10, -8, 2, -2]).grow(1.5),
		"the shrine's glade": r.call([-53, 43, -39, 53]),
		"the lab": b.layout.buildings.X.rect,
		"the lab's door": r.call([13, 130, 22, 150]),
		"the graveyard's bell": r.call([53, -5, 55, -3]),
		"the inn's cellar": b.layout.buildings.D.rect,
		"the relic": b.layout.buildings.C.rect,
		"the orchard": r.call([-53, 0, -23, 46]),
		"the lake crash": Rect2(-32, -84, 34, 36),
		"the hostel": Rect2(HOSTEL[0], HOSTEL[1], HOSTEL[2] - HOSTEL[0], HOSTEL[3] - HOSTEL[1]).grow(1.5),
		"the Reeve's Way": b.layout.buildings.R.rect,
		"the attic": b.layout.buildings.T.rect,
		"the linen store": LINEN_STORE,
		"the reeve's house": REEVES_HOUSE.grow(1.0),
		"the square": SQUARE,
		"the taproom": TAPROOM,
		"the inn's sign": INN_SIGN,
	}
	var ways: Array = b.quest.power.pipes.map(func(l: Dictionary) -> Array: return l.pts)
	var lines: Array = b.layout.data.dressing.filter(func(d: Dictionary) -> bool: return d.kind == "deadtree").map(
		func(d: Dictionary) -> Array: return [Vector3(d.at[0], 0, d.at[1])]) + ways + [[b.quest.power.engine]]
	var by_a_line := func(at: Vector2) -> bool:
		return lines.any(func(pts: Array) -> bool: return pts.any(func(p: Vector3) -> bool: return Vector2(p.x, p.z).distance_to(at) < 4.5))
	var strays := {}
	for p: Dictionary in b.pieces:
		if not p.has("era") or p.era == Era.ALWAYS or p.kind in ["tree", "fruit_tree", "stump"]:
			continue
		var at := MapBuilder._centre(p)
		if not places.values().any(func(r: Rect2) -> bool: return r.has_point(at)) and p.kind != "path" and not by_a_line.call(at):
			var k := "%s in %s era %d round %s" % [p.kind, p.group, p.era, at.snapped(Vector2(8, 8))]
			strays[k] = int(strays.get(k, 0)) + 1
	return "" if strays.is_empty() else "away from %s: %s" % [", ".join(places.keys()), strays]


static func _lit_over_the_wall(tag: int) -> EraWorld:
	var era := _world(tag)
	era.lit = true
	for i in 60:
		era.update(1.0 / 60.0, Vector3(0, 0, 1.0))
	return era


func test_every_rebuild_of_the_deads_map_reads_the_present_in_the_light() -> String:
	for tag: int in [Era.BEFORE, Era.PAST]:
		var dark := _world(tag)
		var want_nav := Nav.new(dark.grid, dark.grid.bounds)
		var want_sight := Occlusion.new().setup({}, [], dark.grid).sight
		var era := _lit_over_the_wall(tag)
		if era.grid.is_clear(0, 4.3, 0.1) == (tag == Era.BEFORE) == false:
			return "tag %d: the light didn't change the wall for him" % tag
		var nav := Nav.new(era.grid, era.grid.bounds, 1.0, era.present)
		nav.rebuild()
		if nav.blocked != want_nav.blocked or nav.edges != want_nav.edges:
			return "tag %d: the dead's nav rebuilt in the light reads the past" % tag
		nav.rebuild_rect(Rect2(-3, 3, 6, 2))
		if nav.blocked != want_nav.blocked or nav.edges != want_nav.edges:
			return "tag %d: a gate's renav in the light reads the past" % tag
		var patrol := Nav.new(era.grid, era.grid.bounds, 2.0, nav.present)
		var want_patrol := Nav.new(dark.grid, dark.grid.bounds, 2.0)
		if patrol.blocked != want_patrol.blocked:
			return "tag %d: the gaoler's patrol nav made in the light reads the past" % tag
		var o := Occlusion.new().setup({}, [], _world(tag).grid)
		var lit_o := _lit_over_the_wall(tag)
		o.grid = lit_o.grid
		o.present = lit_o.present
		o.rebuild_sight()
		if o.sight != want_sight:
			return "tag %d: the sight map rebuilt in the light reads the past" % tag
		if era.grid.is_clear(0, 4.3, 0.1) != (tag == Era.BEFORE):
			return "tag %d: the light wasn't put back after the rebuild" % tag
	return ""


func test_a_light_with_an_era_burns_only_where_its_era_is_shown() -> String:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-20, -20, 40, 40)
	var era := EraWorld.new().setup(grid, {}, [])
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 0.7, 2)
	var feast := OmniLight3D.new()
	feast.position = Vector3(0, 2, -2)
	era.add_light(fire, Era.BEFORE)
	era.add_light(feast, Era.PAST)
	var err := ""
	if not fire.visible or feast.visible:
		err = "unlit: the squatters' fire %s, the past's lamp %s" % [fire.visible, feast.visible]
	era.lit = true
	for i in 60:
		era.update(1.0 / 60.0, Vector3.ZERO)
	if err == "" and (fire.visible or not feast.visible):
		err = "in the ring: the squatters' fire %s, the past's lamp %s" % [fire.visible, feast.visible]
	for i in 60:
		era.update(1.0 / 60.0, Vector3(15, 0, 0))
	if err == "" and (not fire.visible or feast.visible):
		err = "the ring walked away: the squatters' fire %s, the past's lamp %s" % [fire.visible, feast.visible]
	era.lit = false
	era.finish()
	for i in 60:
		era.update(1.0 / 60.0, Vector3.ZERO)
	if err == "" and fire.visible:
		err = "the squatters' fire burns after the quest"
	fire.free()
	feast.free()
	return err


static func _in_hostel(x: float, z: float) -> bool:
	return Rect2(HOSTEL[0], HOSTEL[1], HOSTEL[2] - HOSTEL[0], HOSTEL[3] - HOSTEL[1]).has_point(Vector2(x, z))


func test_the_squatters_fire_and_the_ruins_stack_belong_to_the_present() -> String:
	var fire: Array = []
	for l: Dictionary in b.lights:
		if _in_hostel(float(l.pos[0]), float(l.pos[2])):
			fire.append(l)
	if fire.size() != 1 or int(fire[0].get("era", 0)) != Era.BEFORE:
		return "the lights in the hostel: %s" % [fire]
	var eras: Array = []
	for c: Dictionary in b.colliders + b.era_colliders:
		var m := EraWorld.rect_of(c).get_center()
		if c.kind == "stone" and float(c.h) > 3.0 and _in_hostel(m.x, m.y):
			eras.append(int(c.get("era", 0)))
	eras.sort()
	if eras != [Era.BEFORE, WHOLE]:
		return "the hostel's stacks have eras %s, want the ruin's BEFORE and the whole one's PAST|AFTER" % [eras]
	var tall := 0
	for p: Dictionary in b.pieces:
		if p.kind == "obox" and int(p.get("era", 0)) == WHOLE and float(p.size[1]) > 3.0:
			tall += 1
			if String(p.get("occ", "")) != "hostel":
				return "the whole hostel's stack doesn't drop with its east wall"
	return "" if tall > 0 else "the whole hostel has no stack"
