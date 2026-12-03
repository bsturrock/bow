extends RefCounted
## Arrows: flight, dive past range, sticking depth and surface, stone bounce, pickup, lifetime.

const DT := 1.0 / 60.0


func _arrows() -> Arrows:
	var a := Arrows.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(a)
	return a


func _done(a: Arrows) -> void:
	a.clear()
	a.queue_free()


func _fly(a: Arrows, grid: WorldGrid, secs: float) -> Array:
	var ev: Array = []
	for i in int(round(secs / DT)):
		ev.append_array(a.update(DT, grid))
	return ev


func test_gravity_then_dive() -> String:
	var a := _arrows()
	var arr := a.fire(Vector3(0, 30, 0), Vector3(0, 0, 1), { "speed": 40.0, "power": 0.5, "range": 10.0 })
	a.update(DT, null)
	var vy: float = arr.vel.y
	_done(a)
	if absf(vy + 4.5 * DT) > 1e-4:
		return "vy %f before range" % vy
	a = _arrows()
	arr = a.fire(Vector3(0, 30, 0), Vector3(0, 0, 1), { "speed": 40.0, "power": 0.5, "range": 10.0 })
	_fly(a, null, 0.3)  # 12 m: past range
	var v0: Vector3 = arr.vel
	a.update(DT, null)
	var v1: Vector3 = arr.vel
	_done(a)
	if absf(v1.z - v0.z * exp(-DT * 1.6)) > 1e-3:
		return "no bleed: %f -> %f" % [v0.z, v1.z]
	if absf((v1.y - v0.y) + 27.0 * DT) > 1e-3:
		return "dive gravity %f" % ((v1.y - v0.y) / DT)
	return ""


func test_sticks_in_wood_wall() -> String:
	var grid := WorldGrid.new([{ "type": "box", "min": [-2.0, 6.0], "max": [2.0, 6.4], "h": 3.0, "kind": "building" }])
	var a := _arrows()
	a.fire(Vector3(0, 1.2, 0), Vector3(0, 0, 1), { "speed": 50.0, "power": 0.5, "range": 20.0 })
	var ev := _fly(a, grid, 0.5)
	var res := ""
	if ev.size() != 1 or ev[0].kind != "stick" or ev[0].surface != "wood":
		res = "events %s" % [ev]
	elif a.stuck.size() != 1 or not a.flying.is_empty():
		res = "stuck %d flying %d" % [a.stuck.size(), a.flying.size()]
	else:
		var tip: Vector3 = a.stuck[0].node.position
		var want := 6.0 + 0.16 + 0.22 * 0.5
		if absf(tip.z - want) > 0.02:
			res = "tip z %f want %f" % [tip.z, want]
	_done(a)
	return res


func test_sticks_in_ground_with_floor_surface() -> String:
	var a := _arrows()
	a.floor_surface = func(_p: Vector3) -> String: return "stone"
	a.fire(Vector3(0, 1.2, 0), Vector3(0, -0.5, 1).normalized(), { "speed": 30.0, "power": 0.4, "range": 20.0 })
	var ev := _fly(a, null, 0.5)
	var res := ""
	if ev.size() != 1 or ev[0].on != "ground" or ev[0].surface != "stone":
		res = "events %s" % [ev]
	else:
		var tip: Vector3 = a.stuck[0].node.position
		var depth: float = (tip - (ev[0].point as Vector3)).length()
		if absf(depth - (0.22 + 0.25 * 0.4)) > 0.01:
			res = "depth %f" % depth
	_done(a)
	return res


func test_stone_bounces() -> String:
	var grid := WorldGrid.new([{ "type": "box", "min": [-2.0, 5.0], "max": [2.0, 6.0], "h": 3.0, "kind": "stone" }])
	var a := _arrows()
	a.fire(Vector3(0, 1.2, 0), Vector3(0, 0, 1), { "speed": 40.0, "power": 0.5, "range": 20.0 })
	var ev := _fly(a, grid, 0.2)
	var res := ""
	if ev.is_empty() or ev[0].kind != "bounce" or ev[0].surface != "stone":
		res = "events %s" % [ev]
	elif a.flying.size() != 1 or a.flying[0].vel.z >= 0.0:
		res = "not bouncing back"
	elif (a.flying[0].trail as Node3D).scale.z > 0.4:
		res = "a %.2f m streak behind a bounced arrow" % (a.flying[0].trail as Node3D).scale.z
	_done(a)
	return res


## In full flight the streak behind an arrow is its full length; it shrinks as the arrow slows.
func test_streak_follows_speed() -> String:
	var a := _arrows()
	a.fire(Vector3(0, 1.2, 0), Vector3(0, 0, 1), { "speed": 40.0, "power": 0.5, "range": 20.0 })
	_fly(a, null, 0.15)
	var full := (a.flying[0].trail as Node3D).scale.z
	var res := "" if full > 2.0 else "a %.2f m streak in full flight" % full
	_fly(a, null, 1.2)   # past its range: bleeding speed
	if res == "" and not a.flying.is_empty() and (a.flying[0].trail as Node3D).scale.z > full * 0.6:
		res = "streak %.2f m on a slowing arrow (%.1f m/s)" % [(a.flying[0].trail as Node3D).scale.z, a.flying[0].vel.length()]
	_done(a)
	return res


func test_vanishes_after_4s() -> String:
	var a := _arrows()
	a.fire(Vector3(0, 500, 0), Vector3(0, 1, 0), { "speed": 10.0, "power": 0.5, "range": 1000.0 })
	_fly(a, null, 4.1)
	var n := a.flying.size()
	_done(a)
	return "" if n == 0 else "%d arrows still flying" % n


func _stuck_arrow(a: Arrows, at: Vector3) -> void:
	a.fire(at + Vector3(0, 0.5, 0), Vector3(0, -1, 0), { "speed": 20.0, "power": 0.5, "range": 20.0 })
	_fly(a, null, 0.1)


func test_pickup_within_reach() -> String:
	var a := _arrows()
	var pl := Player.new()
	pl.ammo = 18
	_stuck_arrow(a, Vector3(1.5, 0, 0))
	_stuck_arrow(a, Vector3(4.0, 0, 0))
	var got := a.update_pickup(DT, pl)
	var res := ""
	if got != 1 or pl.ammo != 19:
		res = "got %d ammo %d" % [got, pl.ammo]
	elif a.stuck.size() != 1 or a.collecting.size() != 1:
		res = "stuck %d collecting %d" % [a.stuck.size(), a.collecting.size()]
	_done(a)
	return res


func test_no_pickup_when_full() -> String:
	var a := _arrows()
	var pl := Player.new()
	_stuck_arrow(a, Vector3(0.5, 0, 0))
	var got := a.update_pickup(DT, pl)
	_done(a)
	return "" if got == 0 and pl.ammo == int(pl.bow.quiver) else "picked up into a full quiver"


func test_no_pickup_high_up() -> String:
	var grid := WorldGrid.new([{ "type": "circle", "pos": [0.0, 3.0], "r": 0.4, "h": 6.0, "kind": "tree" }])
	var a := _arrows()
	var pl := Player.new()
	pl.ammo = 10
	a.fire(Vector3(0, 3.5, 0), Vector3(0, 0, 1), { "speed": 40.0, "power": 0.5, "range": 20.0 })
	_fly(a, grid, 0.2)
	pl.pos = Vector3(0, 0, 2.0)
	var got := a.update_pickup(DT, pl)
	var n := a.stuck.size()
	_done(a)
	return "" if n == 1 and got == 0 else "stuck %d got %d" % [n, got]


## Into the lake (2026-12-03): an arrow coming down on the water doesn't stick; it sinks out of sight and is gone.
func test_sinks_in_the_lake() -> String:
	var keep := LakeGlow.water
	LakeGlow.water = [[-50.0, 2.0, 50.0, 60.0]]
	var ar := _arrows()
	ar.fire(Vector3(0, 1.2, 0), Vector3(0, -0.1, 1).normalized(), { "speed": 40.0, "power": 0.5, "range": 20.0 })
	var surf := ""
	var deepest := 0.0
	for i in 240:
		for e: Dictionary in ar.update(1.0 / 60.0, null):
			if e.kind == "stick":
				surf = e.surface
		for s: Dictionary in ar.sinking:
			deepest = minf(deepest, (s.node as Node3D).position.y)
	LakeGlow.water = keep
	var out := ""
	if surf != "water":
		out = "landed on %s" % surf
	elif deepest > -0.3:
		out = "didn't sink (%.2f)" % deepest
	elif not ar.sinking.is_empty() or not ar.stuck.is_empty():
		out = "still there"
	_done(ar)
	return out
