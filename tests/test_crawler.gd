extends RefCounted
## Limbs off living zombies (web severLive) and crawlers (spec): a strong arrow takes an arm off and
## the zombie keeps coming; a leg off drops it to the ground, crawling slower and biting from 1.1 m;
## crawlers still count for the wave.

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


func _grid() -> WorldGrid:
	var g := WorldGrid.new([])
	g.bounds = Rect2(-30, -30, 60, 60)
	return g


func _zombie(variant: String, at: Vector3, face: Vector3) -> Zombie:
	var z := Zombie.new()
	_root().add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, variant, 90.0, at, false, face)
	return z


## Runs z for `secs` against a hunter standing at pl.pos; returns how many blows landed.
func _run(z: Zombie, pl: Player, secs: float) -> int:
	var hits := [0]
	var ctx := { "player": pl, "grid": _grid(), "nav": null, "others": [z],
		"hurt_player": func(_d: float, _s: Zombie) -> void: hits[0] += 1 }
	for i in int(secs / DT):
		z.update(DT, ctx)
	return hits[0]


func _combat(dice: float) -> Combat:
	var c := Combat.new()
	c.roll = func() -> float: return dice
	return c


func _hit(c: Combat, z: Zombie, part: String, power: float) -> String:
	var m := z.mesh_of(part)
	return c.arrow_hit({ "power": power, "dmg": 10.0 }, { "target": z, "part": part, "mesh": m, "point": m.global_position,
		"normal": Vector3(0, 0, -1) }, Vector3(0, 0, 1))


func _popups(c: Combat) -> Array:
	return c.events.filter(func(e: Dictionary) -> bool: return e.kind == "popup").map(func(e: Dictionary) -> String: return e.text)


func test_strong_arm_hit_takes_the_arm_off() -> String:
	var pl := Player.new()
	pl.pos = Vector3(0, 0, 8)
	var z := _zombie("walker", Vector3.ZERO, pl.pos)
	_run(z, pl, 0.1)
	var c := _combat(0.5)
	var arm_at := z.mesh_of("armUL").global_position
	if _hit(c, z, "armUL", 0.75) != "stick":
		return "arrow didn't stick"
	if not z.alive or z.mesh_of("armUL") != null or z.mesh_of("armLL") != null:
		return "arm still on (alive %s)" % z.alive
	if not _popups(c).has("ARM OFF") or c.stats.limbs != 1:
		return "popups %s stats %s" % [_popups(c), c.stats]
	# no longer hittable on the zombie
	var r := z.ray(arm_at + Vector3(0, 0, -1), arm_at + Vector3(0, 0, 1))
	if not r.is_empty() and r.part in ["armUL", "armLL"]:
		return "the lost arm still takes hits"
	var z0 := z.pos.z
	_run(z, pl, 2.0)
	if z.crawler or z.pos.z - z0 < 1.0:
		return "stopped coming (moved %.2f, crawler %s)" % [z.pos.z - z0, z.crawler]
	# a bad roll leaves the arm on
	var z2 := _zombie("walker", Vector3(3, 0, 0), pl.pos)
	_run(z2, pl, 0.1)
	_hit(_combat(0.7), z2, "armUR", 0.75)
	return "" if z2.mesh_of("armUR") != null else "arm came off on a 0.7 roll"


func test_weak_hits_take_nothing() -> String:
	var pl := Player.new()
	pl.pos = Vector3(0, 0, 8)
	var z := _zombie("walker", Vector3.ZERO, pl.pos)
	_run(z, pl, 0.1)
	var c := _combat(0.0)
	_hit(c, z, "armUL", 0.6)
	_hit(c, z, "legUL", 0.6)
	return "" if z.mesh_of("armUL") != null and z.mesh_of("legUL") != null and not z.crawler else "a weak hit took a limb"


func test_leg_off_makes_a_crawler() -> String:
	var pl := Player.new()
	pl.pos = Vector3(0, 0, 10)
	var z := _zombie("walker", Vector3.ZERO, pl.pos)
	_run(z, pl, 0.1)
	var c := _combat(0.1)
	_hit(c, z, "legUL", 0.8)
	if not z.crawler or z.mesh_of("legUL") != null or z.mesh_of("legLL") != null:
		return "no crawler (crawler %s)" % z.crawler
	if not _popups(c).has("LEG OFF"):
		return "popups %s" % [_popups(c)]
	_run(z, pl, 0.5)
	var torso_y := z.mesh_of("torso").global_position.y
	var head_y := z.mesh_of("head").global_position.y
	if torso_y > 0.45 or head_y > 0.75:
		return "not down after 0.5 s: torso %.2f head %.2f" % [torso_y, head_y]
	var z0 := z.pos.z
	_run(z, pl, 3.0)
	var v := (z.pos.z - z0) / 3.0
	if absf(z.speed - 0.9) > 1e-4 or v < 0.7 or v > 0.95:
		return "crawls at %.2f m/s (speed %.2f)" % [v, z.speed]
	# a bad roll: the leg stays
	var z2 := _zombie("runner", Vector3(3, 0, 0), pl.pos)
	_run(z2, pl, 0.1)
	_hit(_combat(0.2), z2, "legUR", 0.8)
	if z2.crawler:
		return "crawler on a 0.2 roll"
	z2.sever("legLR")  # the shin is enough
	return "" if z2.crawler and absf(z2.speed - 1.4) < 1e-4 else "runner crawler speed %.2f" % z2.speed


func test_crawler_bites_from_close() -> String:
	var pl := Player.new()
	pl.pos = Vector3(0, 0, 3)
	var z := _zombie("walker", Vector3.ZERO, pl.pos)
	_run(z, pl, 0.1)
	z.sever("legUR")
	var bites := _run(z, pl, 5.0)
	var d := Vector2(z.pos.x - pl.pos.x, z.pos.z - pl.pos.z).length()
	if bites < 1:
		return "never bit (ended %.2f m away)" % d
	if d > Zombie.BITE or d < 0.5:  # stops short of the bite range, not on top of him
		return "bit from %.2f m" % d
	return "" if absf(z.dmg - float(Zombie.VARIANTS.walker.dmg)) < 1e-4 else "damage %.1f" % z.dmg


func test_crawlers_count_for_the_wave() -> String:
	var g := _grid()
	var h := Horde.new()
	_root().add_child(h)
	h.setup(g, [[20, 0, "v"]], looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), defs, clips)
	h.start_wave(1)
	h.to_spawn = 0
	var z := h.spawn_at("walker", Vector3(5, 0, 5), 90.0, false)
	z.sever("legUL")
	var pl := Player.new()
	pl.pos = Vector3(5, 0, 12)
	for i in 30:
		h.update(DT, { "player": pl, "grid": g, "hurt_player": func(_d: float, _s: Zombie) -> void: pass })
	var out := ""
	if h.alive_count() != 1 or h.left() != 1 or h.state != "active":
		out = "alive %d left %d state %s" % [h.alive_count(), h.left(), h.state]
	h.queue_free()
	return out
