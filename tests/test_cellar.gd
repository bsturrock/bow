extends RefCounted
## The Drowned Lantern's cellar: its doors round the back on the graveyard side, the trip down and up, the
## pipe that only glows with the mill's power; and the inn moved up against the graveyard.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func test_doors_are_round_the_back_and_the_stair_below() -> String:
	var c: Dictionary = b.quest.get("cellar", {})
	if c.is_empty():
		return "no cellar"
	var l := b.layout
	var top: Vector3 = c.top
	var foot: Vector3 = c.foot
	if l.area_at(top.x, top.z) != "G":
		return "the doors open onto '%s', not the graveyard" % l.area_at(top.x, top.z)
	if l.area_at(foot.x, foot.z) != "D":
		return "the stair's foot is in '%s'" % l.area_at(foot.x, foot.z)
	var grid := b.full_grid()
	for p: Vector3 in [top, foot]:
		if not grid.is_clear(p.x, p.z, 0.35):
			return "nowhere to stand at %s" % p
	return ""


func test_walk_down_and_back_up() -> String:
	var ce := Cellar.new().setup(b.quest, null)
	var err := ""
	var top: Vector3 = ce.data.top
	var toward := Vector2(4.0, 0.0)   # east, into the doors
	var n := ce.near(top)
	if n.is_empty() or String(n.prompt) != "OPEN THE CELLAR DOORS":
		err = "at the doors: %s" % [n]
	elif ce.walk_in(top, toward) != "":
		err = "walked in through shut doors"
	else:
		(n.use as Callable).call()
		var by := Vector3(float(ce.data.hatch[0]) - 0.45, 0, top.z)
		if not ce.near(by).is_empty() or ce.walk_in(by, Vector2.ZERO) != "" or ce.walk_in(by, -toward) != "":
			err = "open: a prompt, or in without walking into it"
		elif ce.walk_in(by, toward) != "down":
			err = "walking into the open doors: not down"
		else:
			ce.go("down", by)
			var swapped: Vector3 = Vector3.INF
			var black := 0.0
			var lowest := 0.0
			var k := 0
			while ce.busy() and k < 600:
				ce.update(1.0 / 60.0)
				black = maxf(black, ce.dark())
				if ce.busy():
					lowest = minf(lowest, ce.pose().y) if not ce.below else lowest
				for e: Dictionary in ce.events:
					if String(e.kind) == "swap":
						swapped = e.at
				ce.events.clear()
				k += 1
			if not ce.below or swapped.y < 1.0 or black < 0.9 or ce.dark() > 0.0 or ce.under() != 1.0 or lowest > -0.7:
				err = "below %s, came in at %s, black %.2f, down to %.2f" % [ce.below, swapped, black, lowest]
			elif k / 60.0 > 2.0:
				err = "%.1f s down the stair" % (k / 60.0)
			else:
				var foot: Vector3 = ce.data.foot
				if ce.walk_in(foot, Vector2(4.0, 0)) != "" or ce.walk_in(foot, Vector2(-4.0, 0)) != "up":
					err = "at the foot: '%s' walking west" % ce.walk_in(foot, Vector2(-4.0, 0))
				else:
					ce.go("up", foot)
					for j in 300:
						ce.update(1.0 / 60.0)
					if ce.below or ce.under() != 0.0 or ce.busy():
						err = "didn't come back up"
	ce.free()
	return err


func test_pipe_glows_only_with_the_mill_running() -> String:
	var ce := Cellar.new().setup(b.quest, null)
	var err := ""
	if (ce.data.get("glow", []) as Array).is_empty():
		err = "no glow in the pipe"
	for k in 60:
		ce.update(0.1)
	if err == "" and ce.glow > 0.0:
		err = "glows without power: %.2f" % ce.glow
	ce.powered = true
	for k in 60:
		ce.update(0.1)
	if err == "" and ce.glow < 1.0:
		err = "powered, glow %.2f" % ce.glow
	for lt: Dictionary in b.lights:
		if String(lt.get("area", "")) == Cellar.PIPE and b.layout.area_at(float(lt.pos[0]), float(lt.pos[2])) != "D":
			err = "a pipe light outside the cellar"
	ce.free()
	return err


## Underground is laid out under what's over it (the lift's `under`: the same x, z + 160): the cellar under the
## inn, the Undercroft under the chapel, the passage under the graveyard.
func test_underground_lies_under_what_is_over_it() -> String:
	var off: Vector2 = MapLayout._v2(b.layout.data.lift.under)
	for pair: Array in [["D", "I"], ["U", "C"], ["P", "G"]]:
		var r: Rect2 = b.layout.buildings[pair[0]].rect
		for p: Vector2 in [r.get_center()]:
			var up := p - off
			var a := b.layout.area_at(up.x, up.y)
			if a != pair[1] and not (pair[0] == "U" and a == "K") and not (pair[0] == "P" and a in ["C", "I"]):
				return "%s at %s is under '%s'" % [pair[0], p, a]
	return ""


func test_inn_sits_against_the_graveyard() -> String:
	var r: Rect2 = b.layout.buildings["I"].rect
	if r.position.y > 0.01:
		return "the inn's north wall at z %.1f" % r.position.y
	var wake := b.layout.door_world("I", 5)
	if b.layout.area_at(wake.x, wake.y - 1.0) != "G":
		return "the wake door opens onto '%s'" % b.layout.area_at(wake.x, wake.y - 1.0)
	return ""


func _quests() -> Quests:
	var gates := Gates.new()
	var grid := WorldGrid.new(b.colliders.duplicate())
	var box: Dictionary = b.world().box
	grid.bounds = Rect2(box.x0, box.z0, float(box.x1) - float(box.x0), float(box.z1) - float(box.z0))
	gates.setup(b.gates, grid, false)
	return Quests.new().setup(b.quest, gates, null, null)


## Whether he can walk from the cellar's stair foot to the Undercroft's lift well (0.25 m steps, 0.3 m about him).
func _walks_through(grid: WorldGrid) -> bool:
	var start: Vector3 = b.quest.cellar.foot
	var goal: Vector3 = b.quest.lift.bottom
	var step := 0.25
	var key := func(x: float, z: float) -> Vector2i: return Vector2i(roundi(x / step), roundi(z / step))
	var seen := { key.call(start.x, start.z): true }
	var todo: Array = [Vector2(start.x, start.z)]
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		if p.distance_to(Vector2(goal.x, goal.z)) < 1.5:
			return true
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var k: Vector2i = key.call(q.x, q.y)
			if seen.has(k) or b.layout.area_at(q.x, q.y) not in ["D", "P", "U"] or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[k] = true
			todo.append(q)
	return false


func test_the_old_passage_is_bricked_at_both_ends() -> String:
	var q := _quests()
	var err := ""
	if q.bricks.size() != 2:
		err = "%d bricked ends" % q.bricks.size()
	else:
		var ins: Array = q.bricks.map(func(g: Dictionary) -> String: return String(g.building))
		ins.sort()
		if ins != ["D", "U"]:
			err = "bricked ends in %s" % [ins]
		for g: Dictionary in q.bricks:   # each between its own room and the passage
			var at: Vector2 = g.at
			var n := Vector2(1, 0) if String(g.axis) == "z" else Vector2(0, 1)
			var sides := [b.layout.area_at((at + n * 0.6).x, (at + n * 0.6).y), b.layout.area_at((at - n * 0.6).x, (at - n * 0.6).y)]
			sides.sort()
			var want := [String(g.building), "P"]
			want.sort()
			if sides != want:
				err = "%s's bricks between %s" % [g.building, sides]
		if err == "" and _walks_through(q.gates.grid):
			err = "through before the walls are broken"
		if err == "":
			q.gates.open(q.bricks[0])
			if _walks_through(q.gates.grid):
				err = "through with one wall still up"
			q.gates.open(q.bricks[1])
			if err == "" and not _walks_through(q.gates.grid):
				err = "not through with both walls down"
	q.gates.free()
	q.free()
	return err


func test_no_prompt_a_knock_without_the_hammer_and_it_breaks_with() -> String:
	var q := _quests()
	var g: Dictionary = q.bricks.filter(func(x: Dictionary) -> bool: return x.building == "D")[0]
	var at: Vector2 = g.at
	var stand := Vector3(at.x, 0, at.y + 0.6)   # in the cellar, facing the north wall
	var err := ""
	if not q.near(stand).is_empty():
		err = "a prompt at the wall: %s" % q.near(stand)
	elif not is_same(q.wall_near(stand), g):
		err = "not near the wall"
	else:
		q.hit_wall(g, stand)
		if g.open or q.events.is_empty() or String(q.events[-1].kind) != "knock":
			err = "without the hammer: open %s, %s" % [g.open, q.events]
		else:
			q.has_tool = true
			q.hit_wall(g, stand)
			if not g.open or String(q.events[-1].kind) != "broke" or (q.events[-1].push as Vector3).z >= 0.0:   # away from him, north
				err = "with the hammer: open %s, push %s" % [g.open, g.get("push")]
			elif not q.wall_near(stand).is_empty():
				err = "still near a wall once it's down"
	q.gates.free()
	q.free()
	return err


func test_the_lift_can_be_called_to_either_end() -> String:
	var lf := Lift.new().setup(b.quest, null, false)
	var err := ""
	var bottom: Vector3 = lf.data.bottom
	var by := bottom + Vector3(float(lf.data.half) + 0.5, 0, 0)
	var n := lf.near(by)
	if String(n.get("prompt", "")) != "CALL THE LIFT":
		err = "at the foot with it up: %s" % [n]
	else:
		(n.use as Callable).call()
		for k in 120:
			lf.update(0.1)
		if lf.level != "down" or lf.riding():
			err = "called down: level %s" % lf.level
		elif String(lf.near(bottom).get("prompt", "")) != "RAISE THE LIFT":
			err = "on it below: %s" % [lf.near(bottom)]
	lf.free()
	return err
