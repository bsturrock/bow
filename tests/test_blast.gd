extends RefCounted
## Explosive arrows (spec "Explosive arrow"): they lodge in whatever they hit, the body they're in
## bursts from the inside after a 0.6 s fuse, the blast reaches 2.5 m with damage falling off, walls
## block it, survivors can lose legs (crawlers) and arms, and no body is blown through a wall or roof.
## Physics: run with --fixed-fps 60.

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


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _steps(n: int) -> void:
	for i in n:
		await _tree().physics_frame


## { combat, corpses, grid, arrows, bombs, fx, zombies } around `cols`; the dice always show `dice`.
func _scene(cols: Array = [], dice := 0.99, roofs := {}) -> Dictionary:
	var root := _tree().root
	var w := PhysicsWorld.new()
	root.add_child(w)
	w.build(cols, roofs)
	var c := Corpses.new()
	c.world = w
	root.add_child(c)
	var grid := WorldGrid.new(cols)
	grid.bounds = Rect2(-40, -40, 80, 80)
	var gore := Gore.new()
	root.add_child(gore)
	var fx := Fx.new()
	root.add_child(fx)
	var cb := Combat.new()
	cb.grid = grid
	cb.gore = gore
	cb.fx = fx
	cb.roll = func() -> float: return dice
	var ar := Arrows.new()
	root.add_child(ar)
	var zs: Array = []
	ar.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary: return Combat.ray_flesh(zs, c, p0, p1, ig)
	ar.on_flesh = cb.arrow_hit
	var bm := Bombs.new()
	bm.combat = cb
	bm.arrows = ar
	bm.fx = fx
	bm.zombies = zs
	bm.corpses = c
	root.add_child(bm)
	ar.on_land = bm.arm
	return { "combat": cb, "corpses": c, "grid": grid, "arrows": ar, "bombs": bm, "fx": fx, "zombies": zs }


func _zombie(sc: Dictionary, at: Vector3, hp := 90.0, face := Vector3(0, 0, -10)) -> Zombie:
	var z := Zombie.new()
	z.corpses = sc.corpses
	_tree().root.add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, "walker", hp, at, false, face)
	var pl := Player.new()
	pl.pos = face
	z.update(1.0 / 30.0, { "player": pl, "grid": sc.grid, "nav": null, "others": [z],
		"hurt_player": func(_d: float, _s: Zombie) -> void: pass })
	(sc.zombies as Array).append(z)
	return z


## Flies an explosive shot and runs the world for `secs` (arrows, bombs); returns the arrow events.
func _fire(sc: Dictionary, from: Vector3, at: Vector3, secs: float, power := 0.6, dmg := 10.0) -> Array:
	var ar: Arrows = sc.arrows
	ar.fire(from, (at - from).normalized(), { "speed": 50.0, "power": power, "dmg": dmg, "range": 40.0, "explosive": true })
	return _run(sc, secs)


func _run(sc: Dictionary, secs: float) -> Array:
	var ev: Array = []
	for i in roundi(secs / DT):
		ev.append_array((sc.arrows as Arrows).update(DT, sc.grid))
		(sc.bombs as Bombs).update(DT)
		(sc.fx as Fx).update(DT)
	return ev


func _popups(cb: Combat) -> Array:
	return cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "popup").map(func(e: Dictionary) -> String: return e.text)


func _sounds(cb: Combat) -> Array:
	return cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(func(e: Dictionary) -> String: return e.cue)


func _loose(rd: Ragdoll) -> int:
	var n := 0
	for p in rd.parts:
		if p.parent != "" and (p.joint == null or p.destroyed):
			n += 1
	return n


func test_lodges_then_bursts_from_inside() -> String:
	var sc := _scene([], 0.1)
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO)
	var torso := z.mesh_of("torso").global_position
	var ev := _fire(sc, torso + Vector3(0, 0, -4), torso, 0.25)
	if ev.is_empty() or ev[0].kind != "stick" or ev[0].on != "flesh":
		return "didn't lodge: %s" % [ev]
	var bm: Bombs = sc.bombs
	if bm.list.size() != 1 or (sc.arrows as Arrows).stuck.size() != 1 or (sc.arrows as Arrows).stuck[0].recoverable:
		return "not armed (bombs %d stuck %d)" % [bm.list.size(), (sc.arrows as Arrows).stuck.size()]
	_run(sc, 0.25)  # ~0.42 s into the fuse: still ticking
	if not z.alive or bm.list.size() != 1:
		return "went off early"
	var glow: OmniLight3D = bm.list[0].glow
	if glow.light_energy <= 0.0:
		return "no glow"
	_run(sc, 0.2)
	if z.alive or not bm.list.is_empty():
		return "didn't go off (alive %s)" % z.alive
	var rd := z.corpse
	if rd == null or _loose(rd) < 6:
		return "only %d of 9 parts came off" % (_loose(rd) if rd else 0)
	if not (sc.arrows as Arrows).stuck.is_empty():
		return "the arrow is still there"
	if not _popups(cb).has("BURST"):
		return "popups %s" % [_popups(cb)]
	var snd := _sounds(cb)
	if not snd.has("fuse") or snd.count("blast") != 1 or snd.has("splatter"):
		return "sounds %s" % [snd]
	return "" if (sc.fx as Fx).n > 0 else "no smoke"


func test_radius_and_falloff() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var near := _zombie(sc, Vector3(2.0, 0, 0))                 # k 0.2: 0.48 of 260 still kills at round 1
	var far := _zombie(sc, Vector3(0, 0, 3.0))                  # past 2.5 m plus its own radius
	var tough_in := _zombie(sc, Vector3(0.6, 0, -0.5), 5000.0)
	var tough_out := _zombie(sc, Vector3(-1.6, 0, -1.6), 5000.0)
	var kills := cb.blast(Vector3(0, 0.1, 0), 45.0, null, sc.zombies, sc.corpses)
	if near.alive or kills != 1:
		return "near alive %s kills %d" % [near.alive, kills]
	if far.hp != far.max_hp:
		return "far one hurt (%.0f)" % (far.max_hp - far.hp)
	if tough_in.max_hp - tough_in.hp <= tough_out.max_hp - tough_out.hp:
		return "no falloff: %.0f close vs %.0f further" % [tough_in.max_hp - tough_in.hp, tough_out.max_hp - tough_out.hp]
	if _popups(cb).has("BURST"):
		return "burst popup without a host"
	return ""


func test_walls_block_the_blast() -> String:
	var wall := [{ "type": "box", "min": [-2.0, 0.8], "max": [2.0, 1.1], "h": 3.0, "kind": "building" }]
	var sc := _scene(wall)
	var behind := _zombie(sc, Vector3(0, 0, 1.7))
	var open := _zombie(sc, Vector3(0, 0, -1.7))
	(sc.combat as Combat).blast(Vector3(0, 0.1, 0), 45.0, null, sc.zombies, sc.corpses)
	if behind.hp != behind.max_hp:
		return "hurt through the wall"
	return "" if not open.alive else "the open side survived"


func test_survivors_lose_legs_and_arms() -> String:
	var sc := _scene([], 0.4)   # legs (50%) go, arms (35%) stay
	var z := _zombie(sc, Vector3(0, 0, 1.0), 5000.0)
	(sc.combat as Combat).blast(Vector3(0, 0.1, 0), 45.0, null, sc.zombies, sc.corpses)
	if not z.alive or not z.crawler:
		return "alive %s crawler %s" % [z.alive, z.crawler]
	if z.mesh_of("armUL") == null or z.mesh_of("armUR") == null:
		return "arms went on a 0.4 roll"
	var sc2 := _scene([], 0.2)
	var z2 := _zombie(sc2, Vector3(0, 0, 1.0), 5000.0)
	(sc2.combat as Combat).blast(Vector3(0, 0.1, 0), 45.0, null, sc2.zombies, sc2.corpses)
	if z2.mesh_of("armUL") != null or z2.mesh_of("armUR") != null:
		return "arms stayed on a 0.2 roll"
	var sc3 := _scene([], 0.99)
	var z3 := _zombie(sc3, Vector3(0, 0, 1.0), 5000.0)
	(sc3.combat as Combat).blast(Vector3(0, 0.1, 0), 45.0, null, sc3.zombies, sc3.corpses)
	return "" if not z3.crawler and z3.off.is_empty() else "limbs went on a 0.99 roll"


func test_lodged_in_the_world() -> String:
	var rock := [{ "type": "box", "min": [3.0, -0.5], "max": [3.6, 0.5], "h": 1.2, "kind": "stone" }]
	var sc := _scene(rock)
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3(0, 0, 1.6))
	var ev := _fire(sc, Vector3(0, 1.2, -1.0), Vector3(0, 0, 0.3), 0.2)
	if ev.is_empty() or ev[0].kind != "stick" or ev[0].on != "ground":
		return "didn't stick in the ground: %s" % [ev]
	_run(sc, 0.7)
	if z.alive:
		return "zombie 1.6 m away survived"
	if _popups(cb).has("BURST") or not (sc.arrows as Arrows).stuck.is_empty():
		return "popups %s stuck %d" % [_popups(cb), (sc.arrows as Arrows).stuck.size()]
	if _sounds(cb).count("blast_ground") != 1 or _sounds(cb).has("blast"):
		return "sounds %s" % [_sounds(cb)]
	if (sc.fx as Fx).n < 20:
		return "no chips (%d)" % (sc.fx as Fx).n
	# stone: it lodges instead of glancing off
	ev = _fire(sc, Vector3(0, 0.6, 0), Vector3(3.0, 0.6, 0), 0.2)
	if ev.is_empty() or ev[0].kind != "stick" or (sc.bombs as Bombs).list.size() != 1:
		return "off the stone: %s" % [ev]
	return ""


func test_never_passes_or_pins() -> String:
	var wall := [{ "type": "box", "min": [-2.0, 1.4], "max": [2.0, 1.7], "h": 3.0, "kind": "building" }]
	var sc := _scene(wall, 0.1)
	var z := _zombie(sc, Vector3.ZERO)
	var head := z.mesh_of("head").global_position
	var ev := _fire(sc, head + Vector3(0, 0, -4), head, 0.2, 0.95, 400.0)
	if ev.is_empty() or ev[0].kind != "stick":
		return "events %s" % [ev]
	var rd := z.corpse
	if z.alive or rd == null or rd.part("head").destroyed or rd.pinned():
		return "alive %s head gone %s pinned %s" % [z.alive, rd.part("head").destroyed if rd else false, rd.pinned() if rd else false]
	_run(sc, 0.7)
	return "" if rd.part("head").destroyed or _loose(rd) >= 6 else "the body didn't burst (%d loose)" % _loose(rd)


func _room(x0: float, z0: float, w: float, h: float) -> Array:
	var t := 0.3
	var x1 := x0 + w
	var z1 := z0 + w
	return [
		{ "type": "box", "min": [x0 - t, z0 - t], "max": [x1 + t, z0], "h": h, "kind": "building" },
		{ "type": "box", "min": [x0 - t, z1], "max": [x1 + t, z1 + t], "h": h, "kind": "building" },
		{ "type": "box", "min": [x0 - t, z0], "max": [x0, z1], "h": h, "kind": "building" },
		{ "type": "box", "min": [x1, z0], "max": [x1 + t, z1], "h": h, "kind": "building" },
	]


## Spec testing: no ragdoll ends up inside a wall or above a ceiling after 300 random explosions.
func test_300_blasts_keep_bodies_in_their_rooms() -> String:
	var cols: Array = []
	var roofs := {}
	var rooms: Array = []
	for k in 3:
		var x0 := k * 12.0
		cols.append_array(_room(x0, 0, 6.0, 2.6))
		roofs["r%d" % k] = { "kind": "zone", "h": 2.6, "rects": [[x0, x0 + 6.0, 0, 6.0]] }
		rooms.append(Rect2(x0, 0, 6, 6))
	var sc := _scene(cols, 0.3, roofs)
	var cb: Combat = sc.combat
	var bodies: Array = []
	for k in 3:
		var r: Rect2 = rooms[k]
		for i in 6:
			var z := _zombie(sc, Vector3(r.position.x + randf_range(1.0, 5.0), 0, r.position.y + randf_range(1.0, 5.0)),
				90.0, Vector3(r.position.x + 3.0, 0, r.position.y + 3.0))
			var rd := z.die(Vector3.ZERO, 0.0)
			z.queue_free()
			bodies.append([rd, r])
	(sc.zombies as Array).clear()
	for n in 300:
		var e: Array = bodies[randi() % bodies.size()]
		var r: Rect2 = e[1]
		var host: Ragdoll = e[0] if n % 3 == 0 else null
		var at := Vector3(r.position.x + randf_range(0.5, 5.5), randf_range(0.1, 1.5), r.position.y + randf_range(0.5, 5.5))
		if host:
			var m := host.main()
			if not m.is_empty() and m.body:
				at = (m.body as Node3D).global_position
		cb.blast(at, 45.0, host, [], sc.corpses)
		cb.events.clear()
		await _steps(2)
	await _steps(120)
	for e in bodies:
		var rd: Ragdoll = e[0]
		var r: Rect2 = e[1]
		for p in rd.parts:
			if p.destroyed or p.body == null:
				continue
			var b: Vector3 = (p.body as Node3D).global_position
			if b.x < r.position.x or b.x > r.end.x or b.z < r.position.y or b.z > r.end.y or b.y < -0.05 or b.y > 2.6:
				return "%s got out of its room to %s (room %s)" % [p.name, b, r]
	return ""


## The one it's lodged in takes HOST_MULT times the centre damage, not a certain kill: a tough one lives,
## maimed and thrown, and doesn't burst.
func test_a_tough_host_lives_through_it() -> String:
	var sc := _scene([], 0.99)
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO, 5000.0)
	var torso := z.mesh_of("torso").global_position
	cb.blast(torso, 45.0, z, sc.zombies, sc.corpses, "flesh")
	var took := z.max_hp - z.hp
	if not z.alive or absf(took - (170.0 + 90.0) * Combat.HOST_MULT) > 0.5:
		return "alive %s, took %.0f" % [z.alive, took]
	if _popups(cb).has("BURST") or z.stagger <= 0.0:
		return "popups %s stagger %.1f" % [_popups(cb), z.stagger]
	# and a weak one still bursts
	var weak := _zombie(sc, Vector3(6, 0, 0), 90.0)
	cb.events.clear()
	cb.blast(weak.mesh_of("torso").global_position, 45.0, weak, sc.zombies, sc.corpses, "flesh")
	return "" if not weak.alive and _popups(cb).has("BURST") else "the weak one: alive %s popups %s" % [weak.alive, _popups(cb)]
