extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 30.0

var b: MapBuilder
var looks: Array = []
var defs: Array = []
var clips: ZombieClips
var made: Array[Node] = []


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for n: Node in made + looks:
		if is_instance_valid(n):
			n.free()
	made.clear()
	looks.clear()


func _keep(n: Node) -> Node:
	(Engine.get_main_loop() as SceneTree).root.add_child(n)
	made.append(n)
	return n


class Night:
	var lantern: Lantern
	var era: EraWorld
	var horde: Horde
	var weather: Weather
	var daylight: Daylight
	var music: Music
	var look: LanternLook
	var feast: FeastNight
	var player: Player
	var ctx: Dictionary
	var heard: Array = []

	func hook() -> Vector3:
		return lantern._at("hook")

	func frame(dt: float) -> void:
		lantern.update(dt, player.pos)
		for e: Dictionary in lantern.events:
			heard.append(String(e.kind))
			feast.heard(e)
		lantern.events.clear()
		feast.update(dt, player.pos)
		if not feast.on():
			era.lit = lantern.lit()
			era.anchor = Vector3.INF
		era.update(dt, player.pos)
		horde.update(dt, ctx)
		for e: Dictionary in horde.events:
			heard.append(String(e.kind))
		horde.events.clear()
		weather.update(dt, player.pos, player.pos)
		daylight.update(dt)
		look.update(dt, true, player.pos)

	func run(secs: float) -> void:
		for i in roundi(secs / DT):
			frame(DT)

	func hang() -> void:
		player.pos = (lantern.data.hook.land as Vector3)
		lantern.hang()
		frame(DT)


func _night() -> Night:
	var n := Night.new()
	n.lantern = Lantern.new().setup(b.quest)
	n.lantern.skip_to("round walked")
	n.lantern.events.clear()
	var grid := WorldGrid.new([])
	grid.bounds = b.layout.bounds()
	n.era = EraWorld.new().setup(grid, {}, [])
	n.horde = _keep(Horde.new()) as Horde
	n.horde.corpses = _keep(Corpses.new()) as Corpses
	n.horde.setup(grid, [], looks.map(func(l: Node3D) -> Node3D: return l.duplicate()), defs, clips)
	n.weather = _keep(Weather.new()) as Weather
	n.daylight = _keep(Daylight.new()) as Daylight
	n.music = _keep(Music.new()) as Music
	n.look = _keep(LanternLook.new().setup(n.lantern, null, n.era)) as LanternLook
	n.feast = _keep(FeastNight.new().setup(n.lantern, n.era, n.horde, n.weather, n.daylight, n.music, null)) as FeastNight
	n.feast.look = n.look
	n.player = Player.new()
	n.player.pos = n.lantern._at("hook")
	n.ctx = { "player": n.player, "grid": grid, "hurt_player": func(_d: float, _z: Zombie) -> void: pass }
	return n


func _from_hook(n: Night, metres: float) -> Vector3:
	var h := n.hook()
	return Vector3(h.x - metres, 0, h.z)


func test_the_dead_go_as_the_ring_passes_them_and_leave_no_body() -> String:
	var n := _night()
	n.horde.state = "active"
	n.horde.to_spawn = 4
	var near := n.horde.spawn_at("walker", _from_hook(n, 12.0), 90.0, false)
	var far := n.horde.spawn_at("runner", _from_hook(n, 80.0), 90.0, false)
	n.run(0.2)
	n.hang()
	n.run(12.0 / FeastNight.GROW - 0.3)
	if not is_instance_valid(near) or not near.alive:
		return "the near one went before the ring reached him"
	n.run(0.8)
	if is_instance_valid(near) and not near.is_queued_for_deletion():
		return "the near one is still there after the ring passed him"
	if not is_instance_valid(far) or far.is_queued_for_deletion():
		return "the far one went before the ring reached him"
	n.run(80.0 / FeastNight.GROW)
	if is_instance_valid(far) and not far.is_queued_for_deletion():
		return "the far one is still there after the ring passed him"
	if not n.horde.corpses.list.is_empty():
		return "%d bodies left behind" % n.horde.corpses.list.size()
	if n.horde.alive_count() != 0 or n.horde.left() != 0:
		return "the wave still counts %d" % n.horde.left()
	return ""


func test_no_wave_starts_on_feast_night_and_a_full_break_follows() -> String:
	var n := _night()
	n.horde.state = "break"
	n.horde.timer = 0.5
	n.hang()
	n.run(Lantern.FEAST + 0.5)
	if n.heard.has("wave_start"):
		return "a wave started during Feast Night"
	if not n.heard.has("feast_end"):
		return "Feast Night never ended"
	if n.horde.hold or n.horde.state != "break" or n.horde.timer < Horde.BREAK - 1.0:
		return "after: hold %s, %s with %.1f s left" % [n.horde.hold, n.horde.state, n.horde.timer]
	n.run(Horde.BREAK + 0.5)
	return "" if n.heard.has("wave_start") else "the waves never came back"


func test_a_wave_cut_short_ends_quietly_and_turns_the_hour_like_any_other() -> String:
	var n := _night()
	n.horde.start_wave(8)
	n.daylight.wave_started(8)
	n.daylight.set_time(0.0)
	n.hang()
	n.run(Lantern.FEAST + 0.5)
	if n.heard.has("wave_end"):
		return "the wave's end was announced"
	if n.horde.state != "break" or n.horde.round != 8:
		return "after: %s, round %d" % [n.horde.state, n.horde.round]
	if n.daylight.target != Daylight.light_at_start(9) or n.daylight.target == 0.0:
		return "the hour doesn't turn towards wave 9's day"
	return ""


func test_the_weather_and_the_hour_come_back_exactly() -> String:
	var n := _night()
	n.weather.choose("storm")
	n.weather.held = 2
	n.weather.wet = 3
	n.run(Weather.EASE + 1.0)
	n.daylight.t = 0.3
	n.daylight.target = 0.0
	n.daylight.speed = 1.0 / Daylight.ROUND_TURN
	var before := [n.daylight.t, n.daylight.target, n.daylight.speed, n.weather.state, n.weather.held, n.weather.wet]
	var looked := Daylight.blend(0.3)
	n.hang()
	n.run(30.0)
	if float(n.weather.level.rain) > 0.0 or n.weather.raining():
		return "it still rains on Feast Night"
	if n.daylight.t != 0.3:
		return "the hour moved on Feast Night: %.3f" % n.daylight.t
	if (n.daylight.look().fog as Vector3).is_equal_approx(looked.fog as Vector3):
		return "the night isn't the midsummer one"
	if n.era.cold.a > 0.01:
		return "the lantern's cold light lies over the feast: %.2f" % n.era.cold.a
	while not n.lantern.done():
		n.frame(DT)
	var after := [n.daylight.t, n.daylight.target, n.daylight.speed, n.weather.state, n.weather.held, n.weather.wet]
	if absf(float(after[0]) - float(before[0])) > n.daylight.speed * DT * 1.01 or after.slice(1) != before.slice(1):
		return "before %s, after %s" % [before, after]
	if n.daylight.warm != 0.0 or n.daylight.look() != Daylight.blend(n.daylight.t):
		return "the midsummer look stayed"
	if n.era.cold != EraWorld.COLD:
		return "after the feast the lantern's light is %s, want %s" % [n.era.cold, EraWorld.COLD]
	n.run(Weather.EASE + 1.0)
	return "" if is_equal_approx(float(n.weather.level.rain), 1.0) else "the storm didn't come back: rain %.2f" % float(n.weather.level.rain)


func test_the_feast_plays_its_piece_then_hands_the_music_back() -> String:
	var n := _night()
	var normal := n.music.players[n.music.up].stream
	n.hang()
	var piece := n.music.players[n.music.up].stream
	if n.music.piece_stream == null or piece == normal or piece.resource_path.get_file().get_basename() != FeastNight.PIECE:
		return "the feast's piece didn't start: %s" % piece.resource_path
	n.run(Lantern.FEAST + 0.2)
	if n.music.piece_stream != null or not n.music.streams.has(n.music.players[n.music.up].stream):
		return "the music wasn't handed back"
	return ""


func test_the_ring_opens_from_the_hook_and_closes_back_to_it() -> String:
	var n := _night()
	var hook := Vector2(n.hook().x, n.hook().z)
	n.hang()
	n.player.pos = Vector3(-49, 0, -43)
	n.run(1.0)
	if n.era.centre.distance_to(hook) > 0.01:
		return "the ring is centred on %s, not the hook" % n.era.centre
	if absf(n.era.radius - FeastNight.GROW * 1.0) > 1.0:
		return "a second in the ring is %.1f m, want about %.0f" % [n.era.radius, FeastNight.GROW]
	n.run(10.0)
	if not n.era.lit_at(Vector2(-49, -43)):
		return "the hostel isn't in the light"
	n.run(FeastNight.CLOSED_AT - 11.0 + 0.05)
	if n.era.radius > 0.05 or n.era.centre.distance_to(hook) > 0.01:
		return "the ring closed to %.2f m at %s" % [n.era.radius, n.era.centre]
	if n.feast.dark() < 0.3:
		return "the screen isn't going dark as it closes"
	n.run(Lantern.FEAST - FeastNight.CLOSED_AT)
	if not n.lantern.done() or n.era.drawn:
		return "Feast Night didn't hand the ring back"
	n.run(FeastNight.WAKE_T + 0.1)
	return "" if n.feast.dark() == 0.0 else "the morning stays dark"


func test_the_seven_lamps_wait_for_the_breath_then_catch_in_order() -> String:
	var n := _night()
	var lamps := n.look.street.size()
	if lamps != 7:
		return "%d lamps" % lamps
	n.hang()
	n.run(Lantern.BREATH - 2.0)
	for i in lamps:
		if n.look.burning(i):
			return "lamp %d burns before the breath" % (i + 1)
	n.run(2.0 + FeastNight.LAMP_GAP * 2.5)
	var lit := range(lamps).filter(func(i: int) -> bool: return n.look.burning(i))
	if lit != [0, 1, 2]:
		return "after the breath lamps %s burn, want the first three" % [lit]
	n.run(Lantern.FEAST)
	for i in lamps:
		if not n.look.burning(i):
			return "lamp %d is dark the morning after" % (i + 1)
	return ""


func _runner_speed(n: Night, at: Vector3, chased: Vector3) -> float:
	n.player.pos = chased
	for i in 90:
		n.era.update(DT, n.player.pos)
	var z := n.horde.spawn_at("runner", at, 90.0, false)
	z.speed = 4.4
	var ctx := n.ctx.duplicate()
	ctx.cap = n.era.pace_at
	ctx.nav = n.horde.nav
	ctx.others = []
	for i in 12:
		n.era.update(DT, n.player.pos)
		z.update(DT, ctx)
	var from := z.pos
	for i in 12:
		n.era.update(DT, n.player.pos)
		z.update(DT, ctx)
	var v := Vector2(z.pos.x - from.x, z.pos.z - from.z).length() / (12 * DT)
	n.horde.zombies.erase(z)
	z.queue_free()
	return v


func test_after_the_quest_the_dead_walk_in_his_light_and_run_outside_it() -> String:
	var n := _night()
	n.lantern.hang()
	n.lantern.update(Lantern.FEAST, n.hook())
	n.lantern.unhook()
	n.lantern.events.clear()
	n.era.finish()
	n.era.lit = n.lantern.lit()
	n.era.reach = EraWorld.LIGHT_R
	var hunter := Vector3(0, 0, 0)
	var inside := _runner_speed(n, Vector3(5.0, 0, 0), hunter)
	var outside := _runner_speed(n, Vector3(30, 0, 0), hunter)
	if inside > Player.WALK + 0.05:
		return "inside the ring a runner goes %.2f m/s, faster than a walk" % inside
	if outside < Player.WALK + 0.5:
		return "outside the ring a runner only goes %.2f m/s" % outside
	return ""
