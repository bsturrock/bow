extends RefCounted
## The Drowned Lantern's back stair (Upstairs, MapBuilder._upstairs): up from the kitchen to the upper floor, black
## for a blink, and down again; the upper floor (H) off the map, its rooms clear to walk.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func test_walk_up_and_back_down() -> String:
	var up := Upstairs.new().setup(b.quest)
	var err := ""
	var zone: Array = up.data.foot_end
	var at := Vector3(float(zone[2]) - 0.4, 0, (float(zone[1]) + float(zone[3])) / 2.0)
	var grid := b.full_grid()
	var side := Vector3(at.x - 2.5, 0, float(zone[3]) + 0.5)   # beside the stair, under it
	if not grid.is_clear(at.x, at.z, 0.3):
		err = "nowhere to stand at the stair's foot %s" % at
	elif b.layout.area_at(at.x, at.z) != "I":
		err = "the stair's foot is in '%s'" % b.layout.area_at(at.x, at.z)
	elif up.walk_in(at, Vector2(4, 0)) != "" or up.walk_in(at, Vector2(-4, 0)) != "up":
		err = "walking west onto the stair's foot: '%s'" % up.walk_in(at, Vector2(-4, 0))
	elif up.walk_in(at, Vector2(-2, -3)) != "" or up.walk_in(side, Vector2(0, -4)) != "":
		err = "took the stair slantwise or from its side"
	elif not _walk_to(grid, Vector2(at.x - 6.0, at.z + 2.5), Vector2(at.x, at.z)):
		err = "can't walk from the kitchen floor to the stair's foot %s" % at
	else:
		up.go("up", at)
		var black := 0.0
		var high := 0.0
		var swapped := Vector3.INF
		var k := 0
		while up.busy() and k < 600:
			up.update(1.0 / 60.0)
			black = maxf(black, up.dark())
			if up.busy() and not up.up:
				high = maxf(high, up.pose().y)
			for e: Dictionary in up.events:
				if String(e.kind) == "swap":
					swapped = e.at
			up.events.clear()
			k += 1
		var landed: Vector3 = (up.data.high as Array)[-1]
		if not up.up or black < 0.9 or high < 1.2 or b.layout.area_at(swapped.x, swapped.z) != "H":
			err = "up %s, black %.2f, climbed %.2f, came out at %s" % [up.up, black, high, swapped]
		elif not grid.is_clear(landed.x, landed.z, 0.3) or b.layout.area_at(landed.x, landed.z) != "H":
			err = "landed at %s: clear %s, in '%s'" % [landed, grid.is_clear(landed.x, landed.z, 0.3), b.layout.area_at(landed.x, landed.z)]
		else:
			var head: Array = up.data.head_zone
			var top := Vector3((float(head[0]) + float(head[2])) / 2.0 - 0.2, 0, (float(head[1]) + float(head[3])) / 2.0)
			if not grid.is_clear(top.x, top.z, 0.3) or up.walk_in(top, Vector2(4, 0)) != "down":
				err = "at the stairhead %s: clear %s, '%s'" % [top, grid.is_clear(top.x, top.z, 0.3), up.walk_in(top, Vector2(4, 0))]
			else:
				up.go("down", top)
				for j in 600:
					up.update(1.0 / 60.0)
				var foot: Vector3 = (up.data.low as Array)[0]
				if up.up or up.busy() or b.layout.area_at(foot.x, foot.z) != "I":
					err = "didn't come back down"
	up.free()
	return err


## Whether a body (r 0.3) can walk from `a` to `b` (a flood over 0.2 m steps, within 12 m of `b`).
static func _walk_to(grid: WorldGrid, a: Vector2, b: Vector2) -> bool:
	var step := 0.2
	var seen := { Vector2i(roundi(a.x / step), roundi(a.y / step)): true }
	var todo: Array = [a]
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		if p.distance_to(b) < 0.3:
			return true
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var key := Vector2i(roundi(q.x / step), roundi(q.y / step))
			if seen.has(key) or q.distance_to(b) > 12.0 or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[key] = true
			todo.append(q)
	return false


## Every room upstairs can be walked to from the landing (nothing dressed in it shuts a door).
func test_every_room_is_reachable() -> String:
	var grid := b.full_grid()
	var h: Dictionary = b.layout.buildings.H
	var o := MapLayout._v2(h.at)
	var start: Vector3 = (b.quest.upstairs.high as Array)[-1]
	var step := 0.25
	var seen := { Vector2i(roundi(start.x / step), roundi(start.z / step)): true }
	var todo: Array = [Vector2(start.x, start.z)]
	while not todo.is_empty():
		var p: Vector2 = todo.pop_back()
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var q := p + d
			var key := Vector2i(roundi(q.x / step), roundi(q.y / step))
			if seen.has(key) or b.layout.area_at(q.x, q.y) != "H" or not grid.is_clear(q.x, q.y, 0.3):
				continue
			seen[key] = true
			todo.append(q)
	for rm: Array in h.rooms:
		var c := o + Vector2((float(rm[1]) + float(rm[3])) / 2.0, (float(rm[2]) + float(rm[4])) / 2.0)
		var near := false
		for dx in range(-8, 9):
			for dz in range(-8, 9):
				if seen.has(Vector2i(roundi(c.x / step) + dx, roundi(c.y / step) + dz)):
					near = true
		if not near:
			return "can't reach %s" % rm[0]
	return ""
