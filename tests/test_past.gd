extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0
const REEVES_HOUSE := [59.0, 21.0, 67.0, 27.5]
const GIBBET_CAGE := Vector2(6.0, 16.0)
const FIGURES_AT_MOST := 40
const ARROW_Y := 2.0
const PARTS := ["torso", "head", "armUL", "armLL", "armUR", "armLR", "legUL", "legLL", "legUR", "legLR"]
const LANTERN_HALF_W := 0.09
const LANTERN_H := 0.34
const GLASS_MID := Vector3(0, 0.12, 0)
const HEAD_MID := Vector3(0, 0.14, 0)
const TO_THE_CAMERA := 30.0
const NEAR_THE_WELL := 2.5
const GLANCE_AT_MOST := deg_to_rad(20.0)
const OVER_THE_SHOULDER := deg_to_rad(60.0)

var b: MapBuilder
var past: Dictionary


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	past = b.layout.data.past


func _era() -> EraWorld:
	return EraWorld.new().setup(b.full_grid(), {}, b.era_colliders)


func _light(era: EraWorld, at: Vector2) -> void:
	era.lit = true
	era.ring(at, LanternLook.RING_FULL, 1.0)


func _figures(era: EraWorld = null) -> Figures:
	return Figures.new().setup(past, era)


static func _snapshot(f: Figures) -> Array:
	var out: Array = []
	for key: String in f.groups:
		for it: Array in f.groups[key].items:
			out.append(Transform3D() if it.is_empty() else it[0])
	return out


static func _same(a: Array, c: Array) -> bool:
	if a.size() != c.size():
		return false
	for i in a.size():
		if not (a[i] as Transform3D).is_equal_approx(c[i]):
			return false
	return true


func test_every_figure_has_a_pose_a_look_and_a_hold_that_exist() -> String:
	var problems := Figures.problems(past)
	if not problems.is_empty():
		return "; ".join(problems)
	var n := (past.figures as Array).size()
	if n < 30 or n > FIGURES_AT_MOST:
		return "%d figures, want 30 to %d" % [n, FIGURES_AT_MOST]
	for name: String in Figures.POSES:
		var p := Figures.pose(name)
		for part: String in p:
			if part not in ["base", "hip", "lift", "root"] and not PARTS.has(part):
				return "pose '%s' moves a part '%s' no figure has" % [name, part]
	return ""


func test_figures_and_their_fires_are_drawn_inside_the_ring_only() -> String:
	var era := _era()
	var f := _figures(era)
	var err := ""
	if f.groups.is_empty():
		err = "no figures were drawn"
	for key: String in f.groups:
		var node: MultiMeshInstance3D = f.groups[key].node
		if err == "" and node.get_instance_shader_parameter("bh_era") != Vector2(1, 0):
			err = "%s is drawn %s, not inside the ring only" % [node.name, node.get_instance_shader_parameter("bh_era")]
		if err == "" and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			err = "%s casts a shadow out past the ring" % node.name
	var lights := f.find_children("*", "Light3D", true, false)
	if err == "" and lights.size() < 3:
		err = "%d lights among the figures; the reeve's lantern and the hostel's fire want theirs" % lights.size()
	if err == "" and lights.any(func(l: Light3D) -> bool: return l.visible):
		err = "a light of the past burns with the lantern unlit"
	_light(era, Vector2(-43.6, -45.0))
	era.update(DT, Vector3(-43.6, 0, -45.0))
	var fire_lit := lights.filter(func(l: Light3D) -> bool: return l.visible).size()
	if err == "" and fire_lit < 2:
		err = "with the ring on the hostel's corner %d of the fire's lights burn" % fire_lit
	f.free()
	return err


func test_arrows_and_the_dead_pass_through_them() -> String:
	var era := _era()
	var before := era.grid.cols.size()
	var f := _figures(era)
	var err := ""
	if era.grid.cols.size() != before:
		err = "the figures added %d colliders" % (era.grid.cols.size() - before)
	elif not f.find_children("*", "CollisionObject3D", true, false).is_empty():
		err = "a figure has a body arrows would strike"
	for fig: Dictionary in past.figures:
		var at := Figures._v3(fig.at)
		if err != "" or at.y > 0.1 or String(fig.pose) not in ["standing", "walking mid-stride", "striding", "running", "dancing arm up",
				"dancing arm out", "pointing", "arms thrown up", "carrying", "toasting"]:
			continue
		for lit: bool in [false, true]:
			if lit:
				_light(era, Vector2(at.x, at.z))
			if not era.grid.is_clear(at.x, at.z, 0.05) and not b.layout.buildings.values().any(
					func(bd: Dictionary) -> bool: return (bd.rect as Rect2).has_point(Vector2(at.x, at.z))):
				err = "something stands at the %s figure at (%.1f, %.1f), lit %s" % [fig.pose, at.x, at.z, lit]
	f.free()
	return err


func test_one_breath_moves_each_figure_once_and_only_once() -> String:
	var f := _figures()
	var still := _snapshot(f)
	var err := ""
	f.advance(Figures.BREATH_T * 2.0)
	if not _same(still, _snapshot(f)):
		err = "the figures moved without a breath"
	if err == "" and not f.breathe():
		err = "the first breath was refused"
	f.advance(Figures.BREATH_T * 0.5)
	var half := _snapshot(f)
	if err == "" and _same(still, half):
		err = "halfway through the breath nothing has moved"
	f.advance(Figures.BREATH_T * 0.6)
	var after := _snapshot(f)
	if err == "" and _same(half, after):
		err = "the breath stopped halfway"
	f.advance(Figures.BREATH_T)
	if err == "" and not _same(after, _snapshot(f)):
		err = "the figures kept moving after the breath"
	if err == "" and f.breathe():
		err = "a second breath was taken"
	f.advance(Figures.BREATH_T)
	if err == "" and not _same(after, _snapshot(f)):
		err = "a second breath moved them again"
	var fire_light: Light3D = f.fires.filter(func(x: Figures.Fire) -> bool: return x.light != null)[0].light
	if err == "" and fire_light.light_energy > 0.001:
		err = "after the breath the hostel's fire still gives %.2f light" % fire_light.light_energy
	var reeve: Figures.Figure = f.figures.filter(func(x: Figures.Figure) -> bool: return x.thing != null)[0]
	if err == "" and reeve.thing.visible and reeve.thing.position.y > 0.0:
		err = "after the breath the lantern is still above the well's mouth at %.2f m" % reeve.thing.position.y
	f.free()
	return err


func test_the_reeve_lets_a_lit_lantern_fall_into_the_well_glancing_back_at_the_hostel_in_sight_of_the_camera() -> String:
	var f := _figures()
	var reeve: Figures.Figure = f.figures.filter(func(x: Figures.Figure) -> bool: return x.thing != null)[0]
	var well: Dictionary = b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "well")[0]
	var mouth := Vector2(float(well.at[0]), float(well.at[1]))
	var foot := reeve.thing.position
	var fr := Figures.frames(reeve.data, reeve.now)
	var head: Vector3 = (fr.head as Transform3D) * HEAD_MID
	var hands := minf(Figures.hand(reeve.data, "L").y, Figures.hand(reeve.data, "R").y)
	var fire: Vector3 = Figures._v3(past.fires.filter(func(x: Dictionary) -> bool: return x.has("light"))[0].at)
	var heading := func(v: Vector3) -> Vector2: return Vector2(v.x, v.z).normalized()
	var gaze: Vector2 = heading.call((fr.head as Transform3D).basis * Vector3.BACK)
	var body: Vector2 = heading.call(Basis(Vector3.UP, float(reeve.now.yaw)) * Vector3.BACK)
	var err := ""
	if not (reeve.thing.get_node("Glass") as Node3D).visible or (reeve.thing.get_node("GlassDark") as Node3D).visible:
		err = "the reeve's lantern is not lit"
	elif Vector2(foot.x, foot.z).distance_to(mouth) > LanternDress.SHAFT_R - LANTERN_HALF_W:
		err = "the lantern hangs %.2f m from the well's middle, past its mouth" % Vector2(foot.x, foot.z).distance_to(mouth)
	elif foot.y < float(well.h):
		err = "the lantern's foot is %.2f m up, below the rim at %.2f m" % [foot.y, float(well.h)]
	elif hands <= foot.y + LANTERN_H:
		err = "the lantern's top is at his hands, not fallen from them"
	elif absf(gaze.angle_to(heading.call(fire - head))) > GLANCE_AT_MOST:
		err = "he looks %.0f degrees off the burning hostel" % rad_to_deg(absf(gaze.angle_to(heading.call(fire - head))))
	elif absf(gaze.angle_to(body)) < OVER_THE_SHOULDER:
		err = "he looks back only %.0f degrees from where he faces" % rad_to_deg(absf(gaze.angle_to(body)))
	for seen: Array in [["the lantern", foot + GLASS_MID], ["his head", head]]:
		var p: Vector3 = seen[1]
		for piece: Dictionary in b.pieces:
			if err != "" or piece.kind != "obox" or not int(piece.get("era", Era.ALWAYS)) & Era.PAST:
				continue
			var at := Figures._v3(piece.at)
			if Vector2(at.x, at.z).distance_to(mouth) > NEAR_THE_WELL:
				continue
			var xf := Transform3D(Basis.from_euler(Figures._v3(piece.rot)), at)
			if not Hitbox.ray_box(xf, Figures._v3(piece.size) / 2.0, p, p + IsoCamera.view_dir() * TO_THE_CAMERA).is_empty():
				err = "%s is hidden from the camera by a %s box at (%.2f, %.2f, %.2f)" % [seen[0], piece.color, at.x, at.y, at.z]
	f.free()
	return err


func _lantern_in_hand() -> Lantern:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("lantern in hand")
	l.events.clear()
	l.place = "above"
	return l


static func _lines(l: Lantern) -> Array:
	return l.events.filter(func(e: Dictionary) -> bool: return e.kind == "seen").map(func(e: Dictionary) -> String: return e.line)


func test_the_three_sights_raise_their_lines_once_each() -> String:
	var sights: Dictionary = {}
	for s: Dictionary in b.quest.lantern.sights:
		sights[String(s.cue)] = s
	for cue: String in ["lantern_reeve", "lantern_maypole", "lantern_chain"]:
		if not sights.has(cue):
			return "no sight '%s'" % cue
	var l := _lantern_in_hand()
	var peg: Vector3 = sights.lantern_chain.at
	var outside := Vector3(REEVES_HOUSE[0] - 0.8, 0, peg.z)
	l.update(DT, outside)
	if _lines(l).has("lantern_chain"):
		return "the chain was seen through the reeve's wall from outside"
	var walk: Array = [sights.lantern_reeve.at, sights.lantern_maypole.at, Vector3(peg.x + 1.5, 0, peg.z + 1.0)]
	for i in 2:
		for at: Vector3 in walk:
			for k in 10:
				l.update(DT, at)
	var got := _lines(l)
	got.sort()
	if got != ["lantern_chain", "lantern_maypole", "lantern_reeve"]:
		return "walking past them twice raised %s" % [got]
	var dark := Lantern.new().setup(b.quest)
	dark.skip_to("lantern in hand")
	dark.events.clear()
	dark.place = "above"
	dark.fuel = 0.0
	dark.update(DT, sights.lantern_reeve.at)
	if _lines(dark).has("lantern_reeve") and not dark.lit():
		return "the reeve was seen with the lantern dark"
	return ""


func test_a_sight_waits_until_the_past_is_drawn_where_it_stands() -> String:
	var l := _lantern_in_hand()
	var post: Vector3 = (b.quest.lantern.sights as Array).filter(func(s: Dictionary) -> bool: return s.cue == "lantern_maypole")[0].at
	l.update(DT, post, { "past": func(_p: Vector2) -> bool: return false })
	if not _lines(l).is_empty():
		return "he spoke of the maypole while the gibbet still stood there"
	l.update(DT, post, { "past": func(p: Vector2) -> bool: return p == Vector2(post.x, post.z) })
	return "" if _lines(l) == ["lantern_maypole"] else "once the maypole is drawn he said %s" % [_lines(l)]


func test_the_reeves_house_stands_whole_in_the_light_and_a_ruin_outside_it() -> String:
	var era := _era()
	var arrows: Array = [60.5, 65.8].map(func(x: float) -> Array:
		return [Vector3(x, ARROW_Y, REEVES_HOUSE[1] - 1.5), Vector3(x, ARROW_Y, REEVES_HOUSE[1] + 1.5)])
	var stopped := func() -> int:
		return arrows.filter(func(a: Array) -> bool: return not era.grid.ray_segment(a[0], a[1]).is_empty()).size()
	var unlit: int = stopped.call()
	_light(era, Vector2(63.0, 24.0))
	var lit: int = stopped.call()
	if unlit != 0:
		return "unlit, %d arrows at %.1f m struck the reeve's ruin, which stands %.1f m" % [unlit, ARROW_Y, float(_reeves_ruin().h)]
	if lit != arrows.size():
		return "lit, %d of %d arrows passed through the reeve's north wall" % [arrows.size() - lit, arrows.size()]
	if MapBuilder.whole_era(_reeves_ruin()) != Era.PAST:
		return "the reeve's house stands after the quest too (era %d)" % MapBuilder.whole_era(_reeves_ruin())
	return ""


func _reeves_ruin() -> Dictionary:
	for d: Dictionary in b.layout.data.dressing:
		if String(d.kind) == "ruin" and d.has("whole") and MapBuilder._floats(d.rect) == REEVES_HOUSE:
			return d
	return {}


func test_the_gibbets_arm_and_cage_are_gone_in_the_light_and_back_outside_it() -> String:
	var cage := 0
	var bones := 0
	var post := 0
	for p: Dictionary in b.pieces:
		if p.kind != "obox":
			continue
		var at := Vector3(float(p.at[0]), float(p.at[1]), float(p.at[2]))
		var era := int(p.get("era", Era.ALWAYS))
		if era == Era.PAST:
			continue
		if Vector2(at.x, at.z).distance_to(GIBBET_CAGE) < 0.6 and at.y > MapBuilder.CAGE_FLOOR - 0.1 and at.y < MapBuilder.CAGE_TOP + 0.1:
			if era == Era.BEFORE | Era.AFTER:
				cage += 1
			elif era == Era.BEFORE:
				bones += 1
			else:
				return "a piece of the cage at (%.2f, %.2f, %.2f) has era %d" % [at.x, at.y, at.z, era]
		if Vector2(at.x, at.z).distance_to(GIBBET_CAGE + Vector2(MapBuilder.GIBBET_POST, 0)) < 0.05 and at.y < 5.0:
			post += 1
			if era != Era.ALWAYS:
				return "the gibbet's post, the maypole's foot, has era %d" % era
	if cage < 10 or bones < 3 or post != 1:
		return "cage %d pieces, bones %d, post %d" % [cage, bones, post]
	if Era.shown(Era.BEFORE | Era.AFTER, false) != Vector2(0, 1) or Era.shown(Era.BEFORE | Era.AFTER, true) != Vector2(0, 1):
		return "the cage isn't gone in the light and back outside it"
	if Era.shown(Era.BEFORE, true) != Vector2(0, 0):
		return "the bones hang on after the quest"
	return ""


func test_the_whole_ruins_are_named_while_drawn() -> String:
	var era := _era()
	var w := Whereabouts.new(b.layout)
	w.era = era
	var inside := Vector2(63.0, 24.0)
	var unlit := String(w.place_at(inside.x, inside.y).area)
	_light(era, inside)
	var lit := String(w.place_at(inside.x, inside.y).area)
	if lit != "THE REEVE'S HOUSE":
		return "lit inside the reeve's house the place is '%s'" % lit
	if unlit == lit:
		return "unlit the reeve's ruin is still named '%s'" % unlit
	era.ring(inside, 0.0, 0.0)
	if String(w.place_at(inside.x, inside.y).area) != unlit:
		return "the light went out and the reeve's ruin is still named '%s'" % w.place_at(inside.x, inside.y).area
	era.finish()
	var hostel := String(w.place_at(-49.0, -43.0).area)
	if hostel != "THE PILGRIMS' HOSTEL":
		return "the hostel, whole after the quest, is named '%s'" % hostel
	return ""
