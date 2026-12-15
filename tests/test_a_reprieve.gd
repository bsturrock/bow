extends RefCounted

const DT := 1.0 / 60.0
const BOUNDS := Rect2(-50, -50, 100, 100)
const HIM := Vector3(0, 0, 0)

var defs: Array = []
var clips: ZombieClips
var _made: Array = []


func setup() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Slice.DIR + "meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()


class World:
	var era: EraWorld
	var horde: Horde
	var light := DrownedLight.new()
	var him := Player.new()
	var voices := Voices.new()
	var hits := 0
	var ctx: Dictionary

	func zombie(variant: String, at: Vector3) -> Zombie:
		return horde.spawn_at(variant, at, 100.0, false, him.pos)

	func kindle() -> void:
		light.receive()
		run(float(DrownedLight.LASTS.coming) + 0.1)
		light.kindle(false)

	func run(secs: float, lantern := false) -> void:
		for i in ceili(secs / DT):
			light.update(DT)
			var whole := light.shows_past()
			era.everywhere = whole
			era.drawn = whole
			era.lit = whole or lantern
			era.reach = light.radius(era.farthest(Vector2(him.pos.x, him.pos.z))) if whole else EraWorld.LIGHT_R
			era.update(DT, him.pos)
			horde.update(DT, ctx)
			horde.living.update()
			voices.update(DT, horde.zombies)

	func run_open(secs: float) -> int:
		var was := hits
		run(secs)
		return hits - was


func _world(spawns: Array = []) -> World:
	var w := World.new()
	var grid := WorldGrid.new([])
	grid.bounds = BOUNDS
	w.era = EraWorld.new().setup(grid, {}, [])
	w.horde = Horde.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(w.horde)
	_made.append(w.horde)
	w.horde.setup(grid, spawns, Zombie.load_looks(null), defs, clips)
	w.horde.living = Living.new().setup(w.era)
	w.horde.hold = spawns.is_empty()
	w.him.pos = HIM
	w.ctx = { "player": w.him, "grid": grid, "hurt_player": func(_d: float, _z: Zombie) -> void: w.hits += 1 }
	return w


func _wave_down_to(w: World, z: Zombie) -> void:
	w.horde.hold = false
	w.horde.start_wave(1)
	w.horde.to_spawn = 0
	w.horde.zombies = [z]


func _open_now(w: World) -> void:
	w.kindle()
	w.run(float(DrownedLight.LASTS.kindling) + DT)


func test_it_stays_open_fifteen_seconds() -> String:
	var w := _world()
	_open_now(w)
	w.run(15.0 - 0.2)
	if w.light.state != "open":
		return "it closed before 15 s: %s" % w.light.state
	w.run(0.4)
	return "" if w.light.state == "closing" else "it is still %s after 15 s" % w.light.state


func test_in_the_past_a_walker_and_a_hulk_at_his_side_never_hurt_him_and_the_hulk_is_a_man() -> String:
	var w := _world()
	var walker := w.zombie("walker", HIM + Vector3(1.0, 0, 0))
	var hulk := w.zombie("hulk", HIM + Vector3(-1.2, 0, 0.6))
	var big := hulk.body_scale
	_open_now(w)
	var hurt := 0
	var smallest := INF
	for i in ceili(float(DrownedLight.LASTS.open) / 0.5):
		hurt += w.run_open(0.5)
		if hulk.calm >= 1.0:
			smallest = minf(smallest, hulk.body_scale)
		if not walker.at_peace or not hulk.at_peace:
			return "%.1f s in, the walker %s and the hulk %s are not at peace" % [w.light.t, walker.at_peace, hulk.at_peace]
	if hurt > 0:
		return "at peace they hurt him %d times" % hurt
	if smallest < Zombie.FOLK_SCALE.x or smallest > Zombie.FOLK_SCALE.y or not is_equal_approx(hulk.look.scale.x, hulk.body_scale) \
			or not is_equal_approx(hulk.radius, Zombie.RADIUS * hulk.body_scale):
		return "in the past the hulk stands %.2f, his figure %.2f, his reach %.2f" % [smallest, hulk.look.scale.x, hulk.radius]
	if walker.vel.length() > Zombie.STROLL.y + 0.05 or hulk.vel.length() > Zombie.STROLL.y + 0.05:
		return "at peace they hurry, %.1f and %.1f m/s" % [walker.vel.length(), hulk.vel.length()]
	w.run(float(DrownedLight.LASTS.closing) + 1.0)
	if hulk.body_scale != big or hulk.at_peace or walker.at_peace:
		return "the past gone, the hulk is %.2f of %.2f and at peace %s" % [hulk.body_scale, big, hulk.at_peace]
	w.run(6.0)
	return "" if w.hits > 0 else "the past gone, they never hurt him again"


func test_in_the_lanterns_ring_the_dead_look_living_and_still_bite() -> String:
	var w := _world()
	var walker := w.zombie("walker", HIM + Vector3(1.0, 0, 0))
	w.run(4.0, true)
	var worn: bool = (w.horde.living.bodies[0].skins as Array).any(func(s: MeshInstance3D) -> bool: return s.visible)
	if not worn:
		return "in the lantern's ring the walker doesn't look living"
	if walker.at_peace or w.hits == 0:
		return "in the lantern's ring he is at peace %s, %d bites" % [walker.at_peace, w.hits]
	return ""


func test_the_dead_the_front_has_not_reached_still_hunt() -> String:
	var w := _world()
	var near := w.zombie("walker", HIM + Vector3(2.0, 0, 0))
	var far := w.zombie("jogger", HIM + Vector3(-40.0, 0, 0))
	_open_now(w)
	w.run(0.4)
	if not near.at_peace or far.at_peace:
		return "%.1f s in, near at peace %s, far at peace %s" % [w.light.t, near.at_peace, far.at_peace]
	if far.vel.x < 1.0:
		return "beyond the front the jogger isn't coming for him: %s" % far.vel
	return ""


func test_one_at_peace_is_shot_down_and_stays_at_peace_until_it_dies() -> String:
	var w := _world()
	var z := w.zombie("walker", HIM + Vector3(3.0, 0, 0))
	_open_now(w)
	w.run(0.5)
	w.hits = 0
	var hp := z.hp
	var c := Combat.new()
	c.roll = func() -> float: return 0.5
	for shot in 30:
		if not z.alive:
			break
		var m := z.mesh_of("torso")
		c.arrow_hit({ "power": 0.6, "dmg": 30.0 }, { "target": z, "part": "torso", "mesh": m, "point": m.global_position,
			"normal": Vector3(-1, 0, 0) }, Vector3(1, 0, 0))
		if z.alive and (not z.at_peace or z.hp >= hp):
			return "shot %d: hp %.0f of %.0f, at peace %s" % [shot, z.hp, hp, z.at_peace]
		w.run(0.2)
	if z.alive:
		return "thirty arrows and it still stands"
	return "" if w.hits == 0 else "shot at, it hurt him"


func test_no_dead_rise_while_the_past_is_everywhere_and_they_rise_after() -> String:
	var w := _world([Vector2(20, 0), Vector2(-20, 0), Vector2(0, 20), Vector2(0, -20)])
	_open_now(w)
	w.horde.start_wave(1)
	w.run(float(DrownedLight.LASTS.open) - 1.0)
	if not w.horde.zombies.is_empty() or w.horde.to_spawn != Horde.round_count(1):
		return "%d rose while the past was open" % w.horde.zombies.size()
	w.run(1.0 + float(DrownedLight.LASTS.closing) + 4.0)
	return "" if not w.horde.zombies.is_empty() else "the past gone, none rose"


func test_at_peace_the_dead_are_silent_and_snarl_again_after() -> String:
	var w := _world()
	w.zombie("walker", HIM + Vector3(1.0, 0, 0))
	w.zombie("runner", HIM + Vector3(-1.5, 0, 0))
	_open_now(w)
	w.voices.played.clear()
	w.run(float(DrownedLight.LASTS.open) - 0.5)
	if not w.voices.played.is_empty():
		return "at peace they made %s" % [w.voices.played]
	w.run(float(DrownedLight.LASTS.closing) + 6.0)
	return "" if w.voices.played.has("zombie_aggro") else "the past gone, they never snarled: %s" % [w.voices.played]


func test_a_lurker_and_a_crawler_at_his_feet_neither_leap_nor_bite() -> String:
	var w := _world()
	var lurker := w.zombie("lurker", HIM + Vector3(3.0, 0, 0))
	var crawler := w.zombie("walker", HIM + Vector3(-1.0, 0, 0))
	crawler.sever("legUL")
	_open_now(w)
	w.hits = 0
	var highest := 0.0
	var crept := 0.0
	var was := Vector2(crawler.pos.x, crawler.pos.z)
	for i in ceili(float(DrownedLight.LASTS.open) / DT) - 30:
		w.run(DT)
		highest = maxf(highest, lurker.hop)
		crept = maxf(crept, Vector2(crawler.pos.x, crawler.pos.z).distance_to(was))
	if w.hits > 0 or highest > 0.0:
		return "at peace they hurt him %d times, the lurker leapt %.2f m" % [w.hits, highest]
	if not lurker.at_peace or not crawler.at_peace or crept > 0.3:
		return "the lurker at peace %s, the crawler at peace %s and crept %.2f m" % [lurker.at_peace, crawler.at_peace, crept]
	w.run(float(DrownedLight.LASTS.closing) + 6.0)
	return "" if w.hits > 0 else "the past gone, neither hurt him"


func test_a_knights_plate_is_hidden_in_the_past_like_his_dead_body() -> String:
	var w := _world()
	var knight := w.zombie("knight", HIM + Vector3(6.0, 0, 0))
	Armor.dress(knight, "plate", Armor.PARTS, 100.0)
	var body: Variant = knight.mesh_of("torso").get_instance_shader_parameter("bh_era")
	for p: String in knight.armor:
		for n: Node in (knight.armor[p].node as Node).find_children("*", "GeometryInstance3D", true, false):
			var era: Variant = (n as GeometryInstance3D).get_instance_shader_parameter("bh_era")
			if era != body:
				return "the %s plate is drawn %s, the dead body %s" % [p, era, body]
	return ""


func test_the_last_one_at_peace_neither_runs_nor_fades() -> String:
	var w := _world()
	var z := w.zombie("walker", HIM + Vector3(3.0, 0, 0))
	_wave_down_to(w, z)
	w.horde.lone_t = Horde.LONE_RUN - 5.0
	_open_now(w)
	w.horde.events.clear()
	w.run(float(DrownedLight.LASTS.open) - 0.5)
	var told := w.horde.events.map(func(e: Dictionary) -> String: return e.kind)
	if told.has("lone_runs") or told.has("lone_gone") or z.fade_t >= 0.0:
		return "at peace the last one was told %s, fading %s" % [told, z.fade_t >= 0.0]
	w.run(float(DrownedLight.LASTS.closing) + 8.0)
	told = w.horde.events.map(func(e: Dictionary) -> String: return e.kind)
	return "" if told.has("lone_runs") else "the past gone, the last one never ran: %s" % [told]


func test_one_at_peace_far_from_him_is_not_taken_for_lost() -> String:
	var w := _world()
	var far := w.zombie("walker", HIM + Vector3(46.0, 0, 46.0))
	_wave_down_to(w, far)
	w.horde.to_spawn = 1
	_open_now(w)
	w.run(float(DrownedLight.LASTS.open) - 0.5)
	if not is_instance_valid(far) or not w.horde.zombies.has(far):
		return "at peace, far off, it was taken for lost"
	w.run(float(DrownedLight.LASTS.closing) + Horde.LOST_T + 1.0)
	return "" if not w.horde.zombies.has(far) else "the past gone, far off, it was never taken for lost"


func test_a_lurker_caught_mid_leap_comes_down_at_peace() -> String:
	var w := _world()
	_open_now(w)
	w.run(0.2)
	var lurker := w.zombie("lurker", HIM + Vector3(6.0, 0, 0))
	lurker.leap_cd = 0.0
	var leapt := 0.0
	while not lurker.at_peace and w.light.state == "open":
		w.run(DT)
		leapt = maxf(leapt, lurker.hop)
	if leapt <= 0.0:
		return "the lurker never leapt before the past reached it"
	w.hits = 0
	w.run(0.5)
	return "" if lurker.hop == 0.0 and w.hits == 0 else "at peace the lurker hangs %.2f m up, %d bites" % [lurker.hop, w.hits]
