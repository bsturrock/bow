extends RefCounted
## Anselm's rooms over the chapel (StudyDress, Study, LakeChart; user, 2026-12-07): the Lady chapel's stair up to
## them, the grille that keeps it till his keys come out of the lab, every room walkable, the chart's three red
## soundings (the combination: different each game, west to east, the chart's own figures), the safe's dials.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


## The stair: its foot in the Lady chapel, walked onto west; up into the dark and out on Anselm's stairhead, clear.
func test_the_stair_up_to_his_rooms() -> String:
	if not b.quest.has("loft") or not b.layout.buildings.has("A"):
		return "no stair, or no rooms"
	var up := Upstairs.new().setup(b.quest, "loft")
	var grid := b.full_grid()
	var zone: Array = up.data.foot_end
	var at := Vector3(float(zone[2]) - 0.4, 0, (float(zone[1]) + float(zone[3])) / 2.0)
	var err := ""
	if not grid.is_clear(at.x, at.z, 0.3):
		err = "nowhere to stand at the stair's foot %s" % at
	elif b.layout.area_at(at.x, at.z) != "C":
		err = "the stair's foot is in '%s'" % b.layout.area_at(at.x, at.z)
	elif up.walk_in(at, Vector2(-4, 0)) != "up":
		err = "walking west onto it: '%s'" % up.walk_in(at, Vector2(-4, 0))
	else:
		up.go("up", at)
		var swapped := Vector3.INF
		for k in 600:
			up.update(1.0 / 60.0)
			for e: Dictionary in up.events:
				if String(e.kind) == "swap":
					swapped = e.at
			up.events.clear()
		var landed: Vector3 = (up.data.high as Array)[-1]
		if not up.up or b.layout.area_at(swapped.x, swapped.z) != "A":
			err = "up %s, came out at %s ('%s')" % [up.up, swapped, b.layout.area_at(swapped.x, swapped.z)]
		elif not grid.is_clear(landed.x, landed.z, 0.3) or b.layout.area_at(landed.x, landed.z) != "A":
			err = "landed at %s: clear %s, in '%s'" % [landed, grid.is_clear(landed.x, landed.z, 0.3), b.layout.area_at(landed.x, landed.z)]
		else:
			var head: Array = up.data.head_zone
			var top := Vector3((float(head[0]) + float(head[2])) / 2.0 - 0.2, 0, (float(head[1]) + float(head[3])) / 2.0)
			if not grid.is_clear(top.x, top.z, 0.3) or up.walk_in(top, Vector2(4, 0)) != "down":
				err = "at the stairhead %s: clear %s, '%s'" % [top, grid.is_clear(top.x, top.z, 0.3), up.walk_in(top, Vector2(4, 0))]
	up.free()
	return err


## Every room up there walkable from the stairhead, and the chart table and the safe stood at from it.
func test_his_rooms_are_walkable() -> String:
	var grid := b.full_grid()
	var a: Dictionary = b.layout.buildings.A
	var o := MapLayout._v2(a.at)
	var start: Vector3 = (b.quest.loft.high as Array)[-1]
	var step := 0.25
	var seen := { Vector2i(roundi(start.x / step), roundi(start.z / step)): true }
	var todo: Array = [Vector2(start.x, start.z)]
	var stood := { "chart": false, "safe": false }
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		var p3 := Vector3(p.x, 0, p.y)
		if Quests._to_rect(b.quest.safe.chart.rect, p3) < Study.REACH:
			stood.chart = true
		if Quests._to_rect(b.quest.safe.rect, p3) < Study.REACH and p.y < float(b.quest.safe.rect[1]):
			stood.safe = true
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var key := Vector2i(roundi(q.x / step), roundi(q.y / step))
			if seen.has(key) or b.layout.area_at(q.x, q.y) != "A" or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[key] = true
			todo.append(q)
	for rm: Array in a.rooms:
		var c := o + Vector2((float(rm[1]) + float(rm[3])) / 2.0, (float(rm[2]) + float(rm[4])) / 2.0)
		var near := false
		for dx in range(-10, 11):
			for dz in range(-10, 11):
				if seen.has(Vector2i(roundi(c.x / step) + dx, roundi(c.y / step) + dz)):
					near = true
		if not near:
			return "can't reach %s" % rm[0]
	if not stood.chart or not stood.safe:
		return "nowhere to stand: %s" % [stood]
	return ""


## The grille: locked, and offered as locked, till Anselm's keys are carried; then E opens it and the stair's free.
func test_the_grille() -> String:
	var st := Study.new().setup(b.quest, null, 5)
	(Engine.get_main_loop() as SceneTree).root.add_child(st)
	var err := ""
	var g: Vector3 = st.data.grille
	var q := st.near(g + Vector3(0.6, 0, 0))
	if st.stair_open() or not String(q.get("prompt", "")).contains("LOCKED GRILLE") or bool(q.get("ok", true)):
		err = "without the keys: open %s, %s" % [st.stair_open(), q]
	st.has_keys = true
	q = st.near(g + Vector3(0.6, 0, 0))
	if err == "" and not bool(q.get("ok", false)):
		err = "with the keys: %s" % [q]
	elif err == "":
		(q.use as Callable).call()
		if not st.stair_open():
			err = "unlocked, still shut"
	st.free()
	return err


## The chart: three marks west to east, well apart, their figures the chart's own depths there, all different, and
## the combination; another game, another.
func test_the_chart_gives_the_combination() -> String:
	var combos := {}
	for sd in 40:
		var p := LakeChart.plan(sd * 7919 + 1)
		var marks: Array = p.marks
		if marks.size() != 3 or (p.combo as Array).size() != 3:
			return "seed %d: %d marks" % [sd, marks.size()]
		for i in 3:
			var m: Dictionary = marks[i]
			if int(m.d) != LakeChart.depth(p, m.p) or int(m.d) != int(p.combo[i]) or LakeChart.rho(p, m.p) >= 0.9:
				return "seed %d: mark %d says %d, the chart %d (rho %.2f)" % [sd, i, int(m.d), LakeChart.depth(p, m.p), LakeChart.rho(p, m.p)]
			if i > 0 and (m.p as Vector2).x - (marks[i - 1].p as Vector2).x < 0.1:
				return "seed %d: marks %d and %d not plainly west to east" % [sd, i - 1, i]
		if int(p.combo[0]) == int(p.combo[1]) or int(p.combo[1]) == int(p.combo[2]) or int(p.combo[0]) == int(p.combo[2]):
			return "seed %d: figures repeat %s" % [sd, p.combo]
		combos[str(p.combo)] = true
	if combos.size() < 30:
		return "only %d combinations in 40 games" % combos.size()
	return ""


## The safe: the dials run round 0..99; wrong, it holds; the chart's figures, it opens.
func test_the_safe_opens_to_the_chart() -> String:
	var st := Study.new().setup(b.quest, null, 77)
	(Engine.get_main_loop() as SceneTree).root.add_child(st)
	var err := ""
	st.dial(0, -1)
	if int(st.dials[0]) != 99:
		err = "0 back one: %d" % st.dials[0]
	st.dial(0, 1)
	if err == "" and st.try_open():
		err = "opened on 0 0 0 (the combination %s)" % [st.combo]
	for i in 3:
		st.dial(i, int(st.combo[i]))
	if err == "" and st.dials != st.combo:
		err = "dialled %s for %s" % [st.dials, st.combo]
	if err == "" and (not st.try_open() or not st.opened):
		err = "the right figures didn't open it"
	var q := st.near(st.data.at + Vector3(0, 0, -0.8))
	if err == "" and String(q.get("prompt", "")).contains("SAFE"):
		err = "the safe offered still, open: %s" % [q]
	st.free()
	return err
