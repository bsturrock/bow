extends RefCounted

const DT := 1.0 / 60.0

var looks: Array = []
var defs: Array = []
var clips: ZombieClips


func setup() -> void:
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for l: Node in looks:
		if is_instance_valid(l):
			l.free()
	looks.clear()


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _zombie(at: Vector3, face := Vector3(0, 0, 10)) -> Zombie:
	var z := Zombie.new()
	_root().add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, "walker", 90.0, at, false, face)
	var pl := Player.new()
	pl.pos = face
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-30, -30, 60, 60)
	z.update(1.0 / 30.0, { "player": pl, "grid": grid, "nav": null, "others": [z],
		"hurt_player": func(_d: float, _s: Zombie) -> void: pass })
	return z


func _center(z: Zombie, part: String) -> Vector3:
	return z.meshes[z.parts.find(part)].global_transform.origin


func _arrows(c: Combat, zs: Array) -> Arrows:
	var a := Arrows.new()
	_root().add_child(a)
	a.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary: return Combat.ray_zombies(zs, p0, p1, ig)
	a.on_flesh = c.arrow_hit
	return a


func _shoot(a: Arrows, from: Vector3, dir: Vector3) -> Array:
	var shot := Bow.create()
	shot.range = 30.0
	a.fire(from, dir, shot)
	var ev: Array = []
	for i in 30:
		ev.append_array(a.update(DT, null))
		if a.flying.is_empty():
			break
	return ev


func _done(a: Arrows, zs: Array) -> void:
	a.clear()
	a.queue_free()
	for z: Zombie in zs:
		z.queue_free()


func test_body_arrow_full_damage() -> String:
	var c := Combat.new()
	var z := _zombie(Vector3.ZERO)
	var a := _arrows(c, [z])
	var p := _center(z, "torso")
	var ev := _shoot(a, p + Vector3(0, 0, -4), Vector3(0, 0, 1))
	var hp := z.hp
	var stag := z.stagger
	_done(a, [z])
	if ev.is_empty() or ev[0].on != "flesh" or ev[0].part != "torso":
		return "events %s" % [ev]
	if absf(hp - 45.0) > 1e-3:
		return "hp %.2f" % hp
	if stag <= 0.0:
		return "not staggered"
	return "" if c.points == Combat.POINTS.hit else "points %d" % c.points


func test_headshot_kills_walker() -> String:
	var c := Combat.new()
	var z := _zombie(Vector3.ZERO)
	var a := _arrows(c, [z])
	var p := _center(z, "head")
	_shoot(a, p + Vector3(0, 3, 0), Vector3(0, -1, 0))
	var alive := z.alive
	_done(a, [z])
	if alive:
		return "survived a headshot (45 x 2.6 vs 90 hp)"
	if c.stats.heads != 1 or c.points != Combat.POINTS.head:
		return "heads %d points %d" % [c.stats.heads, c.points]
	for e in c.events:
		if e.kind == "popup" and e.text == "HEADSHOT":
			return ""
	return "no HEADSHOT popup in %s" % [c.events]


func test_limb_takes_less() -> String:
	var c := Combat.new()
	var z := _zombie(Vector3.ZERO)
	var a := _arrows(c, [z])
	var p := _center(z, "legLL")
	var ev := _shoot(a, p + Vector3(3, 0, 0), Vector3(-1, 0, 0))
	var hp := z.hp
	_done(a, [z])
	if ev.is_empty() or ev[0].part != "legLL":
		return "events %s" % [ev]
	return "" if absf(hp - (90.0 - 45.0 * 0.55)) < 1e-3 else "hp %.2f" % hp


func test_arrow_rides_in_zombie_then_pulls_out_of_the_body() -> String:
	var c := Combat.new()
	var z := _zombie(Vector3.ZERO)
	var a := _arrows(c, [z])
	_shoot(a, _center(z, "torso") + Vector3(0, 0, -4), Vector3(0, 0, 1))
	if a.stuck.size() != 1:
		return "stuck %d" % a.stuck.size()
	var node: Node3D = a.stuck[0].node
	var out := ""
	if node.get_parent() != z.meshes[z.parts.find("torso")]:
		out = "parent %s" % node.get_parent()
	var g0 := node.global_position
	z.pos.x += 2.0
	z._sync()
	if out == "" and absf(node.global_position.x - g0.x - 2.0) > 0.01:
		out = "arrow stayed behind (moved %.2f)" % (node.global_position.x - g0.x)
	var pl := Player.new()
	pl.pos = z.pos
	pl.ammo = 10
	if out == "" and a.update_pickup(DT, pl) != 0:
		out = "pulled out of a live zombie"
	var rd := z.die(Vector3(1, 0, 0), 0.5)
	if out == "" and Arrows.host_of(node) != rd:
		out = "arrow didn't go with the body (host %s)" % Arrows.host_of(node)
	if out == "" and a.update_pickup(DT, pl) != 1:
		out = "couldn't pick it out of the body"
	_done(a, [z])
	return out


func test_pierce_goes_through() -> String:
	var c := Combat.new()
	var z1 := _zombie(Vector3(0, 0, 0))
	var z2 := _zombie(Vector3(0, 0, 2))
	var a := _arrows(c, [z1, z2])
	var shot := Bow.create()
	shot.range = 30.0
	shot.pierce = 1
	var p := _center(z1, "torso")
	a.fire(p + Vector3(0, 0, -4), Vector3(0, 0, 1), shot)
	for i in 30:
		a.update(DT, null)
	var hits := [z1.hp, z2.hp]
	_done(a, [z1, z2])
	return "" if hits[0] < 90.0 and hits[1] < 90.0 else "hp %s" % [hits]


func test_the_knife_cuts_only_the_nearest_in_front() -> String:
	var c := Combat.new()
	var pl := Player.new()
	var zs: Array = []
	for at in [Vector3(0.3, 0, 1.0), Vector3(0, 0, 0.9), Vector3(-0.3, 0, 1.1), Vector3(0, 0, -0.9), Vector3(0, 0, 2.2)]:
		zs.append(_zombie(at, Vector3.ZERO))
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-30, -30, 60, 60)
	var n := c.melee_strike(pl, zs, grid)
	var hps: Array = []
	for z: Zombie in zs:
		hps.append(z.hp)
	for z: Zombie in zs:
		z.queue_free()
	if n != 1:
		return "the knife hit %d" % n
	return "" if hps == [90.0, 30.0, 90.0, 90.0, 90.0] else "hp %s" % [hps]


func test_the_machete_cleaves_the_three_closest_in_the_arc() -> String:
	var c := Combat.new()
	var pl := Player.new()
	pl.wield(Melee.create("machete"))
	var zs: Array = []
	for at in [Vector3(0, 0, 1.2), Vector3(0.6, 0, 1.5), Vector3(0, 0, 1.8), Vector3(-0.4, 0, 2.2), Vector3(0, 0, -1.2), Vector3(3.5, 0, 0.5)]:
		var z := _zombie(at, Vector3.ZERO)
		z.hp = 200.0
		zs.append(z)
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-30, -30, 60, 60)
	var n := c.melee_strike(pl, zs, grid)
	var hps: Array = []
	for z: Zombie in zs:
		hps.append(z.hp)
	for z: Zombie in zs:
		z.queue_free()
	if n != 3:
		return "the machete hit %d" % n
	return "" if hps == [80.0, 80.0, 80.0, 200.0, 200.0, 200.0] else "hp %s" % [hps]


func test_the_knife_kills_round_1_in_one_and_rounds_2_to_9_in_two() -> String:
	var dmg := float(Melee.WEAPONS.knife.dmg)
	if dmg < Horde.wave_hp(1):
		return "round 1 walker %.0f hp against %.0f" % [Horde.wave_hp(1), dmg]
	for r in range(2, 10):
		if dmg >= Horde.wave_hp(r) or dmg * 2.0 < Horde.wave_hp(r):
			return "round %d walker %.0f hp against %.0f" % [r, Horde.wave_hp(r), dmg]
	return "" if dmg * 2.0 < Horde.wave_hp(10) else "round 10 still falls in two"


func test_melee_kill_pays_melee_points() -> String:
	var c := Combat.new()
	var pl := Player.new()
	var z := _zombie(Vector3(0, 0, 1.0), Vector3.ZERO)
	z.hp = 50.0
	c.melee_strike(pl, [z], null)
	var dead := not z.alive
	z.queue_free()
	return "" if dead and c.points == int(Melee.WEAPONS.knife.points) else "dead %s points %d" % [dead, c.points]


func test_melee_not_through_walls() -> String:
	var c := Combat.new()
	var pl := Player.new()
	var z := _zombie(Vector3(0, 0, 1.1), Vector3.ZERO)
	if Melee.targets(pl.pos, pl.facing, [z], null, pl.melee).is_empty():
		z.queue_free()
		return "out of reach even without the wall"
	var grid := WorldGrid.new([{ "type": "box", "min": [-2, 0.45], "max": [2, 0.6], "h": 2.5, "kind": "building" }])
	grid.bounds = Rect2(-30, -30, 60, 60)
	var n := c.melee_strike(pl, [z], grid)
	z.queue_free()
	return "" if n == 0 else "cut through the wall"


func test_switch_then_swing_timing() -> String:
	var pl := Player.new()
	pl.select(1)
	if pl.weapon != "knife":
		return "weapon %s" % pl.weapon
	var t := 0.0
	var swing_at := -1.0
	var strike_at := -1.0
	var first := true
	while t < 1.2 and strike_at < 0.0:
		var r := pl.update(DT, { "fire_down": true, "fire_pressed": first }, null)
		first = false
		t += DT
		if swing_at < 0.0 and pl.events.has("swing"):
			swing_at = t
		if r.has("strike"):
			strike_at = t
	if absf(swing_at - Melee.SWITCH_T) > 2.0 * DT:
		return "swing started at %.3f" % swing_at
	var want := swing_at + float(Melee.WEAPONS.knife.hitAt) * float(Melee.WEAPONS.knife.swing)
	return "" if absf(strike_at - want) < 2.0 * DT else "strike at %.3f want %.3f" % [strike_at, want]


func test_bow_wont_fire_mid_switch() -> String:
	var pl := Player.new()
	pl.select(1)
	pl.update(0.4, {}, null)
	pl.select(0)
	var r := pl.update(DT, { "fire_down": true, "fire_pressed": true }, null)
	return "" if r.is_empty() else "fired while the bow was still coming up"


func test_hunter_dies_at_zero() -> String:
	var pl := Player.new()
	if pl.hurt(60.0, Vector3(0, 0, -1)):
		return "died at 40 hp"
	if pl.vel.z < 4.9:
		return "knockback %s" % pl.vel
	if not pl.hurt(60.0, Vector3(0, 0, -1)):
		return "survived"
	var ammo := pl.ammo
	var r := pl.update(DT, { "fire_down": true, "fire_pressed": true, "move": Vector2(1, 0) }, null)
	if not r.is_empty() or pl.ammo != ammo:
		return "fired dead"
	return "" if not pl.alive and pl.hp == 0.0 else "alive %s hp %f" % [pl.alive, pl.hp]


func test_aim_assist_snaps_to_torso() -> String:
	var cam := IsoCamera.new()
	_root().add_child(cam)
	cam.make_current()
	cam.snap(Vector3.ZERO)
	var z := _zombie(Vector3(1, 0, 1))
	var s := cam.unproject_position(_center(z, "torso"))
	var near := Combat.assist(s + Vector2(25, 0), [z], cam)
	var far := Combat.assist(s + Vector2(50, 0), [z], cam)
	cam.queue_free()
	z.queue_free()
	if near != z:
		return "no snap at 25 px"
	return "" if far == null else "snapped at 50 px"
