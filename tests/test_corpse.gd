extends RefCounted
## Bodies on the ground (web main.js kill / onArrowHitFlesh corpse branch / explodePart /
## severRagdollPart / meleeHit): kills hand over to ragdolls, arrows shove and stick in them, heads
## burst, limbs come off, strong shots pin bodies to walls and pulling the arrow drops them.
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


## { combat, corpses, grid, arrows } around `cols` (slice-style colliders); the dice always show `dice`.
func _scene(cols: Array = [], dice := 0.99) -> Dictionary:
	var w := PhysicsWorld.new()
	_tree().root.add_child(w)
	w.build(cols)
	var c := Corpses.new()
	c.world = w
	_tree().root.add_child(c)
	var grid := WorldGrid.new(cols)
	grid.bounds = Rect2(-30, -30, 60, 60)
	var gore := Gore.new()
	_tree().root.add_child(gore)
	c.on_pool = func(x: float, z: float, r: float) -> void: gore.pool(x, z, r)
	var cb := Combat.new()
	cb.grid = grid
	cb.gore = gore
	cb.roll = func() -> float: return dice
	var ar := Arrows.new()
	_tree().root.add_child(ar)
	var zs: Array = []
	ar.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary: return Combat.ray_flesh(zs, c, p0, p1, ig)
	ar.on_flesh = cb.arrow_hit
	return { "combat": cb, "corpses": c, "grid": grid, "arrows": ar, "zombies": zs, "gore": gore }


func _zombie(sc: Dictionary, at: Vector3, face := Vector3(0, 0, 10)) -> Zombie:
	var z := Zombie.new()
	z.corpses = sc.corpses
	_tree().root.add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, "walker", 90.0, at, false, face)
	var pl := Player.new()
	pl.pos = face
	z.update(1.0 / 30.0, { "player": pl, "grid": sc.grid, "nav": null, "others": [z],
		"hurt_player": func(_d: float, _s: Zombie) -> void: pass })
	(sc.zombies as Array).append(z)
	return z


func _center(z: Zombie, part: String) -> Vector3:
	return z.meshes[z.parts.find(part)].global_position


## Flies a shot from `from` along `dir` (power `power`) for up to `frames`; returns the arrow events.
func _shoot(sc: Dictionary, from: Vector3, dir: Vector3, power: float, dmg := 45.0, frames := 30) -> Array:
	var shot := Bow.create()
	shot.range = 30.0
	shot.power = power
	shot.dmg = dmg
	var ar: Arrows = sc.arrows
	ar.fire(from, dir, shot)
	var ev: Array = []
	for i in frames:
		ev.append_array(ar.update(DT, sc.grid))
		await _tree().physics_frame
		if ar.flying.is_empty():
			break
	return ev


func _sounds(cb: Combat) -> Array:
	return cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(func(e: Dictionary) -> String: return e.cue)


func _popups(cb: Combat) -> Array:
	return cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "popup").map(func(e: Dictionary) -> String: return e.text)


func test_arrow_shoves_and_sticks_in_a_body() -> String:
	var sc := _scene()
	var z := _zombie(sc, Vector3.ZERO)
	(sc.combat as Combat).kill(z, "torso", _center(z, "torso"), Vector3(0, 0, 1), 0.3)
	var rd := z.corpse
	await _steps(150)
	var torso: RigidBody3D = rd.part("torso").body
	var t0 := torso.global_position
	var ev := await _shoot(sc, t0 + Vector3(-3, 1.2, 0), (t0 - (t0 + Vector3(-3, 1.2, 0))).normalized(), 0.55)
	var ar: Arrows = sc.arrows
	if ar.stuck.size() != 1:
		return "stuck %d (events %s)" % [ar.stuck.size(), ev.map(func(e: Dictionary) -> String: return e.kind)]
	var node: Node3D = ar.stuck[0].node
	if Arrows.host_of(node) != rd:
		return "arrow not in the body (host %s)" % Arrows.host_of(node)
	await _steps(10)
	var moved := torso.global_position.distance_to(t0)
	return "" if moved > 0.02 else "body didn't budge (%.3f m)" % moved


func test_strong_head_kill_bursts_the_head() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO)
	var a := { "ignore": [] }
	cb.roll = func() -> float: return 0.0   # (a burst: Combat.HEAD_BURST)
	var res := cb.kill(z, "head", _center(z, "head"), Vector3(0, 0, 1), 0.8, { "arrow": a })
	var rd := z.corpse
	if res != "pass" or not rd.part("head").destroyed or not a.ignore.has(rd):
		return "result %s, head destroyed %s" % [res, rd.part("head").destroyed]
	if cb.stats.heads != 1 or not _popups(cb).has("HEADSHOT"):
		return "stats %s popups %s" % [cb.stats, _popups(cb)]
	var z2 := _zombie(sc, Vector3(4, 0, 0))
	res = cb.kill(z2, "head", _center(z2, "head"), Vector3(0, 0, 1), 0.4, { "arrow": { "ignore": [] } })
	if res != "stick" or z2.corpse.part("head").destroyed:
		return "a weak headshot burst it (%s)" % res
	# (2026-12-04) the roll against it: the head stays on, the arrow in it; an arrow that's burst one bursts the next
	cb.roll = func() -> float: return 0.99
	var z3 := _zombie(sc, Vector3(8, 0, 0))
	res = cb.kill(z3, "head", _center(z3, "head"), Vector3(0, 0, 1), 0.9, { "arrow": { "ignore": [] } })
	if res != "stick" or z3.corpse.part("head").destroyed:
		return "burst against the roll (%s)" % res
	var z4 := _zombie(sc, Vector3(12, 0, 0))
	res = cb.kill(z4, "head", _center(z4, "head"), Vector3(0, 0, 1), 0.9, { "arrow": a })
	if res != "pass" or not z4.corpse.part("head").destroyed:
		return "the bursting arrow didn't burst the next in line (%s)" % res
	await _steps(2)
	return ""


func test_strong_limb_kill_can_take_it_off() -> String:
	var sc := _scene([], 0.1)
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO)
	cb.kill(z, "armUL", _center(z, "armUL"), Vector3(1, 0, 0), 0.9)
	var off := z.corpse.part("armUL").joint == null
	if not off or cb.stats.limbs != 1 or not _popups(cb).has("DISMEMBERED") or _popups(cb).has("KILL"):
		return "off %s stats %s popups %s" % [off, cb.stats, _popups(cb)]
	var sc2 := _scene([], 0.9)
	var z2 := _zombie(sc2, Vector3(5, 0, 0))
	(sc2.combat as Combat).kill(z2, "armUL", _center(z2, "armUL"), Vector3(1, 0, 0), 0.9)
	if z2.corpse.part("armUL").joint == null:
		return "came off on a bad roll"
	return "" if _popups(sc2.combat).has("KILL") else "no KILL popup"


func test_corpse_head_bursts_under_a_strong_arrow() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO)
	cb.kill(z, "torso", _center(z, "torso"), Vector3(0, 0, 1), 0.2)
	var rd := z.corpse
	var head: MeshInstance3D = rd.part("head").mesh
	var hp := head.global_position
	var res := cb.arrow_hit({ "power": 0.6, "dmg": 45.0 }, { "target": rd, "part": "head", "mesh": head, "point": hp,
		"normal": Vector3.UP }, Vector3(0, -1, 0))
	await _steps(2)
	return "" if res == "pass" and rd.part("head").destroyed else "result %s" % res


func test_strong_kill_shot_pins_the_body_and_pulling_it_drops_it() -> String:
	# a plank wall 1.5 m behind the zombie
	var wall := { "type": "box", "min": [-3.0, 1.5], "max": [3.0, 1.8], "h": 3.0, "kind": "building" }
	var sc := _scene([wall])
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3.ZERO, Vector3(0, 0, -10))
	z.hp = 10.0
	var t := _center(z, "torso")
	var ev := await _shoot(sc, t + Vector3(0, 0, -5), Vector3(0, 0, 1), 0.95)
	var kinds: Array = ev.map(func(e: Dictionary) -> String: return e.kind)
	var rd := z.corpse
	if rd == null or not kinds.has("pinned") or not rd.pinned():
		return "not pinned: events %s popups %s" % [kinds, _popups(cb)]
	if cb.stats.pinned != 1 or not _popups(cb).has("PINNED"):
		return "stats %s popups %s" % [cb.stats, _popups(cb)]
	await _steps(120)
	var torso: RigidBody3D = rd.part("torso").body
	var tp := torso.global_position
	if tp.z < 1.0 or tp.z > 1.5 or tp.y < 0.6:
		return "torso not hanging on the wall: %s" % tp
	# walk up and pull the arrow out of the wall
	var ar: Arrows = sc.arrows
	var pl := Player.new()
	pl.pos = Vector3(0, 0, 0.9)
	pl.ammo = 0
	if ar.update_pickup(DT, pl) != 1:
		return "couldn't pull the arrow (stuck %s)" % [ar.stuck.map(func(r: Dictionary) -> Vector3: return r.at)]
	if rd.pinned():
		return "still pinned after the arrow came out"
	await _steps(120)
	var tp2 := torso.global_position
	# off the wall: down on the ground or slumped against it
	return "" if tp2.y < minf(0.55, tp.y - 0.2) else "body didn't drop (%s, pinned at %s)" % [tp2, tp]


func test_machete_kill_can_take_the_head() -> String:
	var sc := _scene([], 0.1)
	var cb: Combat = sc.combat
	var z := _zombie(sc, Vector3(0, 0, 1.2), Vector3(0, 0, -10))
	z.hp = 10.0
	var pl := Player.new()
	pl.pos = Vector3.ZERO
	pl.facing = 0.0
	pl.select(1)
	cb.melee_strike(pl, [z], sc.grid)
	var rd := z.corpse
	if rd == null:
		return "no kill"
	await _steps(2)
	if rd.part("head").joint != null:
		return "head still on"
	if not (_sounds(cb).has("machete_hit") and _sounds(cb).has("splatter")):
		return "sounds %s" % [_sounds(cb)]
	return "" if _popups(cb).has("DECAPITATED") else "popups %s" % [_popups(cb)]


func test_kills_bleed_and_bodies_pool() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var g: Gore = sc.gore
	var z := _zombie(sc, Vector3.ZERO)
	z.hp = 10.0
	var t := _center(z, "torso")
	await _shoot(sc, t + Vector3(0, 0, -5), Vector3(0, 0, 1), 0.6)
	if z.corpse == null:
		return "no kill"
	if g.p_n < 30 or g.g_count < 3:
		return "spray %d droplets %d gibs" % [g.p_n, g.g_count]
	var torso: MeshInstance3D = z.corpse.part("torso").mesh
	var wounds := torso.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).mesh is BoxMesh)
	if wounds.is_empty():
		return "no wound on the torso"
	for i in 90:
		g.update(DT)
		await _tree().physics_frame
	return "" if not g.pools.is_empty() else "no pool under the body (decals %d)" % g.d_count


func test_severing_pumps_both_stumps() -> String:
	var sc := _scene([], 0.1)
	var cb: Combat = sc.combat
	var g: Gore = sc.gore
	var z := _zombie(sc, Vector3.ZERO)
	cb.kill(z, "torso", _center(z, "torso"), Vector3(1, 0, 0), 0.2)
	g.emitters.clear()
	cb.sever_part(z.corpse, "armUR", Vector3(1, 0, 0), 0.8)
	var objs: Array = g.emitters.map(func(e: Dictionary) -> Node: return e.obj)
	var rd := z.corpse
	if objs.size() != 2 or not objs.has(rd.part("torso").mesh) or not objs.has(rd.part("armUR").mesh):
		return "spurts on %s" % [objs]
	cb.explode_part(rd, "head", Vector3(1, 0, 0))
	if _sounds(cb).count("splatter") != 1 or _sounds(cb).count("head_burst") != 1:
		return "sounds %s" % [_sounds(cb)]
	await _steps(2)
	return "" if g.emitters.size() == 3 and g.g_count >= 21 else "after the head: %d spurts, %d gibs" % [g.emitters.size(), g.g_count]
