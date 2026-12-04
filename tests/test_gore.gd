extends RefCounted
## Gore (web gore.js): bursts, droplets staining the ground, pools, spurts that follow their stump,
## gibs, wounds, and the fixed capacities wrapping around.

const DT := 1.0 / 60.0


func _gore() -> Gore:
	var g := Gore.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(g)
	return g


func _run(g: Gore, secs: float) -> void:
	for i in int(secs / DT):
		g.update(DT)


func test_burst_sprays_and_streaks() -> String:
	var g := _gore()
	g.burst(Vector3(0, 1.2, 0), Vector3(0, 0, 1), 40, 8.0)
	var streaks := ceili(2.0 + 40.0 / 12.0)
	var out := ""
	if g.p_n != 40:
		out = "droplets %d" % g.p_n
	elif g.d_count != streaks:
		out = "streaks %d (want %d)" % [g.d_count, streaks]
	else:
		# most go forward, along the shot
		var fwd := 0
		for i in g.p_n:
			if g.p_vel[i].z > 0.0:
				fwd += 1
		if fwd < 20:
			out = "only %d of 40 thrown forward" % fwd
	g.queue_free()
	return out


func test_landing_droplets_stain_the_ground() -> String:
	var g := _gore()
	g.burst(Vector3(0, 1.2, 0), Vector3(1, 0, 0), 60, 8.0)
	var before := g.d_count
	_run(g, 2.5)
	var out := ""
	if g.p_n != 0:
		out = "%d droplets still in the air" % g.p_n
	elif g.d_count <= before + 5:
		out = "only %d stains from 60 droplets" % (g.d_count - before)
	elif g.drops_mm.visible_instance_count != 0:
		out = "droplet instances still drawn"
	g.queue_free()
	return out


func test_pool_spreads_to_its_radius() -> String:
	var g := _gore()
	g.pool(2.0, 3.0, 1.2)
	var i: int = g.pools[0].i
	_run(g, 0.5)
	var early := g.d_xf[i].basis.x.length()
	_run(g, 9.0)
	var late := g.d_xf[i].basis.x.length()
	var at := g.d_xf[i].origin
	g.queue_free()
	if not (early < 0.6 and absf(late - 1.25) < 0.01):
		return "radius %.2f then %.2f" % [early, late]
	return "" if at.is_equal_approx(Vector3(2.0, 0.0135, 3.0)) else "pool at %s" % at


func test_spurt_follows_its_stump_and_stops() -> String:
	var g := _gore()
	var stump := Node3D.new()
	g.add_child(stump)
	stump.position = Vector3(5, 1, 0)
	g.spurt(stump, Vector3.ZERO, Vector3.UP, 1.0, 85.0, 1.1)
	_run(g, 0.3)
	var near_a := 0
	for k in g.p_n:
		if g.p_pos[k].x > 3.0:
			near_a += 1
	stump.position = Vector3(-5, 1, 0)
	var n0 := g.p_n
	_run(g, 0.3)
	var near_b := 0
	for k in g.p_n:
		if g.p_pos[k].x < -3.0:
			near_b += 1
	_run(g, 0.5)
	var out := ""
	if near_a < 5 or near_b < 5:
		out = "spray at the stump: %d then %d (of %d)" % [near_a, near_b, n0]
	elif not g.emitters.is_empty():
		out = "still spurting after its time"
	# freed with its stump
	var s2 := Node3D.new()
	g.add_child(s2)
	g.spurt(s2, Vector3.ZERO, Vector3.UP, 5.0, 85.0, 1.1)
	s2.free()
	_run(g, 0.1)
	if out == "" and not g.emitters.is_empty():
		out = "kept spurting from a freed stump"
	g.queue_free()
	return out


func test_gibs_bounce_and_come_to_rest() -> String:
	var g := _gore()
	g.gibs(Vector3(0, 1, 0), Vector3(1, 0, 0), 12, 8.0)
	_run(g, 4.0)
	var out := ""
	for k in g.g_count:
		var gb: Dictionary = g.gibs_list[k]
		if not gb.rest:
			out = "gib %d still moving %s" % [k, gb.vel]
			break
		if gb.pos.y < 0.0 or gb.pos.y > 0.2:
			out = "gib %d resting at %.2f" % [k, gb.pos.y]
			break
	g.queue_free()
	return out


func test_capacities_wrap() -> String:
	var g := _gore()
	for i in Gore.MAXD + 50:
		g.decal(i * 0.01, 0, 0.2)
	for i in 120:
		g.gibs(Vector3(0, 1, 0), Vector3.FORWARD, 7, 4.0)
	for i in Gore.MAXP + 100:
		g.drop(Vector3(0, 5, 0), Vector3.ZERO, 0.05, 1.0, "zombie")
	var out := ""
	if g.d_count != Gore.MAXD or g.d_idx != 50:
		out = "decals %d idx %d" % [g.d_count, g.d_idx]
	elif g.g_count != Gore.MAXG or g.g_idx != (120 * 7) % Gore.MAXG:
		out = "gibs %d idx %d" % [g.g_count, g.g_idx]
	elif g.p_n != Gore.MAXP:
		out = "droplets %d" % g.p_n
	_run(g, DT)
	g.queue_free()
	return out


func test_wound_sticks_to_the_part() -> String:
	var g := _gore()
	var part := MeshInstance3D.new()
	g.add_child(part)
	part.position = Vector3(1, 1, 1)
	part.scale = Vector3.ONE * 1.2
	var w := g.wound(part, Vector3(1, 1, 0.85), Vector3(0, 0, -1))
	var at := w.global_position
	part.position += Vector3(3, 0, 0)
	var out := ""
	if w.get_parent() != part or not at.is_equal_approx(Vector3(1, 1, 0.85)):
		out = "wound at %s" % at
	elif not w.global_position.is_equal_approx(Vector3(4, 1, 0.85)):
		out = "didn't move with the part: %s" % w.global_position
	g.queue_free()
	return out


## Walls stop it (user, 2026-12-02: "gore goes through walls at times"): a burst against a wall 1.5 m
## off leaves no droplet, gib or stain beyond it, and a pool by the wall is cut short of it.
func test_walls_stop_droplets_gibs_and_stains() -> String:
	var g := _gore()
	g.grid = WorldGrid.new([{ "type": "box", "min": [-12.0, 1.5], "max": [12.0, 1.8], "h": 3.0, "kind": "building" }])
	g.burst(Vector3(0, 1.2, 0), Vector3(0, 0, 1), 200, 12.0)
	g.gibs(Vector3(0, 1.2, 0), Vector3(0, 0, 1), 30, 10.0)
	g.decal_from(Vector3(0, 1.2, 0), 0.0, 3.0, 0.4)
	var out := ""
	for f in 150:
		g.update(DT)
		for i in g.p_n:
			if g.p_pos[i].z > 1.5:
				out = "a droplet at %s, past the wall" % g.p_pos[i]
		for k in g.g_count:
			var gb: Dictionary = g.gibs_list[k]
			if gb.active and gb.pos.z > 1.5:
				out = "a gib at %s, past the wall" % gb.pos
		if out != "":
			break
	if out == "":
		for i in g.d_count:
			var xf := g.d_xf[i]
			# the disc's far edge, along its long axis
			if xf.origin.z + maxf(xf.basis.z.length(), xf.basis.x.length()) > 1.5 + 0.01:
				out = "a stain at %s reaching %.2f, past the wall" % [xf.origin, maxf(xf.basis.z.length(), xf.basis.x.length())]
				break
	if out == "":
		g.pool(0.0, 1.0, 1.2)
		_run(g, 10.0)
		var xf := g.d_xf[(g.d_idx - 1 + Gore.MAXD) % Gore.MAXD]
		if xf.basis.x.length() > 0.5:
			out = "a pool 0.5 m from the wall spread to %.2f" % xf.basis.x.length()
	g.queue_free()
	return out


## On the water no stain lands: a cloud spreads in it and thins away; on the boards over it, a stain as on the
## ground (user, 2026-12-03: "gore lands on the water which shouldn't happen... should maybe stain the water").
func test_blood_on_water_clouds() -> String:
	var keep_w := LakeGlow.water
	var keep_d := LakeGlow.dry
	LakeGlow.water = [[0.0, 0.0, 10.0, 10.0]]
	LakeGlow.dry = [[4.0, 4.0, 6.0, 6.0]]
	var g := Gore.new()
	g.decal(2.0, 2.0, 0.3)
	var wet_ok := g.d_count == 0 and g.clouds.size() == 1
	g.decal(5.0, 5.0, 0.3)
	var deck_ok := g.d_count == 1 and g.clouds.size() == 1
	g.decal(20.0, 20.0, 0.3)
	var land_ok := g.d_count == 2
	for i in 60 * 12:
		g.update(1.0 / 60.0)
	var gone := g.clouds.is_empty()
	g.free()
	LakeGlow.water = keep_w
	LakeGlow.dry = keep_d
	return "" if wet_ok and deck_ok and land_ok and gone else "water %s deck %s land %s cloud gone %s" % [wet_ok, deck_ok, land_ok, gone]
