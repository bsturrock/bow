extends RefCounted
## Line of sight (Sight, Occlusion): the cone and the ring round him, walls hide and windows don't, the
## dead always show, fading or popping, and a building opens when he looks in through its doorway.

const DT := 1.0 / 60.0


class FakeZ extends Node3D:
	var pos := Vector3.ZERO
	var alive := true
	var seen := -1.0
	var seen_want := false
	var seen_los := false
	var look_t := 0.0
	var geo: Array = []


func _z(at: Vector3) -> FakeZ:
	var z := FakeZ.new()
	z.pos = at
	return z


func _occ(cols: Array, occluders := {}) -> Occlusion:
	var g := WorldGrid.new(cols)
	g.bounds = Rect2(-20, -20, 40, 40)
	return Occlusion.new().setup(occluders, [], g)


func test_the_cone_and_the_ring() -> String:
	var hc := Sight.half_cos(Sight.CONE)
	var f := Vector2(0, 1)
	var cases := [
		[Vector2(0, 10), true, "straight ahead"],
		[Vector2(10, 10).rotated(deg_to_rad(-14.0)), true, "59° off"],   # (10, 10) is 45°
		[Vector2(10, 10).rotated(deg_to_rad(-16.0)), false, "61° off"],
		[Vector2(0, -10), false, "behind"],
		[Vector2(0, -1.5), true, "behind, within the ring"],
		[Vector2(1.9, 0), true, "beside him, within the ring"],
	]
	for c: Array in cases:
		if Sight.in_view(Vector2.ZERO, f, c[0], hc, Sight.NEAR) != c[1]:
			return "%s (%s): %s" % [c[2], c[0], not c[1]]
	return ""


## Ahead and clear: drawn; behind: not; a wall between: not; a window (the wall below its sill) doesn't
## stop the eye; the dead are drawn wherever they are.
func test_walls_hide_windows_dont_the_dead_show() -> String:
	var wall := { "type": "box", "min": [-3.0, 4.0], "max": [3.0, 4.3], "h": 3.0, "kind": "building" }
	var sill := { "type": "box", "min": [6.0, 4.0], "max": [10.0, 4.3], "h": 1.0, "kind": "building" }
	var s := Sight.new()
	s.occlusion = _occ([wall, sill])
	var ahead := _z(Vector3(-8, 0, 8))   # 45° off, its line passing the wall's end
	var behind := _z(Vector3(0, 0, -8))
	var walled := _z(Vector3(0, 0, 8))
	var windowed := _z(Vector3(8, 0, 8))
	var dead := _z(Vector3(0, 0, -6))
	dead.alive = false
	var zs := [ahead, behind, walled, windowed, dead]
	s.update(DT, Vector3.ZERO, Vector2(0, 1), zs)
	var got := zs.map(func(z: FakeZ) -> bool: return z.visible and z.seen > 0.0)
	var err := "" if got == [true, false, false, true, true] else "ahead, behind, walled, windowed, dead: %s" % [got]
	for z: FakeZ in zs:
		z.free()
	return err


## Fading: one turned away from dissolves over FADE_T; popping: it goes at once.
func test_fade_or_pop() -> String:
	var s := Sight.new()
	var z := _z(Vector3(0, 0, 8))
	s.update(DT, Vector3.ZERO, Vector2(0, 1), [z])
	var err := "" if z.seen == 1.0 else "not drawn ahead (%.2f)" % z.seen
	s.update(Sight.FADE_T / 2.0, Vector3.ZERO, Vector2(0, -1), [z])
	if err == "" and not (z.seen > 0.3 and z.seen < 0.7 and z.visible):
		err = "half way through fading: %.2f" % z.seen
	s.update(Sight.FADE_T, Vector3.ZERO, Vector2(0, -1), [z])
	if err == "" and (z.seen != 0.0 or z.visible):
		err = "faded: %.2f, visible %s" % [z.seen, z.visible]
	s.fade = false
	s.update(DT, Vector3.ZERO, Vector2(0, 1), [z])
	if err == "" and z.seen != 1.0:
		err = "popping in: %.2f" % z.seen
	z.free()
	return err


## A one-room building with a doorway on its south side: from outside it keeps its roof on, whether he
## knows it or not, faces it or not (looking in used to open it: the church came open from its porch).
func test_looking_in_keeps_the_roof_on() -> String:
	var t := 0.3
	var cols := [
		{ "type": "box", "min": [0.0, 0.0], "max": [8.0, t], "h": 3.0, "kind": "building" },
		{ "type": "box", "min": [0.0, 0.0], "max": [t, 8.0], "h": 3.0, "kind": "building" },
		{ "type": "box", "min": [8.0 - t, 0.0], "max": [8.0, 8.0], "h": 3.0, "kind": "building" },
		{ "type": "box", "min": [0.0, 8.0 - t], "max": [3.0, 8.0], "h": 3.0, "kind": "building" },
		{ "type": "box", "min": [5.0, 8.0 - t], "max": [8.0, 8.0], "h": 3.0, "kind": "building" },
	]
	var occluders := { "b": { "kind": "building", "h": 3.0, "areas": [[0.0, 8.0, 0.0, 8.0]], "rooms": [[0.0, 8.0, 0.0, 8.0]] } }
	var to_cam := IsoCamera.view_dir()
	var at := Vector3(4, 0, 13)   # south of the doorway: the ray to the camera clears the building
	var res := ""
	for c: Array in [[Vector2(0, -1), true, false, "opened"], [Vector2(0, -1), true, false, "visited"],
			[Vector2(0, 1), true, false, "opened"], [Vector2(0, -1), true, false, ""], [Vector2(0, -1), false, false, "opened"]]:
		var o := _occ(cols, occluders)
		if c[3] == "opened":
			o.opened["b"] = true
		elif c[3] == "visited":
			o.update(DT, Vector3(4, 0, 4), to_cam)   # been in
			for i in 60:
				o.update(DT, at, Vector3(0, 1, 0))   # out again, long enough for it to close
		o.face = c[0]
		o.cone_cos = Sight.half_cos(Sight.CONE) if c[1] else -2.0
		for i in 30:
			o.update(DT, at, to_cam)
		var open: bool = o.occ.b.lowered > 0.0
		if open != c[2] and res == "":
			res = "facing %s, cone %s, %s: %s" % [c[0], c[1], c[3] if c[3] != "" else "unknown", "opened" if open else "shut"]
	return res


## A zombie in a room he doesn't know can't be seen from outside, through a window or not; once the
## building's opened it can.
func test_unknown_rooms_hide_their_zombies() -> String:
	var occluders := { "b": { "kind": "building", "h": 3.0, "areas": [[0.0, 8.0, 0.0, 8.0]], "rooms": [[0.0, 8.0, 0.0, 8.0]] } }
	var o := _occ([], occluders)
	var outside := Vector3(4, 0, 12)
	var err := ""
	if o.sees_into(Vector2(4, 4), outside):
		err = "sees into a room he doesn't know"
	elif not o.sees_into(Vector2(4, 10), outside):
		err = "can't see the open ground"
	o.opened["b"] = true
	if err == "" and not o.sees_into(Vector2(4, 4), outside):
		err = "can't see into it once it's opened"
	return err


## A room drawn dark (one he can't see into now) hides its zombies, even one he knows; lit again, they
## show.
func test_dark_rooms_hide_their_zombies() -> String:
	var occluders := { "b": { "kind": "building", "h": 3.0, "areas": [[0.0, 8.0, 0.0, 8.0]], "rooms": [[0.0, 8.0, 0.0, 8.0]] } }
	var o := _occ([], occluders)
	o.rooms[0].visited = true
	o.occ.b.lowered = 1.0
	o.rooms[0].dark = 1.0
	var near := Vector3(4, 0, 9)
	if o.sees_into(Vector2(4, 4), near):
		return "sees a zombie in a dark room"
	o.rooms[0].dark = 0.0
	return "" if o.sees_into(Vector2(4, 4), near) else "can't see into it lit"


## Areas he hasn't reached are veiled while he's indoors (or under): black, nothing in them seen; out in the open,
## nothing is. Known (been there, or a way in opened), it lifts.
func test_unreached_areas_are_veiled_from_inside() -> String:
	var o := _occ([], {})
	o.veils = [{ "area": "G", "rects": [[0.0, 8.0, 0.0, 8.0]], "top": 16.0, "dark": 0.0 }]
	o.known["I"] = true
	var at := Vector3(4, 0, 12)
	o.here_outdoor = false
	for i in 60:
		o.update(DT, at, IsoCamera.view_dir())
	if o.dark_at(4, 4) < 0.99 or o.sees_into(Vector2(4, 4), at) or o.knows_at(Vector3(4, 0, 4)):
		return "indoors: dark %.2f" % o.dark_at(4, 4)
	o.here_outdoor = true
	for i in 60:
		o.update(DT, at, IsoCamera.view_dir())
	if o.dark_at(4, 4) > 0.0 or not o.sees_into(Vector2(4, 4), at):
		return "outdoors: dark %.2f" % o.dark_at(4, 4)
	o.here_outdoor = false
	o.known["G"] = true
	for i in 60:
		o.update(DT, at, IsoCamera.view_dir())
	return "" if o.dark_at(4, 4) == 0.0 else "known: dark %.2f" % o.dark_at(4, 4)
