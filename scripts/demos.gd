class_name Demos
extends Node

const RUNS := [
	["--shots", &"_demo", "res://compare/game"],
	["--combat", &"_combat_demo", "res://compare/combat"],
	["--waves", &"_waves_demo", "res://compare/waves"],
	["--gore", &"_gore_demo", "res://compare/gore"],
	["--blast", &"_blast_demo", "res://compare/blast"],
	["--armor", &"_armor_demo", "res://compare/armor"],
	["--newpowers", &"_new_powers_demo", "res://compare/newpowers"],
	["--powers", &"_powers_demo", "res://compare/powers"],
	["--acid", &"_acid_demo", "res://compare/acid"],
	["--lake-probe", &"_lake_probe_from"],
	["--lurker", &"_lurker_demo", "res://compare/lurker"],
	["--perks", &"_perks_demo", "res://compare/perks"],
	["--walls", &"_walls_demo", "res://compare/walls"],
	["--debug", &"_debug_demo", "res://compare/debug"],
	["--horde-perf", &"_horde_perf_from"],
	["--weather", &"_weather_demo", "res://compare/weather"],
	["--no-sight", &"_no_sight"],
	["--sight", &"_sight_demo", "res://compare/sight"],
	["--smithy", &"_smithy_demo", "res://compare/smithy"],
	["--anim", &"_anim_demo", "res://compare/anim"],
	["--odditron", &"_odditron_demo", "res://compare/odditron", &"odditron"],
	["--lift", &"_lift_demo", "res://compare/lift", &"lift"],
	["--look", &"_look_from"],
	["--fires", &"_fires_from"],
	["--cellar", &"_cellar_demo", "res://compare/cellar", &"cellar"],
	["--gaoler", &"_gaoler_demo", "res://compare/gaoler", &"lift"],
	["--mill", &"_mill_demo", "res://compare/mill", &"mill"],
	["--lab", &"_lab_from", "", &"lab"],
	["--shrine", &"_shrine_demo", "res://compare/shrine"],
	["--tour", &"_tour", "res://compare/tour"],
	["--soak", &"_soak_from"],
	["--past", &"_past_demo", "res://compare/past", &"figures"],
	["--doors", &"_doors_demo", "res://compare/doors"],
]

const PAST_SPOTS := [
	["reeve", Vector3(-0.4, 0, 24.2), Vector3(-1.5, 0, -1.5)],
	["reeve_front", Vector3(-3.0, 0, 25.6), Vector3(-1.0, 0, -1.0)],
	["maypole", Vector3(9.8, 0, 19.6), Vector3(-1.0, 0, -2.0)],
	["feast", Vector3(2.8, 0, 22.6), Vector3(-1.0, 0, -1.0)],
	["watchers", Vector3(-6.6, 0, 18.6), Vector3(-2.0, 0, -2.0)],
	["hostel_door", Vector3(-48.2, 0, -38.6), Vector3(0, 0, -2.0)],
	["hostel_inside", Vector3(-48.6, 0, -42.2), Vector3(-1.0, 0, -1.0)],
	["hostel_fire", Vector3(-41.8, 0, -43.2), Vector3(-1.0, 0, -1.0)],
	["reeves_house", Vector3(62.4, 0, 23.2), Vector3(-1.0, 0, -1.0)],
	["taproom", Vector3(36.2, 0, 11.8), Vector3(-1.0, 0, -1.0)],
]

var game: Game


static func run(on: Game, args: PackedStringArray) -> void:
	var demos: Demos = null
	for entry: Array in RUNS:
		var i := args.find(entry[0])
		var needs: StringName = entry[3] if entry.size() > 3 else &""
		if i < 0 or (needs and not on.get(needs)):
			continue
		if not demos:
			demos = Demos.new()
			demos.name = "Demos"
			demos.game = on
			on.add_child(demos)
		var out: String = entry[2] if entry.size() > 2 else ""
		if out:
			demos.call(entry[1], args[i + 1] if i + 1 < args.size() else out)
		else:
			demos.call(entry[1], args.slice(i + 1))


func _lake_probe_from(_rest: PackedStringArray) -> void:
	_lake_probe()


func _horde_perf_from(rest: PackedStringArray) -> void:
	var nz := int(rest[0]) if rest.size() > 0 and rest[0].is_valid_int() else 30
	var nb := int(rest[1]) if rest.size() > 1 and rest[1].is_valid_int() else 20
	var at := Vector3(4, 0, 20)
	for a: String in rest:
		if a.begins_with("at:"):
			at = Vector3(float(a.split(":")[1]), 0, float(a.split(":")[2]))
	_horde_perf(nz, nb, rest.has("feast"), at, rest.has("past"))


const FEAST_SWING := 20.0


func _feast_in_full_swing() -> void:
	game._dbg_lantern("Feast Night")
	while game.lantern.feast_t < FEAST_SWING:
		await game.get_tree().process_frame


func _the_light_in_him() -> void:
	game.gates.open_all()
	game._dbg_lantern("the morning after")
	while game.drowned_light.state != "ready":
		await game.get_tree().process_frame


func _no_sight(_rest: PackedStringArray) -> void:
	game.sight.on = false


func _look_from(rest: PackedStringArray) -> void:
	_look_demo(rest)


const FILM_FRAMES := 8
const FILM_EVERY := 0.11
const FILM_CELL := 420
const FIRES := [
	"camp:4.5:51.5:2:1.3:48:night:clear", "camp:4.5:51.5:2:1.3:48:night:drizzle", "camp:4.5:51.5:2:1.3:48:night:rain",
	"camp:4.5:51.5:2:1.3:48:night:storm", "camp:4.5:51.5:2:1.3:48:day:clear", "camp:4.5:51.5:2:1.3:48:day:storm",
	"hearth:33:13:29.45:0.5:11:night", "kitchen:49.5:16:46.4:0.8:15.1:night", "hostel:-49.5:-41:-51.6:0.4:-43.3:night",
	"torch:48.5:138.5:50.1:2.2:136.4:night", "square:4:24:4:1:22:night", "graves:36:-12:36:1:-16:night",
	"shore:-15:-40:-16:1:-42:night", "jetty:-6:-57:-5.3:1.7:-60.4:night",
]


func _fires_from(rest: PackedStringArray) -> void:
	var out := rest[0]
	game.get_window().size = Vector2i(2560, 1440)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var asked := Array(rest.slice(1)).filter(func(arg: String) -> bool: return arg.count(":") >= 6)
	for arg: String in (asked if not asked.is_empty() else FIRES):
		var f := arg.split(":")
		game.daylight.set_time(0.0 if f[6] == "night" else 1.0)
		var sky := f[7] if f.size() > 7 else "clear"
		game.weather.state = sky
		for k: String in game.weather.level:
			game.weather.level[k] = Weather.STATES[sky][k]
		game.player.pos = Vector3(float(f[1]), 0, float(f[2]))
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(0, 0, 3)
		await _secs(1.6)
		await _shot(out, "%s_%s_%s" % [f[0], f[6], sky])
		var at := Vector3(float(f[3]), float(f[4]), float(f[5]))
		var half := int(FILM_CELL / 4.0)
		var sheet := Image.create_empty(FILM_CELL * FILM_FRAMES, FILM_CELL, false, Image.FORMAT_RGB8)
		for k in FILM_FRAMES:
			await RenderingServer.frame_post_draw
			var img := game.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var c := game.cam.unproject_position(at) * Vector2(img.get_size()) / game.get_viewport().get_visible_rect().size
			var cut := img.get_region(Rect2i(Vector2i(c) - Vector2i(half, half), Vector2i(half * 2, half * 2)))
			cut.resize(FILM_CELL, FILM_CELL, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(cut, Rect2i(0, 0, FILM_CELL, FILM_CELL), Vector2i(FILM_CELL * k, 0))
			await _secs(FILM_EVERY)
		sheet.save_png("%s/%s_%s_%s_film.png" % [out, f[0], f[6], sky])
	game.get_tree().quit()


func _lab_from(rest: PackedStringArray) -> void:
	_lab_demo(rest[0] if rest.size() > 0 and not rest[0].begins_with("--") else "res://compare/lab")


func _soak_from(rest: PackedStringArray) -> void:
	var secs := float(rest[0]) if rest.size() > 0 and rest[0].is_valid_float() else 90.0
	_soak(secs, rest[1] if rest.size() > 1 else "S", rest.has("shoot"), rest.has("lit"))


func _debug_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.pos = Vector3(4, 0, 20)
	game.cam.snap(game.player.pos)
	game.script_target = Vector3(4, 0, 13)
	await _secs(0.5)
	game._show_debug(true)
	game.player.god = true
	game.horde.hold = true
	game._set_unlimited(true)
	game._dbg_ragdolls()
	for v: String in ["walker", "jogger", "brute", "hulk"]:
		game._dbg_spawn(v)
	game._dbg_crawler()
	await _secs(2.5)
	await _shot(out, "1_panel")
	var n := game._dbg_kill_all()
	print("killed %d" % n)
	await _secs(1.0)
	await _shot(out, "2_killed")
	game.get_tree().quit()


func _walls_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	var spots := [
		["1_lantern_behind", Vector3(12.7, 0, 21.7)],
		["2_lantern_inside", Vector3(17, 0, 27)],
		["3_lantern_front", Vector3(22, 0, 33)],
		["4_smithy_behind", Vector3(-12, 0, -0.6)],
		["5_cottage_west", Vector3(-10.2, 0, -1)],
		["6_nave", Vector3(0, 0, -40)],
		["7_church_behind", Vector3(4, 0, -49)],
		["8_tree", Vector3(14.6, 0, -5.4)],
	]
	for sp: Array in spots:
		game.player.pos = sp[1]
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(-2, 0, -3)
		await _secs(0.7)
		await _frames(30)
		var low: Array = []
		for id: String in game.slice.occlusion.occ:
			if game.slice.occlusion.occ[id].lowered > 0.0:
				low.append(id)
		print("%s at %s: lowered %s, trees faded %d" % [sp[0], game.player.pos, low, game.slice.occlusion.tree_fade.size()])
		await _shot(out, sp[0])
	game.get_tree().quit()


func _weather_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.script_target = game.player.pos + Vector3(-2, 0, -3)
	await _frames(30)
	for s: String in ["drizzle", "rain", "storm"]:
		game.weather.set_state(s)
		await _secs(Weather.EASE + 1.0)
		await _shot(out, "w_" + s)
	game.weather.strike("close")
	await _frames(3)
	await _shot(out, "w_storm_flash")
	if game.builder:
		var rm: Array = game.builder.occluders["I"].rooms[0]
		game.player.pos = Vector3((float(rm[0]) + float(rm[1])) / 2.0, 0, (float(rm[2]) + float(rm[3])) / 2.0)
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(-2, 0, -3)
		await _secs(1.5)
		await _shot(out, "w_storm_inn")
		for v: Array in [["w_storm_chapel", Vector3(28, 0, -40)], ["w_storm_lake", Vector3(-6, 0, -49)]]:
			game.player.pos = v[1]
			game.cam.snap(game.player.pos)
			game.script_target = game.player.pos + Vector3(-2, 0, -3)
			await _secs(1.5)
			await _shot(out, String(v[0]))
	game.dialogue.play("hallowmere_intro")
	await _secs(7.5)
	await _shot(out, "w_subtitle")
	print("weather: ", game.weather.state, " rain ", game.weather.level.rain, " mud ", game.slice.raining, " events ", game.weather.events.size())
	game.get_tree().quit()


func _sight_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.horde.hold = true
	game.player.god = true
	var stand := func(at: Vector3) -> Zombie:
		var z := game.horde.spawn_at("walker", at, 1e6, false, game.player.pos - at)
		z.speed = 0.0
		return z
	var c: Vector2 = game.builder.homes["V"]
	game.player.pos = Vector3(c.x, 0, c.y)
	game.cam.snap(game.player.pos)
	game.script_target = game.player.pos + Vector3(0, 0, -6)
	var p := game.player.pos
	for at: Vector3 in [p + Vector3(0, 0, -8), p + Vector3(-5, 0, -6), p + Vector3(7, 0, -1), p + Vector3(-7, 0, 1),
			p + Vector3(1, 0, 7), p + Vector3(0.4, 0, 1.6)]:
		stand.call(at)
	await _frames(30)
	await _secs(1.0)
	await _shot(out, "v_square_north")
	game.script_target = game.player.pos + Vector3(0, 0, 6)
	await _secs(0.25)
	await _shot(out, "v_turning")
	await _secs(1.0)
	await _shot(out, "v_square_south")
	for z: Zombie in game.horde.zombies:
		z.queue_free()
	game.horde.zombies.clear()
	await _frames(2)
	game.player.pos = Vector3(43.5, 0, 31.5)
	game.cam.snap(game.player.pos)
	game.script_target = game.player.pos + Vector3(0, 0, -6)
	stand.call(Vector3(43.5, 0, 21.0))
	stand.call(Vector3(35.5, 0, 12.0))
	await _secs(1.5)
	await _shot(out, "v_inn_unknown")
	game.gates.open(game.gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == 3)[0])
	await _secs(1.5)
	await _shot(out, "v_inn_window")
	game.script_target = game.player.pos + Vector3(6, 0, 2)
	await _secs(1.5)
	await _shot(out, "v_inn_away")
	game.sight.fade = false
	game.script_target = game.player.pos + Vector3(0, 0, -6)
	await _secs(0.6)
	await _shot(out, "v_inn_pop")
	game.daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "v_inn_night")
	print("sight: %s" % [game.horde.zombies.map(func(z: Zombie) -> String: return "%.0f,%.0f %.2f" % [z.pos.x, z.pos.z, z.seen])])
	game.get_tree().quit()


func _smithy_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	var door: Dictionary = game.quests.keyed.smithy.door
	var at: Vector2 = door.at
	var kr: Array = game.builder.quest.smithy_key.rect
	var cart := Vector2((float(kr[0]) + float(kr[2])) / 2.0, (float(kr[1]) + float(kr[3])) / 2.0)
	var cr := kr
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	go.call(Vector3(at.x + 7.0, 0, at.y + 3.0), Vector3(-3, 0, -1))
	await _frames(30)
	await _secs(1.0)
	await _shot(out, "s_front")
	go.call(Vector3(at.x + 1.2, 0, at.y), Vector3(-3, 0, 0))
	await _secs(0.6)
	await _shot(out, "s_door_prompt")
	game.quests.near(game.player.pos).use.call()
	print("the locked line in %.2f s" % game.quests._say_t)
	await _secs(game.quests._say_t + 2.0)
	await _shot(out, "s_door_locked")
	go.call(Vector3(float(cr[0]) - 0.6, 0, float(cr[3]) + 0.4), Vector3(3, 0, -1))
	await _secs(1.0)
	await _shot(out, "s_cart")
	game.quests.near(game.player.pos).use.call()
	print("the key line in %.2f s" % game.quests._say_t)
	await _secs(game.quests._say_t + 1.8)
	await _shot(out, "s_cart_key")
	go.call(Vector3(at.x + 1.2, 0, at.y), Vector3(-3, 0, 0))
	await _secs(0.5)
	game.quests.near(game.player.pos).use.call()
	while not game.quests.keyed.smithy.door.open:
		await game.get_tree().process_frame
	print("the opened line in %.2f s" % game.quests._say_t)
	await _secs(1.0)
	await _shot(out, "s_unlocked")
	go.call(Vector3(at.x - 3.0, 0, at.y + 1.5), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot(out, "s_inside_day")
	var front: Vector2 = game.builder.quest.smithy.bench_front
	var facing: Vector2 = game.builder.quest.smithy.bench_out
	go.call(Vector3(front.x, 0, front.y), Vector3(-facing.x, 0, -facing.y) * 3.0)
	game.combat.points = 3000
	await _secs(0.8)
	await _shot(out, "s_bench_prompt")
	game._press_e()
	game._bench_upgrade("damage")
	game._bench_upgrade("quiver")
	for i in 4:
		Bow.buy(game.player.bow, "velocity")
	await _secs(0.5)
	await _shot(out, "s_bench_panel")
	print("bench: level %d, points %d, dmg %.0f quiver %d" % [Ranks.level(game.player.bow), game.combat.points, float(game.player.bow.dmg), int(game.player.bow.quiver)])
	game.workbench.open = false
	game.daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "s_inside_night")
	go.call(Vector3(at.x + 7.0, 0, at.y + 3.0), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot(out, "s_front_night")
	print("smithy: key %s, open %s, events %s" % [game.quests.keyed.smithy.has, game.quests.keyed.smithy.door.open, game.quests.events])
	game.get_tree().quit()


func _look_demo(spots: Array) -> void:
	var out := ProjectSettings.globalize_path("res://compare/look")
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	if game.quests:
		game.quests.tool_known = true
	if spots.has("pack"):
		for id: String in game.crafting.parts.keys().slice(0, 2):
			game.crafting.parts[id] = Items.CARRIED
		game.mill.has_key = true
		game.quests.has_tool = true
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var nights := [false, true] if spots.has("night") else [false]
	for night: bool in nights:
		game.daylight.set_time(0.0 if night else 1.0)
		for s: String in spots:
			var f := s.split(":")
			if f.size() < 3:
				continue
			game.player.pos = Vector3(float(f[1]), 0, float(f[2]))
			game.cam.snap(game.player.pos)
			game.script_target = game.player.pos + Vector3(0, 0, 3)
			await _frames(10)
			await _secs(0.6)
			if spots.has("surge") and game.slice.lake:
				game.slice.lake.surge()
				await _secs(1.4)
			await _shot(out, f[0] + ("_night" if night else ""))
	game.get_tree().quit()


func _cellar_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	game.daylight.set_time(1.0)
	var o := game.builder.layout.to_world("I", Vector2.ZERO)
	var at := func(x: float, z: float) -> Vector3: return Vector3(o.x + x, 0, o.y + z)
	for v: Array in [["i_taproom", at.call(9.0, 12.0)], ["i_bar", at.call(13.5, 2.2)], ["i_hearth", at.call(4.5, 11.0)],
			["i_wake", at.call(21.0, 5.0)], ["i_kitchen", at.call(21.5, 12.5)], ["i_yard", at.call(12.0, 25.0)],
			["i_front", at.call(4.0, 23.5)], ["i_fence", Vector3(20, 0, 11)], ["i_back", at.call(-3.5, 2.0)]]:
		game.player.pos = v[1]
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(0, 0, 3)
		await _frames(10)
		await _secs(0.6)
		await _shot(out, String(v[0]))
	game.player.pos = game.cellar.data.top
	game.cam.snap(game.player.pos)
	await _frames(5)
	print("at the doors: '%s'" % game.hud.prompt)
	game._press_e()
	await _secs(0.5)
	await _shot(out, "c_opened")
	print("opened: '%s'" % game.hud.prompt)
	game.cellar.go("down", game.player.pos)
	await _secs(0.25)
	await _shot(out, "c_going_down")
	await _secs(0.12)
	await _shot(out, "c_dip")
	await _secs(0.45)
	await _shot(out, "c_on_the_stair")
	await _secs(1.2)
	print("below %s at %s (%s), under %.1f, prompt '%s'" % [game.cellar.below, game.player.pos, game.builder.layout.area_at(game.player.pos.x, game.player.pos.z), game.weather.under, game.hud.prompt])
	await _shot(out, "c_foot")
	var d := game.builder.layout.to_world("D", Vector2.ZERO)
	for v: Array in [["c_casks", Vector3(d.x + 6.0, 0, d.y + 8.0)], ["c_brew", Vector3(d.x + 13.0, 0, d.y + 5.5)]]:
		game.player.pos = v[1]
		game.cam.snap(game.player.pos)
		await _frames(10)
		await _secs(0.6)
		await _shot(out, String(v[0]))
	game.player.lantern = true
	await _secs(0.3)
	await _shot(out, "c_brew_lantern")
	game.player.lantern = false
	game.mill.run()
	await _secs(2.5)
	print("mill powered %s: pipe glow %.2f" % [game.mill.powered(), game.cellar.glow])
	await _shot(out, "c_brew_powered")
	var bw: Dictionary = game.quests.bricks.filter(func(x: Dictionary) -> bool: return x.building == "D")[0]
	var uw: Dictionary = game.quests.bricks.filter(func(x: Dictionary) -> bool: return x.building == "U")[0]
	var ba: Vector2 = bw.at
	var ua: Vector2 = uw.at
	game.player.pos = Vector3(ba.x, 0, ba.y + 0.8)
	game.player.lantern = true
	game.cam.snap(game.player.pos + Vector3(-1.0, 0, -1.0))
	await _secs(0.6)
	print("at the bricks: prompt '%s'" % game.hud.prompt)
	await _shot(out, "p_bricked")
	game._press_e()
	await _secs(0.3)
	print("knock: open %s" % bw.open)
	game.quests.has_tool = true
	game._press_e()
	for v: Array in [["h1_out", 0.22], ["h2_up", 0.36], ["h3_down", 0.14], ["h4_after", 0.25]]:
		await _secs(v[1])
		await _shot(out, String(v[0]))
	await _secs(0.2)
	await _shot(out, "p_breaking")
	await _secs(1.8)
	await _shot(out, "p_broken")
	game.player.lantern = true
	game.player.pos = Vector3(ba.x, 0, ba.y - 9.0)
	game.cam.snap(game.player.pos)
	await _secs(0.6)
	print("in the passage: %s, under %.1f" % [game.builder.layout.area_at(game.player.pos.x, game.player.pos.z), game.weather.under])
	await _shot(out, "p_passage")
	game.player.pos = Vector3(ua.x, 0, ua.y + 0.8)
	game.cam.snap(game.player.pos)
	await _secs(0.3)
	game._press_e()
	await _secs(2.0)
	await _shot(out, "p_through")
	game.player.pos = Vector3(ua.x, 0, ua.y - 2.5)
	game.cam.snap(game.player.pos)
	await _secs(0.6)
	await _shot(out, "p_undercroft_side")
	game.player.lantern = false
	game.player.pos = Vector3(ua.x - 6.0, 0, ua.y - 5.0)
	game.cam.snap(game.player.pos)
	await _secs(0.6)
	await _shot(out, "p_undercroft_far")
	game.player.pos = game.cellar.data.foot
	game.cam.snap(game.player.pos)
	await _frames(3)
	game.cellar.go("up", game.player.pos)
	await _secs(0.5)
	await _shot(out, "c_going_up")
	await _secs(1.4)
	print("back up: below %s at %s, under %.1f" % [game.cellar.below, game.player.pos, game.weather.under])
	await _shot(out, "c_back_up")
	game.get_tree().quit()


func _gaoler_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	var beat: Vector2 = game.lift.data.gaoler.beat
	game.player.pos = Vector3(beat.x, 0, beat.y)
	game.cam.snap(game.player.pos)
	game.script_target = game.player.pos + Vector3(0, 0, 3)
	var z := game.horde.spawn_at("gaoler", game.player.pos + Vector3(1.5, 0, 2.0), 100.0, false, game.player.pos)
	Gaoler.dress(z)
	game.horde.gaoler = z
	z.speed = 0.0
	await _frames(20)
	await _secs(1.0)
	await _shot(out, "g_day")
	game.daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "g_night")
	game.combat.kill(z, "torso", z.pos + Vector3(0, 1.2, 0), Vector3(0, 0, 1), 0.5)
	await _secs(1.5)
	print("gaoler dead: cog %s at %s" % [game.lift.parts.get("cog", "?"), game.lift.data.parts.cog.at])
	await _shot(out, "g_cog_dropped")
	game.get_tree().quit()


func _lab_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	var say := func(what: String) -> void:
		print("  %s: lab %s, edmund %s/%s, hp %s, fed %d, hold %s, line '%s', prompt '%s'" % [what, game.lab.state,
			game.edmund.mode if game.edmund else "-", game.edmund.st if game.edmund else "-",
			("%.0f/%.0f" % [game.edmund.z.hp, game.edmund.z.max_hp]) if game.edmund and is_instance_valid(game.edmund.z) else "-",
			game.lab.fed(), game.horde.hold, game.dialogue.line, game.hud.prompt])
	var door: Vector3 = game.lab.data.door_at
	go.call(door + Vector3(1.4, 0, 0.3), Vector3(-3, 0, 0))
	await _secs(1.0)
	say.call("before the door")
	await _shot(out, "lab_door_sealed")
	if game.monk_lock:
		game.monk_lock.solved = true
	if game.mill:
		game.mill.run()
	await _secs(0.5)
	say.call("lock and power")
	var n := game.lab.near(game.player.pos)
	if n.has("use"):
		(n.use as Callable).call()
	await _secs(1.6)
	await _shot(out, "lab_door_opening")
	await _secs(2.0)
	await _shot(out, "lab_door_open")
	var c: Vector3 = game.lab.data.cage
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(1.5)
	say.call("in the lab")
	await _shot(out, "lab_edmund")
	go.call(c + Vector3(3.0, 0, 5.5), Vector3(-1, 0, -2))
	await _secs(1.5)
	await _shot(out, "lab_pacing")
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.3)
	game.lab.take("stout")
	var q := game.lab.near(game.player.pos)
	print("    stout: %s" % q.get("prompt", "(nothing)"))
	if q.has("use"):
		(q.use as Callable).call()
	go.call(c + Vector3(3.0, 0, 5.5), Vector3(-1, 0, -2))
	await _secs(2.5)
	say.call("given")
	await _shot(out, "lab_drink")
	var kq := game.lab.near(c + Vector3(2.2, 0, 1.8))
	print("    at the cage, no key: %s" % kq.get("prompt", "(nothing)"))
	if game.study:
		go.call((game.study.data.chart.at as Vector3) + Vector3(0, 0, 1.4), Vector3(0, 0, -2))
		await _secs(0.6)
		game.view.open({ "draw": LakeChart.draw, "plan": game.study.plan, "prompt": "E   PUT THE CHART DOWN" }, game.player.hp)
		await _secs(0.3)
		await _shot(out, "lab_chart")
		game.view.close()
		go.call((game.study.data.at as Vector3) + Vector3(0, 0, -1.2), Vector3(0, 0, 2))
		await _secs(0.4)
		game.dials_open = true
		for i in 3:
			game.study.dial(i, int(game.study.combo[i]))
		game.study.sel = 1
		await _secs(0.3)
		await _shot(out, "lab_dials")
		game.dials_open = false
		game.study.try_open()
	game.lab.reveal("key")
	var kat: Vector3 = game.lab.data.items.key.at
	go.call(Vector3(kat.x, 0, kat.z - 1.2), Vector3(0, 0, 2))
	await _secs(1.6)
	await _shot(out, "lab_safe")
	var bq := game.lab.near(game.player.pos)
	print("    at his safe: %s" % bq.get("prompt", "(nothing)"))
	if bq.has("use"):
		(bq.use as Callable).call()
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.4)
	print("    at the cage, the key, the bars live: %s" % game.lab.near(game.player.pos).get("prompt", "(nothing)"))
	var front: Vector3 = c + Vector3(0, 0, (game.lab.data.cage_half as Vector2).y + 0.5)
	for k in Lab.CELLS:
		var at := front + Vector3((k - 2) * 1.2, 0, 0)
		game.horde.spawn_at("walker", at, 100.0, false, c)
		await _secs(0.5)
		if k == 2:
			await _shot(out, "lab_arcs")
	print("    the dead on the bars: %d cells lit, bars live %s" % [game.lab.cells.count(0.0), game.lab.cage_live])
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.6)
	var uq := game.lab.near(game.player.pos)
	print("    at the cage: %s" % uq.get("prompt", "(nothing)"))
	if uq.has("use"):
		(uq.use as Callable).call()
	go.call((game.lab.data.font as Vector3) + Vector3(5.5, 0, 4.5), Vector3(-3, 0, -3))
	say.call("unlocked")
	await _secs(1.0)
	await _shot(out, "lab_freed")
	await _secs(Edmund.OUT_WAIT + 1.5)
	say.call("turning")
	await _shot(out, "lab_turning")
	await _secs(Edmund.TURN_T + 0.5)
	say.call("the boss")
	await _shot(out, "lab_boss")
	for k in 6:
		await _secs(1.5)
		say.call("fighting %d" % k)
		if k == 2:
			await _shot(out, "lab_fight")
	for i in game.lab.pylons.size():
		game.lab.overload(i)
	await _secs(0.5)
	say.call("all down")
	await _shot(out, "lab_pain")
	while is_instance_valid(game.edmund.z) and game.edmund.z.alive:
		game.combat.hurt(game.edmund.z, game.edmund.z.max_hp * 0.12, Vector3.FORWARD, 0.4, { "quiet": true })
		await _secs(0.4)
		say.call("wounded")
	await _secs(2.0)
	say.call("dead")
	await _shot(out, "lab_dead")
	go.call(game.edmund.last_pos + Vector3(0.8, 0, 0.4), Vector3(-1, 0, 0))
	await _secs(0.5)
	say.call("by him")
	var tk := game.lab.near(game.player.pos)
	if tk.has("use"):
		(tk.use as Callable).call()
	await _secs(0.5)
	game.player.select(1)
	await _secs(1.0)
	print("  slots %s, melee %s, censer at %s" % [game.player.slots, game.player.melee.id, game.rig.penitent_head()])
	await _shot(out, "lab_penitent")
	go.call((game.lab.data.desk as Vector3) + Vector3(0, 0, 1.4), Vector3(0, 0, -2))
	await _secs(0.5)
	say.call("at the desk")
	game.get_tree().quit()


func _mill_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var q: Dictionary = game.mill.data
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	var use := func() -> void:
		var n := game.mill.near(game.player.pos)
		print("  E at %s: %s" % [game.player.pos, n.get("prompt", "(nothing)")])
		if n.has("use"):
			(n.use as Callable).call()
	var w: Vector3 = q.wheel
	go.call(Vector3(w.x - 2.0, 0, w.z + 6.0), Vector3(0, 0, -3))
	await _frames(20)
	await _secs(0.8)
	await _shot(out, "m_wheel_jammed")
	var sr: Array = q.sluice.rect
	go.call(Vector3((float(sr[0]) + float(sr[2])) / 2.0, 0, (float(sr[1]) + float(sr[3])) / 2.0), Vector3(-2, 0, 0))
	await _secs(0.6)
	await _shot(out, "m_sluice_shut")
	use.call()
	var kat: Vector3 = q.key.at
	go.call(Vector3(kat.x, 0, kat.z + 1.0), Vector3(0, 0, -2))
	await _frames(20)
	await _secs(0.8)
	await _shot(out, "m_key")
	use.call()
	go.call(Vector3((float(sr[0]) + float(sr[2])) / 2.0, 0, (float(sr[1]) + float(sr[3])) / 2.0), Vector3(-2, 0, 0))
	use.call()
	await _secs(2.6)
	await _shot(out, "m_sluice_open")
	await _secs(Mill.DRAIN_T)
	var hd: Vector3 = game.odditron.data.handle.at if game.odditron else q.sluice.at
	go.call(Vector3(hd.x - 0.9, 0, hd.z - 0.3), Vector3(2, 0, -1))
	await _secs(0.6)
	await _shot(out, "m_pond_drained")
	print("  drained %s, handle: %s" % [game.mill.drained(), game.odditron.near(game.player.pos, "bow", game.player.bow).get("prompt", "(nothing)") if game.odditron else "-"])
	var hb: Vector2 = MapLayout._v2(game.builder.layout.buildings[String(q.sluice.house)].at)
	go.call(Vector3(hb.x + 2.0, 0, hb.y + 15.0), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "m_house_outside")
	go.call(Vector3(hb.x + 2.0, 0, hb.y + 2.5), Vector3(-1, 0, -2))
	await _secs(0.8)
	await _shot(out, "m_house_crane_things")
	var mo: Vector2 = MapLayout._v2(game.builder.layout.buildings.M.at)
	for s: Array in [["m_grinding", Vector2(15.0, 5.0), Vector3(0, 0, -3)], ["m_sack_store", Vector2(13.0, 16.5), Vector3(-1, 0, 2)],
			["m_office", Vector2(21.0, 15.5), Vector3(-1, 0, 2)], ["m_wheel_room", Vector2(5.0, 15.5), Vector3(-1, 0, 2)]]:
		go.call(Vector3(mo.x + (s[1] as Vector2).x, 0, mo.y + (s[1] as Vector2).y), s[2])
		await _secs(0.6)
		await _shot(out, s[0])
	var sp: Array = q.stone.rect
	go.call(Vector3(float(sp[2]) + 0.3, 0, q.stone.at.z), Vector3(-2, 0, 0))
	await _secs(0.6)
	await _shot(out, "m_stone")
	use.call()
	game.crafting.parts["shovel"] = Items.CARRIED
	use.call()
	go.call(Vector3(q.engine.x + 1.2, 0, q.engine.z + 1.0), Vector3(-1, 0, 2))
	await _secs(0.6)
	await _shot(out, "m_engine_belt_off")
	use.call()
	go.call(Vector3(w.x - 3.0, 0, w.z + 6.0), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "m_log")
	var mid: Vector3 = ((q.log.a as Vector3) + (q.log.b as Vector3)) / 2.0
	var from := game.player.pos + Vector3(0, 1.4, 0)
	game.arrows.fire(from, (mid - from).normalized(), { "dmg": 10.0, "speed": 40.0, "power": 0.5 })
	await _secs(0.25)
	await _shot(out, "m_log_hit")
	await _secs(1.2)
	print("  log out %s turning %s powered %s" % [game.mill.log_out, game.mill.turning(), game.mill.powered()])
	if not game.mill.log_out:
		game.mill.shot(mid + Vector3(1, 0, 1), mid - Vector3(1, 0, 1))
	await _secs(3.0)
	await _shot(out, "m_wheel_turning")
	go.call(Vector3(q.engine.x + 1.2, 0, q.engine.z + 1.0), Vector3(-1, 0, 2))
	await _secs(1.0)
	await _shot(out, "m_engine_running")
	var tops: Array = q.tops
	go.call(Vector3((tops[10] as Vector3).x, 0, (tops[10] as Vector3).z + 2.0), Vector3(0, 0, -3))
	await _secs(0.5)
	await _shot(out, "m_branch")
	var org: Array = q.organ
	if not org.is_empty():
		var oa: Vector3 = org[4]
		go.call(Vector3(oa.x - 1.0, 0, oa.z + 3.0), Vector3(0, 0, -3))
		await _secs(0.8)
		await _shot(out, "m_organ_cable")
	print("mill: powered %s" % game.mill.powered())
	game.get_tree().quit()


func _lift_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var q: Dictionary = game.lift.data
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	var use := func() -> void:
		var n := game.lift.near(game.player.pos)
		print("  E: %s" % n.get("prompt", "(nothing)"))
		if n.has("use"):
			(n.use as Callable).call()
	var top: Vector3 = q.top
	var w: Array = q.winch
	var at_winch := Vector3(float(w[0]) - 0.5, 0, (float(w[1]) + float(w[3])) / 2.0)
	go.call(top + Vector3(-2.5, 0, 3.0), Vector3(2, 0, -2))
	await _frames(20)
	await _secs(0.8)
	await _shot(out, "l_house_broken")
	go.call(at_winch, Vector3(2, 0, 0))
	await _secs(0.3)
	use.call()
	go.call(top, Vector3(0, 0, -3))
	await _secs(0.3)
	use.call()
	for id: String in q.parts:
		var at: Vector3 = q.parts[id].at
		go.call(at + Vector3(0, 0, 1.2), Vector3(0, 0, -2))
		await _frames(20)
		await _secs(0.6)
		await _shot(out, "l_part_%s" % id)
		use.call()
	go.call(at_winch, Vector3(2, 0, 0))
	await _secs(0.3)
	use.call()
	await _secs(0.8)
	await _shot(out, "l_winch_mended")
	print("  fixed: %s" % game.lift.fixed())
	go.call(top + Vector3(-0.5, 0, 0.5), Vector3(0, 0, 3))
	await _secs(0.6)
	await _shot(out, "l_on_platform")
	use.call()
	var marks := [0.12, 0.25, 0.33, 0.4, 0.47, 0.53, 0.6, 0.72, 0.85, 0.97]
	for k in marks.size():
		while game.lift.riding() and game.lift.t < Lift.RIDE_T * float(marks[k]):
			await game.get_tree().process_frame
		await _shot(out, "l_down_%02d" % int(float(marks[k]) * 100.0))
		print("  t %.2f frame %s y %.2f cut %.2f floor %.2f under %.2f" % [game.lift.t, game.lift.frame(), game.lift.y(), game.lift.cut(), game.lift.floor_cut(), game.lift.under()])
	while game.lift.riding():
		await game.get_tree().process_frame
	await _secs(1.2)
	await _shot(out, "l_landed")
	print("  level %s at %s" % [game.lift.level, game.player.pos])
	var o: Vector2 = game.builder.layout.to_world(String(q.down), Vector2.ZERO)
	for p: Vector2 in [Vector2(30.0, 10.0), Vector2(20.0, 10.0), Vector2(20.0, 6.5), Vector2(20.0, 15.0), Vector2(6.0, 10.0)]:
		go.call(Vector3(o.x + p.x, 0, o.y + p.y), Vector3(0, 0, -3))
		await _frames(15)
	go.call(Vector3(o.x + 20.0, 0, o.y + 6.2), Vector3(0, 0, -4))
	await _secs(1.0)
	await _shot(out, "l_priest")
	if game.odditron:
		var hr: Array = game.odditron.data.handle.rect
		go.call(Vector3((float(hr[0]) + float(hr[2])) / 2.0, 0, float(hr[3]) + 0.5), Vector3(0, 0, -3))
		await _secs(0.4)
		print("  priest: %s" % game.odditron.near(game.player.pos, game.player.weapon, game.player.held()).get("prompt", "(nothing)"))
	go.call(Vector3(o.x + 3.0, 0, o.y + 10.0), Vector3(-3, 0, 0))
	await _secs(1.0)
	await _shot(out, "l_door")
	go.call(Vector3(o.x + 1.4, 0, o.y + 10.0), Vector3(-3, 0, 0))
	await _secs(0.3)
	use.call()
	go.call(Vector3(o.x + 14.0, 0, o.y + 16.0), Vector3(3, 0, -2))
	await _secs(1.0)
	await _shot(out, "l_charnel")
	go.call(game.lift.spot("down"), Vector3(0, 0, 3))
	await _secs(0.6)
	use.call()
	for k in 3:
		while game.lift.riding() and game.lift.t < Lift.RIDE_T * (0.3 + 0.3 * k):
			await game.get_tree().process_frame
		await _shot(out, "l_up_%d" % k)
	while game.lift.riding():
		await game.get_tree().process_frame
	await _secs(1.0)
	await _shot(out, "l_back_up")
	print("  level %s at %s" % [game.lift.level, game.player.pos])
	game.get_tree().quit()


func _past_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	game._dbg_lantern("lantern in hand")
	var reeve: Vector3 = game.figures.figures.filter(func(f: Figures.Figure) -> bool:
		return String(f.data.get("sight", "")) == "lantern_reeve")[0].now.at + Vector3(0, 1.0, 0)
	var spot_named := func(name: String) -> Array: return PAST_SPOTS.filter(func(s: Array) -> bool: return s[0] == name)[0]
	for night: bool in [false, true]:
		game.daylight.set_time(0.0 if night else 1.0)
		for spot: Array in PAST_SPOTS:
			game.lantern.fuel = Lantern.BURN
			game.player.pos = spot[1]
			game.cam.snap(game.player.pos)
			game.script_target = (spot[1] as Vector3) + (spot[2] as Vector3)
			await _frames(10)
			await _secs(0.8)
			var shot := "%s%s" % [spot[0], "_night" if night else ""]
			if spot[0] in ["reeve", "reeve_front"]:
				await _shot_at(out, shot, reeve)
			else:
				await _shot(out, shot)
	game.daylight.set_time(0.0)
	for at: Array in [spot_named.call("reeve"), spot_named.call("hostel_fire")]:
		game.lantern.fuel = Lantern.BURN
		game.player.pos = at[1]
		game.cam.snap(game.player.pos)
		game.script_target = (at[1] as Vector3) + (at[2] as Vector3)
		await _secs(0.8)
	game.player.pos = spot_named.call("reeve")[1]
	game.cam.snap(game.player.pos)
	await _secs(0.8)
	await _shot_at(out, "breath_before", reeve)
	game.figures.breathe()
	await _secs(Figures.BREATH_T * 0.5)
	await _shot_at(out, "breath_half", reeve)
	await _secs(Figures.BREATH_T * 0.6)
	await _shot_at(out, "breath_after", reeve)
	game.player.pos = spot_named.call("hostel_fire")[1]
	game.cam.snap(game.player.pos)
	await _secs(0.8)
	await _shot(out, "breath_fire_out")
	game.get_tree().quit()


func _odditron_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var q: Dictionary = game.odditron.data
	if game.mill:
		game.mill.run()
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	var use := func() -> void:
		var n := game.odditron.near(game.player.pos, game.player.weapon, game.player.held())
		print("  E: %s" % n.get("prompt", "(nothing)"))
		if n.has("cost"):
			game.combat.points -= int(n.cost)
		if n.has("use"):
			(n.use as Callable).call()
	var f: Vector2 = q.front
	var front := Vector3(f.x, 0, f.y + 0.3)
	for p: Vector3 in [Vector3(f.x, 0, f.y + 10.0), Vector3(f.x + 7.5, 0, f.y + 16.0), Vector3(f.x + 12.0, 0, f.y - 2.5), front]:
		go.call(p, Vector3(0, 0, -3))
		await _frames(12)
	go.call(Vector3(f.x - 1.0, 0, f.y + 12.0), Vector3(0, 0, -4))
	await _frames(30)
	await _secs(1.0)
	await _shot(out, "o_nave")
	go.call(Vector3(f.x + 5.0, 0, f.y + 15.5), Vector3(-2, 0, -3))
	await _secs(0.8)
	await _shot(out, "o_nave_back")
	go.call(front + Vector3(0, 0, 1.2), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "o_altar_asleep")
	use.call()
	await _secs(0.4)
	var og: Dictionary = q.organ
	var cu: Array = og.crank_use
	var at_crank := Vector3((float(cu[0]) + float(cu[2])) / 2.0, 0, float(cu[3]) + 0.6)
	go.call(at_crank + Vector3(0.6, 0, 0.6), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "o_organ")
	use.call()
	var h: Dictionary = q.handle
	var hr: Array = h.rect
	go.call(Vector3((float(hr[0]) + float(hr[2])) / 2.0 - 0.3, 0, float(hr[3]) + 0.5), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "o_monk")
	use.call()
	await _secs(0.3)
	go.call(at_crank, Vector3(0, 0, -3))
	await _secs(0.3)
	use.call()
	await _secs(1.0)
	await _shot(out, "o_fitted")
	var wins: Array = q.get("windows", [])
	if not wins.is_empty():
		var w1: Vector3 = (wins[1] as Dictionary).at
		go.call(Vector3(w1.x, 0, w1.z + 3.0), Vector3(0, 0, -3))
		await _secs(0.8)
		await _shot(out, "o_windows")
	print("  hymn %s" % [game.odditron.order])
	go.call(at_crank, Vector3(0, 0, -3))
	game.scripted_crank = true
	while game.odditron.state != "ready":
		await game.get_tree().process_frame
	game.scripted_crank = false
	await _secs(0.4)
	await _shot(out, "o_organ_ready")
	var kr: Array = og.keys_use
	go.call(Vector3((float(kr[0]) + float(kr[2])) / 2.0, 0, float(kr[1]) + 0.35), Vector3(0, 0, -2))
	await _secs(0.3)
	use.call()
	await _secs(0.3)
	for i: int in [int(game.odditron.order[0]), (int(game.odditron.order[1]) + 1) % Odditron.NOTES.size()]:
		game.odditron.play(i)
		await _secs(0.5)
	await _shot(out, "o_keys")
	game.odditron.play(int(game.odditron.order[2]) if (int(game.odditron.order[1]) + 1) % Odditron.NOTES.size() != int(game.odditron.order[1]) else 0)
	await _secs(0.3)
	await _shot(out, "o_sour")
	go.call(at_crank, Vector3(0, 0, -3))
	game.scripted_crank = true
	while game.odditron.state != "ready":
		await game.get_tree().process_frame
	game.scripted_crank = false
	go.call(Vector3((float(kr[0]) + float(kr[2])) / 2.0, 0, float(kr[1]) + 0.35), Vector3(0, 0, -2))
	await _secs(0.3)
	use.call()
	await _secs(0.3)
	for i: int in game.odditron.order:
		game.odditron.play(i)
		await _secs(0.5)
	go.call(front + Vector3(2.5, 0, 1.5), Vector3(-2, 0, -3))
	await _secs(1.1)
	await _shot(out, "o_flowing")
	while game.odditron.state != "awake":
		await game.get_tree().process_frame
	await _secs(3.0)
	await _shot(out, "o_awake")
	go.call(front, Vector3(0, 0, -3))
	game.player.select(0)
	game.combat.points = 9000
	await _secs(0.6)
	await _shot(out, "o_offer_prompt")
	use.call()
	await _secs(Odditron.TAKE_T * 0.5)
	await _shot(out, "o_taking")
	await _secs(Odditron.TAKE_T * 0.5 + 1.4)
	await _shot(out, "o_working")
	while game.odditron.use != "ready":
		await game.get_tree().process_frame
	await _secs(0.4)
	await _shot(out, "o_organ_ready")
	use.call()
	await _secs(0.8)
	await _shot(out, "o_returned")
	print("  bow: %s %s" % [game.player.bow.title, game.player.bow.perks])
	for n in 2:
		go.call(front, Vector3(0, 0, -3))
		game.player.select(0)
		await _secs(0.3)
		use.call()
		while game.odditron.use != "ready":
			await game.get_tree().process_frame
		await _secs(0.5)
		await _shot(out, "o_ready_%d" % (n + 2))
		use.call()
		await _secs(0.7)
		print("  bow: %s %s" % [game.player.bow.title, game.player.bow.perks])
		go.call(front + Vector3(1.5, 0, 3.0), Vector3(0, 0, 3))
		await _secs(1.2)
		await _shot(out, "o_bow_%d" % (n + 2))
	go.call(front, Vector3(0, 0, -3))
	await _secs(0.4)
	await _shot(out, "o_full")
	var spot := Vector3(f.x - 3.0, 0, f.y + 7.0)
	game.cam.zoom = 0.45
	for k in 4:
		var look: Vector3 = [Vector3(3, 0, -3), Vector3(-3, 0, 3), Vector3(3, 0, 1), Vector3(-1, 0, -3)][k]
		go.call(spot, look)
		game.script_input = { "aim_down": k >= 2 }
		await _secs(1.2)
		await _shot(out, "o_arm_%d" % k)
	game.script_input = {}
	game.daylight.set_time(0.0)
	go.call(spot, Vector3(3, 0, -3))
	game.script_input = { "aim_down": true }
	await _secs(1.5)
	await _shot(out, "o_arm_night")
	for k in 2:
		game.script_input = { "aim_down": true, "fire_pressed": true }
		await _secs(0.07 + 0.05 * k)
		await _shot(out, "o_arrow_%d" % k)
		game.script_input = { "aim_down": true }
		await _secs(1.2)
	game.daylight.set_time(0.5)
	game.script_input = { "aim_down": true, "fire_pressed": true }
	await _secs(0.09)
	await _shot(out, "o_arrow_day")
	game.script_input = {}
	game.player.bow.perks = ["rift"]
	Bow.rebuild(game.player.bow)
	game._rename_bow()
	game._bow_look()
	game.player.bow.cooldown = 0.25
	go.call(spot, Vector3(3, 0, -3))
	game.script_input = { "aim_down": true }
	await _secs(1.2)
	for k in 7:
		game.script_input = { "aim_down": true, "fire_pressed": true }
		await _secs(0.03 if k % 3 == 0 else 0.26)
		if k % 3 == 0:
			await _shot(out, "o_rift_%d" % k)
	game.script_input = { "aim_down": true }
	await _secs(0.2)
	await _shot(out, "o_rift_battery")
	for k in 4:
		go.call(spot, [Vector3(3, 0, -3), Vector3(-3, 0, 3), Vector3(3, 0, 1), Vector3(-1, 0, -3)][k])
		game.script_input = { "aim_down": k != 1 }
		await _secs(1.0)
		await _shot(out, "o_riftbow_%d" % k)
	game.daylight.set_time(0.0)
	go.call(spot, Vector3(3, 0, -3))
	game.script_input = { "aim_down": true }
	await _secs(1.2)
	await _shot(out, "o_riftbow_night")
	game.script_input = { "aim_down": true, "fire_pressed": true }
	await _secs(0.03)
	await _shot(out, "o_rift_night")
	print("  rift: %s, cells %.1f" % [game.player.bow.title, game.player.cells])
	game.script_input = {}
	game.cam.zoom = 1.0
	game.daylight.set_time(0.0)
	go.call(Vector3(f.x - 1.0, 0, f.y + 7.0), Vector3(0, 0, -4))
	await _secs(1.5)
	await _shot(out, "o_night")
	print("odditron: %s, perks %s, points %d" % [game.odditron.state, game.player.bow.perks, game.combat.points])
	game.get_tree().quit()


func _shrine_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	for g: Dictionary in game.gates.list:
		if not Gates.locked(g):
			game.gates.open(g)
	var q: Dictionary = game.builder.quest
	var go := func(p: Vector3, look: Vector3) -> void:
		game.player.pos = p
		game.cam.snap(game.player.pos)
		game.script_target = p + look
	var use := func() -> void:
		var n := game.shrine.near(game.player.pos, game.player.buffs)
		print("  E: %s" % n.get("prompt", "(nothing)"))
		if n.has("cost"):
			game.combat.points -= int(n.cost)
		if not n.is_empty():
			(n.use as Callable).call()
	var f: Vector2 = q.shrine.front
	var front := Vector3(f.x - 0.3, 0, f.y)
	go.call(front + Vector3(3.5, 0, 2.5), Vector3(-3, 0, -1))
	await _frames(30)
	await _secs(1.0)
	await _shot(out, "sh_dormant")
	go.call(front, Vector3(-3, 0, 0))
	await _secs(0.5)
	use.call()
	await _shot(out, "sh_dormant_prompt")
	var lp: Vector2 = q.journals[0].at
	go.call(Vector3(lp.x + 0.8, 0, lp.y + 0.3), Vector3(-2, 0, -1))
	await _secs(0.4)
	use.call()
	await _secs(1.5)
	await _shot(out, "sh_journal")
	var v: Array = game.quests.keyed.shed.door.rect
	var vm := Vector3((float(v[0]) + float(v[2])) / 2.0, 0, float(v[3]) + 0.9)
	go.call(vm + Vector3(1.5, 0, 2.5), Vector3(-1, 0, -2))
	await _secs(1.0)
	await _shot(out, "sh_shed")
	game.quests.drop_key("shed", vm)
	go.call(vm, Vector3(0, 0, -2))
	game.quests.take_key("shed")
	await _secs(1.0)
	use.call()
	await _secs(1.2)
	await _shot(out, "sh_shed_open")
	var c: Vector3 = q.shed.cell
	go.call(Vector3(c.x + 0.3, 0, c.z + 0.9), Vector3(-0.5, 0, -2))
	await _secs(2.0)
	await _shot(out, "sh_shed_inside")
	use.call()
	await _secs(0.5)
	await _shot(out, "sh_cell_taken")
	go.call(front, Vector3(-3, 0, 0))
	await _secs(0.5)
	use.call()
	await _secs(3.5)
	await _shot(out, "sh_powered")
	go.call(front + Vector3(3.5, 0, 2.5), Vector3(-3, 0, -1))
	await _secs(1.0)
	await _shot_at(out, "sh_powered_far", q.shrine.dial)
	game.daylight.set_time(0.0)
	await _secs(1.0)
	await _shot_at(out, "sh_powered_night", q.shrine.dial)
	game.daylight.set_time(1.0)
	print("  order: %s" % [game.shrine.order])
	var wrong: String = game.shrine.order[1]
	var seq: Array = [wrong] + game.shrine.order
	for k in seq.size():
		var sym: String = seq[k]
		var u: Array = q.bells[sym].use
		var at := Vector3((float(u[0]) + float(u[2])) / 2.0, 0, float(u[3]) + 0.75)
		go.call(at, Vector3(0, 0, -2))
		await _secs(0.8)
		if k == 0 or k == seq.size() - 1 or sym == "sun":
			await _shot(out, "sh_bell_%d_%s" % [k, sym])
		use.call()
		await _secs(0.6)
		if k == 0 or sym == "sun":
			await _shot(out, "sh_ring_%d_%s" % [k, sym])
		await _secs(Shrine.ANSWER_AFTER + 0.4)
		print("  rang %s: got %d, %s" % [sym, game.shrine.got, game.shrine.state])
	await _secs(0.9)
	await _shot(out, "sh_arc_up")
	await _secs(1.2)
	await _shot(out, "sh_arc_high")
	while game.shrine.state != "awake":
		await game.get_tree().process_frame
	go.call(front + Vector3(3.5, 0, 2.5), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot_at(out, "sh_awake", q.shrine.dial)
	game.combat.points = 5000
	go.call(front, Vector3(-3, 0, 0))
	await _secs(0.6)
	await _shot(out, "sh_awake_prompt")
	use.call()
	await _secs(0.7)
	await _shot(out, "sh_cards_rolling")
	await _secs(1.9)
	await _shot(out, "sh_cards_landed")
	print("  offered %s" % [game.shrine.offer])
	game.shrine.choose(0)
	await _secs(0.45)
	await _shot(out, "sh_engulf")
	await _secs(1.5)
	await _shot(out, "sh_after")
	print("shrine: %s, buffs %s, points %d, locked %s" % [game.shrine.state, game.player.buffs, game.combat.points, game.player.locked])
	Buffs.grant(game.player, "wrath")
	go.call(Vector3(-30, 0, 18), Vector3(0, 0, -3))
	await _secs(0.5)
	var ring: Array = []
	for k in 7:
		var a := TAU * k / 7.0
		ring.append(game.spawn_zombie("walker", game.player.pos + Vector3(sin(a), 0, cos(a)) * 2.6, 90.0, false))
	await _secs(1.0)
	await _shot(out, "sh_wrath_before")
	game.player.god = false
	game.hurt_player(1.0, ring[0])
	game.player.god = true
	await _secs(0.22)
	await _shot(out, "sh_wrath_wave")
	await _secs(0.4)
	await _shot(out, "sh_wrath_air")
	await _secs(3.0)
	await _shot(out, "sh_wrath_landed")
	print("wrath: %d thrown, %d up again, cooldown %.1f s" % [ring.size(), ring.filter(func(z: Zombie) -> bool:
		return is_instance_valid(z) and z.alive and z.air == null).size(), game._wrath_t])
	game.get_tree().quit()


func _anim_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.player.infinite_ammo = true
	var home := game.player.pos
	var ahead := Vector3(-1, 0, -1).normalized()
	var shot_close := func(name: String) -> void:
		if DisplayServer.get_name() == "headless":
			return
		await RenderingServer.frame_post_draw
		var img := game.get_viewport().get_texture().get_image()
		var c := game.cam.unproject_position(game.player.pos + Vector3(0, 1.0, 0))
		var r := Rect2i(int(c.x) - 100, int(c.y) - 70, 200, 140)
		r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
		var crop := img.get_region(r)
		crop.resize(800, 560, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%s.png" % [out, name])
	var hold := func(move: Vector3, aim: bool, sprint: bool, secs: float) -> void:
		game.player.pos = home
		game.cam.snap(game.player.pos)
		game.script_input = { "move": Vector2(move.x, move.z), "aim_down": aim, "sprint": sprint }
		var t := 0.0
		while t < secs:
			game.script_target = game.player.pos + ahead * 6.0 + Vector3(0, Game.AIM_HEIGHT, 0)
			game.cam.snap(game.player.pos)
			await game.get_tree().process_frame
			t += game.get_process_delta_time()
	await _frames(30)
	await hold.call(Vector3.ZERO, false, false, 1.5)
	await shot_close.call("an_idle")
	await hold.call(Vector3.ZERO, true, false, 1.2)
	await shot_close.call("an_aim")
	var side := ahead.cross(Vector3.UP).normalized()
	for m: Array in [["jog_fwd", ahead, false, false], ["jog_left", -side, false, false], ["jog_right", side, false, false],
			["jog_back", -ahead, false, false], ["aim_fwd", ahead, true, false], ["aim_left", -side, true, false],
			["sprint", ahead, false, true]]:
		await hold.call(m[1], m[2], m[3], 0.9)
		await shot_close.call("an_%s_a" % m[0])
		await hold.call(m[1], m[2], m[3], 0.0)
		await _secs(0.17)
		await shot_close.call("an_%s_b" % m[0])
	game.script_input = { "move": Vector2.ZERO, "aim_down": true }
	game.player.pos = home
	await _secs(1.0)
	game.script_input.fire_pressed = true
	for k in [0.1, 0.3, 0.5, 0.7, 0.9]:
		await _secs(0.2)
		await shot_close.call("an_reload_%d" % int(k * 10))
	print("anim demo: %d shots in %s" % [17 + 5, out])
	game.get_tree().quit()


func _tour(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.script_target = game.player.pos + Vector3(-2, 0, -3)
	await _secs(0.8)
	await _frames(30)
	await _shot(out, "0_start_gates_shut")
	if not game.builder:
		game.get_tree().quit()
		return
	game.player.pos = Vector3(2, 0, 38.6)
	game.cam.snap(game.player.pos)
	game._press_e()
	var g: Dictionary = game.gates.list[0]
	print("barricade with 0 points: open %s" % g.open)
	game.combat.points = 1000
	await _frames(2)
	print("prompt: '%s' (affordable %s)" % [game.hud.prompt, game.hud.prompt_ok])
	game._press_e()
	print("barricade with 1000 points: open %s, %d points left" % [g.open, game.combat.points])
	await _secs(1.0)
	await _shot(out, "0_barricade_bought")
	game.gates.open_all()
	var n := 1
	for key: String in ["S", "V", "I", "G", "C", "L", "M", "O"]:
		var p: Vector2 = game.builder.homes[key]
		game.player.pos = Vector3(p.x, 0, p.y)
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(-2, 0, -3)
		await _secs(0.8)
		await _frames(20)
		print("%s at %s" % [key, game.player.pos])
		await _shot(out, "%d_%s" % [n, String(game.builder.layout.areas[key].short).to_lower()])
		n += 1
	for spot: Array in [["9_inn_yard", Vector3(36, 0, 31.5)], ["10_behind_inn", Vector3(47, 0, 4)],
			["11_chapel_west_doors", Vector3(8, 0, -39.5)]]:
		game.player.pos = spot[1]
		game.cam.snap(game.player.pos)
		game.script_target = game.player.pos + Vector3(-2, 0, -3)
		await _secs(0.8)
		await _frames(20)
		await _shot(out, spot[0])
	game.get_tree().quit()


func _soak_shot() -> void:
	var best: Zombie = null
	var bd := 18.0
	for item: Variant in game.zombies:
		if not is_instance_valid(item) or not (item as Zombie).alive or (item as Zombie).rise > 0.0:
			continue
		var d := (item as Zombie).pos.distance_to(game.player.pos)
		if d < bd:
			bd = d
			best = item as Zombie
	if best == null:
		return
	var shot := game.player.bow.duplicate()
	shot.range = 40.0
	var cols := Bow.perk_colors(game.player.bow)
	if not cols.is_empty():
		shot.color = cols[-1]
	var origin := game.rig.bow_tip()
	game.arrows.volley(origin, (game._part_pos(best, "torso") - origin).normalized(), shot)


const SOAK_SEEK := 8.0
const SOAK_SWING_SLACK := 0.4
const SOAK_REACHED := 1.8
const SOAK_BLADE_GRACE := 2.5


func _soak_swing() -> void:
	var best: Zombie = null
	var bd := SOAK_SEEK
	for item: Variant in game.zombies:
		if not is_instance_valid(item) or not (item as Zombie).alive or (item as Zombie).rise > 0.0:
			continue
		var d := (item as Zombie).pos.distance_to(game.player.pos)
		if d < bd:
			bd = d
			best = item as Zombie
	if best:
		game.script_target = best.pos
	game.script_input.fire_down = best != null and bd < float(game.player.melee.range) + SOAK_SWING_SLACK


const SOAK_PERKS := [["splinter", "lance", "livewire", "ember"], ["powder", "rime", "splinter"],
	["livewire", "rime", "lance"], ["powder", "ember", "livewire"]]

func _soak(secs: float, spot: String, shoot := false, lit := false) -> void:
	game.scripted = true
	game.player.god = true
	game.player.infinite_ammo = true
	var fire_t := 0.0
	var set_i := -1
	if game.gates:
		game.gates.open_all()
	var home: Vector2 = game.builder.homes.get(spot, game.builder.layout.start) if game.builder else Vector2(Game.START.x, Game.START.z)
	game.player.pos = Vector3(home.x, 0, home.y)
	game.cam.snap(game.player.pos)
	game.script_target = game.player.pos + Vector3(-2, 0, -3)
	game.horde.start_wave(4)
	var info := {}
	var took: Array = []
	var t := 0.0
	var kills0: int = game.combat.stats.kills
	var culled := 0
	var swings := 0
	var bow_out := 0.0
	while t < secs:
		await game.get_tree().process_frame
		t += 1.0 / 60.0
		if game.player.events.has("swing"):
			swings += 1
		if game.horde.state == "break":
			game.horde.call_next()
		if lit:
			_keep_the_past_open(Vector3(home.x, 0, home.y))
		var blade: bool = lit and game.lantern.lamp == "carried"
		if blade and game.player.weapon == "bow":
			bow_out += 1.0 / 60.0
		if blade:
			_soak_swing()
		elif shoot:
			var k := int(t / 15.0) % SOAK_PERKS.size()
			if k != set_i:
				set_i = k
				game.player.bow.perks = []
				for id: String in SOAK_PERKS[k]:
					Bow.grant_perk(game.player.bow, id)
			fire_t -= 1.0 / 60.0
			if fire_t <= 0.0:
				fire_t = 0.35
				_soak_shot()
		for item: Variant in game.zombies.duplicate():
			if not is_instance_valid(item) or not (item as Zombie).alive:
				continue
			var z := item as Zombie
			if not z.patrol.is_empty():
				continue
			var zid := z.get_instance_id()
			if not info.has(zid):
				info[zid] = { "z": z, "from": z.pos, "area": game.builder.layout.area_at(z.pos.x, z.pos.z) if game.builder else "",
					"t0": t, "best": INF, "best_t": t, "reached": false }
			var rec: Dictionary = info[zid]
			var d := Vector2(z.pos.x - game.player.pos.x, z.pos.z - game.player.pos.z).length()
			if d < rec.best - 0.5:
				rec.best = d
				rec.best_t = t
			if d < SOAK_REACHED and not rec.reached:
				rec.reached = true
				rec.reached_t = t
				took.append(t - rec.t0)
			if d < SOAK_REACHED and (not blade or t - float(rec.reached_t) > SOAK_BLADE_GRACE):
				culled += 1
				var away := Vector3(z.pos.x - game.player.pos.x, 0, z.pos.z - game.player.pos.z).normalized()
				game.combat.kill(z, "torso", game._part_pos(z, "torso"), away, 0.4, { "quiet": true, "points": 0 })
	var by_area := {}
	var recycled := 0
	var coming := 0
	var stuck: Array = []
	for zid: int in info:
		var rec: Dictionary = info[zid]
		by_area[rec.area] = int(by_area.get(rec.area, 0)) + 1
		if rec.reached:
			continue
		if not is_instance_id_valid(zid) or not (instance_from_id(zid) as Zombie).alive:
			recycled += 1
		elif t - float(rec.best_t) > 12.0 and float(rec.best) > 4.0:
			var zz := instance_from_id(zid) as Zombie
			stuck.append("%s from %s (%.0f, %.0f), now (%.1f, %.1f), %.0f m off, path %d" % [zz.variant, rec.area,
				rec.from.x, rec.from.z, zz.pos.x, zz.pos.z, rec.best, game.horde.nav.dist_at(zz.pos.x, zz.pos.z)])
		else:
			coming += 1
	took.sort()
	var med: float = took[took.size() / 2] if not took.is_empty() else 0.0
	var slow: float = took.back() if not took.is_empty() else 0.0
	print("soak at %s for %.0f s: %d rose %s, %d reached him (median %.1f s, slowest %.1f s), %d recycled, %d still coming, %d stuck" % [
		spot, secs, info.size(), by_area, took.size(), med, slow, recycled, coming, stuck.size()])
	for line: String in stuck:
		print("  stuck: ", line)
	print("  ended in wave %d (%s), %s, weather %s" % [game.horde.round, game.horde.state, game.daylight.phase().to_lower(), game.weather.state])
	if lit:
		print("  lantern %s, lit %s, quest done %s, ring %.1f m" % [game.lantern.lamp, game.lantern.lit(), game.lantern.done(), game.slice.era.radius])
		print("  the drowned light %s" % game.drowned_light.state)
		print("  in his off hand: %s; the %s in hand; %d swings, %d killed by the blade, %d culled; the bow out %.1f s while carrying" % [
			"the lantern" if game.player.lantern_drawn() else "nothing", game.player.weapon, swings,
			game.combat.stats.kills - kills0 - culled, culled, bow_out])
	game.get_tree().quit()


func _keep_the_past_open(home: Vector3) -> void:
	if game.lantern.lamp == "carried":
		game.lantern.fuel = Lantern.BURN
	if game.drowned_light.state == "ready":
		game.player.pos = home
		game.cam.snap(home)
		game._kindle()
	if game.drowned_light.state == "open":
		game.drowned_light.t = minf(game.drowned_light.t, DrownedLight.RUSH_T)


func _frames(n: int) -> void:
	for i in n:
		await game.get_tree().process_frame


func _shot(out: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("shot (headless, none) ", name)
		return
	await RenderingServer.frame_post_draw
	game.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await game.get_tree().process_frame


func _ready_to_fire() -> void:
	while game.player.cool > 0.0:
		await game.get_tree().process_frame


func _release(held: Dictionary) -> void:
	await _ready_to_fire()
	var before := game.player.ammo
	game.script_input = held.duplicate()
	game.script_input.fire_pressed = true
	while game.player.ammo == before:
		await game.get_tree().process_frame
	game.script_input = held.duplicate()


func _demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.pos = Vector3(-3.5, 0, 18)
	game.cam.snap(game.player.pos)
	var wall := Vector3(-8.9, 0, 18)
	game.script_target = wall
	await _secs(0.5)
	await _release({})
	await _frames(3)
	await _shot(out, "1_hip_in_flight")
	await _ready_to_fire()
	game.script_input = { "aim_down": true }
	game.script_target = wall + Vector3(0, 0, 1.5)
	await _secs(1.2)
	await _shot(out, "2_aimed")
	await _release({ "aim_down": true })
	var far := Vector3(-3.5, 0, 4)
	for target in [wall + Vector3(0, 0, -1.4), far, wall + Vector3(0, 0, 1.0)]:
		game.script_target = target
		await _ready_to_fire()
		await _secs(0.2)
		await _release({})
	game.script_input = {}
	await _frames(40)
	await _shot(out, "3_stuck")
	print("ammo after volley ", game.player.ammo, " stuck ", game.arrows.stuck.size())
	for r in game.arrows.stuck:
		print("  stuck at ", (r.node as Node3D).position)
	var spots: Array = []
	for r in game.arrows.stuck:
		spots.append((r.at as Vector3) + Vector3(0.7, 0, 0.3))
	for target in spots:
		for f in 400:
			var d := Vector2(target.x - game.player.pos.x, target.z - game.player.pos.z)
			if d.length() < 0.3:
				break
			game.script_input = { "move": d.normalized() }
			game.script_target = target + Vector3(-2, 0, 0)
			await game.get_tree().process_frame
	game.script_input = {}
	await _frames(30)
	await _shot(out, "4_picked_up")
	for r in game.arrows.stuck:
		print("  left at ", (r.node as Node3D).position)
	print("ammo after pickup ", game.player.ammo, " stuck ", game.arrows.stuck.size())
	game.get_tree().quit()


func _nearest_alive() -> Zombie:
	var best: Zombie = null
	for z: Zombie in game.zombies:
		if z.alive and z.rise <= 0.0 and (best == null or z.pos.distance_to(game.player.pos) < best.pos.distance_to(game.player.pos)):
			best = z
	return best


func _combat_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.pos = Vector3(4, 0, 20)
	game.cam.snap(game.player.pos)
	var a := game.spawn_zombie("walker", Vector3(4, 0, 11), 90.0, false)
	game.spawn_zombie("walker", Vector3(7.5, 0, 12), 90.0, false)
	game.spawn_zombie("walker", Vector3(0.5, 0, 12.5), 90.0, false)
	game.spawn_zombie("walker", Vector3(9, 0, 14), 90.0, true)
	game.script_target = Vector3(4, 0, 14)
	await _secs(1.6)
	await _shot(out, "c1_walkers")
	game.script_input = { "aim_down": true }
	var t_end := Time.get_ticks_msec() + 1100
	while Time.get_ticks_msec() < t_end:
		game.script_target = game._part_pos(a, "head")
		await game.get_tree().process_frame
	await _release({ "aim_down": true })
	game.script_input = {}
	await _frames(8)
	await _shot(out, "c2_headshot")
	print("after headshot: lead alive ", is_instance_valid(a) and a.alive, " points ", game.combat.points)
	game.player.select(1)
	var swings := 0
	var shot3 := false
	t_end = Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < t_end:
		var z := _nearest_alive()
		if z == null:
			break
		game.script_target = game._part_pos(z, "torso")
		var close := Vector2(z.pos.x - game.player.pos.x, z.pos.z - game.player.pos.z).length() < float(game.player.melee.range) + z.radius
		game.script_input = { "fire_down": close }
		if game.player.swing_t >= 0.0 and game.player.swing_t < 0.05 and close:
			swings += 1
		if not shot3 and game.player.swing_t > 0.38 and game.player.swing_t < 0.5:
			shot3 = true
			await _shot(out, "c3_knife")
		await game.get_tree().process_frame
	game.script_input = {}
	await _frames(20)
	await _shot(out, "c4_cleared")
	print("after the knife: kills ", game.combat.stats.kills, " points ", game.combat.points, " hp ", game.player.hp, " zombies ", game.zombies.size())
	for k in 5:
		var ang := TAU * k / 5.0
		game.spawn_zombie("walker", game.player.pos + Vector3(sin(ang), 0, cos(ang)) * 2.4, 90.0, false)
	t_end = Time.get_ticks_msec() + 20000
	while game.player.alive and Time.get_ticks_msec() < t_end:
		game.script_target = game.player.pos + Vector3(0, 0, -3)
		await game.get_tree().process_frame
	await _secs(0.4)
	await _shot(out, "c5_down")
	await _secs(2.6)
	await _shot(out, "c6_you_died")
	print("dead: ", not game.player.alive, " stats ", game.combat.stats, " stuck ", game.arrows.stuck.size(), " ammo ", game.player.ammo)
	game.get_tree().quit()


func _waves_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.player.pos = Vector3(4, 0, 20)
	game.cam.snap(game.player.pos)
	game.script_target = Vector3(4, 0, 14)
	await _secs(1.0)
	await _shot(out, "w1_break")
	game.horde.call_next()
	await _secs(0.5)
	await _shot(out, "w2_wave_1")
	while game.horde.alive_count() < 3:
		await game.get_tree().process_frame
	await _secs(0.5)
	var z: Zombie = game.horde.zombies[-1]
	game.script_target = Vector3(z.pos.x, 0, z.pos.z)
	await _secs(0.4)
	await _shot(out, "w3_rising")
	print("rising at ", z.pos, " dist ", z.pos.distance_to(game.player.pos))
	var t_end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < t_end:
		var n := _nearest_alive()
		if n and n.pos.distance_to(game.player.pos) < 7.0:
			break
		if n:
			game.script_target = Vector3(n.pos.x, 0, n.pos.z)
		await game.get_tree().process_frame
	await _shot(out, "w4_closing_in")
	var near := _nearest_alive()
	print("closing: alive ", game.horde.alive_count(), " left ", game.horde.left(), " nearest ", near.pos.distance_to(game.player.pos) if near else -1.0)
	game.get_tree().quit()


func _shot_at(out: String, name: String, at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		print("shot (headless, none) ", name)
		return
	await RenderingServer.frame_post_draw
	var img := game.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	var c := game.cam.unproject_position(at)
	var r := Rect2i(int(c.x) - 240, int(c.y) - 170, 480, 300)
	r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
	var crop := img.get_region(r)
	crop.resize(960, 600, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_close.png" % [out, name])
	print("shot ", name)


func _demo_fire(z: Zombie, part: String, power: float, dmg: float, dice: float, outward := 0.0, explosive := false,
		extra := {}) -> void:
	game.combat.roll = func() -> float: return dice
	var aim := func() -> Vector3:
		var p := game._part_pos(z, part)
		var o := p - game._part_pos(z, "torso")
		o.y = 0.0
		return p + (o.normalized() * outward if o.length() > 1e-4 else Vector3.ZERO)
	var t_end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < t_end:
		game.script_target = aim.call()
		await game.get_tree().process_frame
	var at: Vector3 = aim.call()
	var shot := Bow.create()
	shot.power = power
	shot.dmg = dmg
	shot.range = 40.0
	shot.explosive = explosive
	shot.merge(extra, true)
	var origin := game.rig.bow_tip()
	game.sfx.shoot(origin, game.arrows.fire(origin, (at - origin).normalized(), shot))
	game.rig.release()


func _armor_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var at := _open_spot(Vector3(-1, 0, -0.3).normalized(), 5.0, [])
	var row: Array = []
	var dress := [["scrap", ["head"]], ["scrap", ["head", "torso", "legLL"]], ["scrap", ["head", "torso", "armUL", "armLL", "legUL", "legUR", "armUR"]],
		["plate", Armor.PARTS]]
	for k in 4:
		var z := game.spawn_zombie("knight" if k == 3 else "walker", at + Vector3(-2.4 + 1.6 * k, 0, 0), 1e5 if k == 3 else 400.0, false)
		z.speed = 0.0
		z.facing = PI * 0.25
		Armor.dress(z, String(dress[k][0]), dress[k][1], 100.0)
		row.append(z)
	await _secs(1.0)
	await _shot_at(out, "r1_lineup", at + Vector3(0, 1, 0))
	var kn: Zombie = row[3]
	var helm := 0
	while Armor.covers(kn, "head") and helm < 12:
		await _demo_fire(kn, "head", 0.55, 45.0, 0.9)
		helm += 1
		await _secs(0.12)
		if helm == 2:
			await _shot_at(out, "r2_glance", kn.pos + Vector3(0, 1.8, 0))
		await _secs(0.25)
	await _secs(0.3)
	await _shot_at(out, "r3_helm_off", kn.pos + Vector3(0, 1.4, 0))
	print("armor: helm off after ", helm, " glancing arrows; knight hp ", roundi(kn.hp))
	await _demo_fire(kn, "torso", 0.95, 45.0, 0.9)
	await _secs(0.4)
	print("armor: through the breastplate, knight hp ", roundi(kn.hp), " plate ", roundi(float(kn.armor.get("torso", {}).get("hp", 0))))
	for k in 2:
		await _demo_fire(kn, "torso", 0.55, 45.0, 0.9, 0.0, false, { "acid": true, "color": Bow.PERKS.acid.color })
		await _secs(0.3)
	await _secs(1.2)
	await _shot_at(out, "r4_acid", kn.pos + Vector3(0, 1.2, 0))
	await _secs(2.0)
	await _shot_at(out, "r5_acid_after", kn.pos + Vector3(0, 1.0, 0))
	print("armor: after acid, knight wears ", kn.armor.keys())
	game.get_tree().quit()


func _new_powers_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.infinite_ammo = true
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var fire := func(shot: Dictionary, at: Vector3) -> void:
		shot.spread = 0.0
		var origin := game.rig.bow_tip()
		game.sfx.shoot(origin, game.arrows.volley(origin, (at - origin).normalized(), shot, Callable(), at, null))
		game.rig.release()
	var aim := func(at: Vector3) -> void:
		var t_end := Time.get_ticks_msec() + 400
		while Time.get_ticks_msec() < t_end:
			game.script_target = at
			await game.get_tree().process_frame
	var pack := func(c: Vector3, n: int, hp: float) -> Array:
		var zs: Array = []
		for k in n:
			var z := game.spawn_zombie("walker", c + Vector3(cos(k * 2.4) * (0.9 + 0.4 * k), 0, sin(k * 2.4) * (0.9 + 0.4 * k)), hp, false)
			z.speed = 0.0
			zs.append(z)
		return zs
	var clear_all := func() -> void:
		for z: Variant in game.zombies.duplicate():
			if is_instance_valid(z) and (z as Zombie).alive:
				game.combat.hurt(z, 1e6, Vector3.UP, 0.1, { "quiet": true })
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "void")
	game._bow_look()
	var c1 := _open_spot(Vector3(0, 0, -1), 9.0, [])
	var zs: Array = await pack.call(c1, 6, 300.0)
	for k in zs.size():
		game.effects.mark(zs[k], 260.0, k == 2)
	await _secs(0.5)
	await _shot_at(out, "v1_marked", c1 + Vector3(0, 1, 0))
	await aim.call(game._part_pos(zs[0], "torso"))
	game.player.bow.dmg = 2000.0
	await fire.call(game.player._shot(), game._part_pos(zs[0], "torso"))
	await _secs(0.35)
	await _shot_at(out, "v2_bursts", c1 + Vector3(0, 1, 0))
	await _secs(0.5)
	await _shot_at(out, "v3_hole", c1 + Vector3(0, 1, 0))
	await _secs(1.0)
	await _shot_at(out, "v4_hole_late", c1 + Vector3(0, 1, 0))
	print("void: alive %d of %d" % [zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and (z as Zombie).alive).size(), zs.size()])
	clear_all.call()
	await _secs(2.0)
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "ember")
	Bow.grant_perk(game.player.bow, "trailblazer")
	game._bow_look()
	var c2 := _open_spot(Vector3(1, 0, -1).normalized(), 12.0, [])
	zs = await pack.call(c2, 4, 400.0)
	await aim.call(c2 + Vector3(0, 0.6, 0))
	var sh: Dictionary = game.player._shot()
	sh.trail = "ember"
	await fire.call(sh, c2 + Vector3(0, 0.4, 0))
	await _secs(0.5)
	await _shot_at(out, "t1_trail", (game.player.pos + c2) * 0.5 + Vector3(0, 1, 0))
	await _secs(1.2)
	await _shot_at(out, "t2_trail_burning", (game.player.pos + c2) * 0.5 + Vector3(0, 1, 0))
	clear_all.call()
	await _secs(1.0)
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "shrapnel")
	game._bow_look()
	var dirv := Vector3(-1, 0, -1).normalized()
	var c3 := _open_spot(dirv, 7.0, [])
	var line: Array = []
	for k in 4:
		var z := game.spawn_zombie("walker", c3 + dirv * (k * 1.4), 400.0, false)
		z.speed = 0.0
		line.append(z)
	await aim.call(game._part_pos(line[0], "torso"))
	await fire.call(game.player._shot(), game._part_pos(line[0], "torso"))
	await _secs(0.12)
	await _shot_at(out, "s1_splinter", c3 + dirv * 2.0 + Vector3(0, 1, 0))
	print("splinter: hp %s" % [line.map(func(z: Zombie) -> int: return roundi(z.hp))])
	clear_all.call()
	await _secs(1.0)
	for pk: String in ["splinter", "trinity"]:
		game.player.bow.perks = []
		Bow.grant_perk(game.player.bow, pk)
		Bow.grant_perk(game.player.bow, pk)
		game._bow_look()
		var at := game.player.pos + Vector3(0, 1.0, -14.0)
		await aim.call(at)
		await fire.call(game.player._shot(), at)
		await _secs(0.09)
		await _shot_at(out, "p_%s_plus" % pk, game.player.pos + Vector3(0, 1, -5))
		await _secs(1.0)
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "barrage")
	Bow.grant_perk(game.player.bow, "barrage")
	Bow.grant_perk(game.player.bow, "overload")
	game._bow_look()
	var at2 := game.player.pos + Vector3(6.0, 1.0, -12.0)
	await aim.call(at2)
	for k in 5:
		game.player.cool = 0.0
		var s: Dictionary = game.player._fire()
		game.player.volley_left = 0
		await fire.call(s, at2)
		if s.get("overload", false):
			print("overloaded: arrow %d, speed %.0f dmg %.0f" % [k + 1, float(s.speed), float(s.dmg)])
		await _secs(game.player._volley_gap())
	await _shot_at(out, "b_barrage", game.player.pos + Vector3(2, 1, -5))
	await _secs(1.0)
	game.get_tree().quit()


func _powers_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var frames := func(nm: String, n: int, at: Vector3) -> void:
		for k in n:
			await _shot_at(out, "%s_%02d" % [nm, k], at)
	var release := func(z: Zombie, off: Vector3, to: Variant) -> void:
		var t_end := Time.get_ticks_msec() + 500
		while Time.get_ticks_msec() < t_end:
			game.script_target = game._part_pos(z, "torso") + off
			await game.get_tree().process_frame
		game.player.cool = 0.0
		var shot := game.player._fire()
		shot.spread = 0.0
		var origin := game.rig.bow_tip()
		var at := game._part_pos(z, "torso") + off
		game.sfx.shoot(origin, game.arrows.volley(origin, (at - origin).normalized(), shot, Callable(), to, z.mesh_of("torso") if to != null else null))
		game.rig.release()
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "ember")
	Bow.grant_perk(game.player.bow, "trinity")
	game._bow_look()
	var s1 := _open_spot(Vector3(0, 0, -1), 10.0, [])
	var a := game.spawn_zombie("walker", s1, 400.0, false)
	a.speed = 0.0
	await _secs(0.6)
	await release.call(a, Vector3.ZERO, game._part_pos(a, "torso"))
	await frames.call("t1_trinity", 8, (game.player.pos + s1) * 0.5 + Vector3(0, 1, 0))
	await _secs(0.4)
	await _shot_at(out, "t2_trinity_hit", s1 + Vector3(0, 1, 0))
	print("trinity: hp ", roundi(a.hp))
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "rime")
	Bow.grant_perk(game.player.bow, "homing")
	game._bow_look()
	var s2 := _open_spot(Vector3(1, 0, -1).normalized(), 10.0, [s1])
	var b := game.spawn_zombie("walker", s2, 400.0, false)
	b.speed = 0.0
	await _secs(0.6)
	var side := (s2 - game.player.pos).cross(Vector3.UP).normalized()
	await release.call(b, -side * 2.2, null)
	await frames.call("h1_homing", 8, (game.player.pos + s2) * 0.5 + Vector3(0, 1, 0))
	await _secs(0.3)
	print("homing: chilled ", b.chill > 0.0)
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "acid")
	Bow.grant_perk(game.player.bow, "ricochet")
	game._bow_look()
	var s3 := _open_spot(Vector3(-1, 0, -1).normalized(), 8.0, [s1, s2])
	var trio: Array = []
	for off: Vector3 in [Vector3.ZERO, Vector3(-3.0, 0, -1.5), Vector3(-0.5, 0, -4.0)]:
		var z := game.spawn_zombie("walker", s3 + off, 400.0, false)
		z.speed = 0.0
		trio.append(z)
	await _secs(0.6)
	await release.call(trio[0], Vector3.ZERO, null)
	await frames.call("r1_ricochet", 12, s3 + Vector3(-1.2, 1, -1.5))
	print("ricochet: acid on ", trio.filter(func(z: Variant) -> bool: return not is_instance_valid(z) or (z as Zombie).acid > 0.0 or not (z as Zombie).alive).size(), " of 3")
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "reaper")
	game._bow_look()
	game.player.ammo = 20
	var s4 := _open_spot(Vector3(0.3, 0, -1).normalized(), 6.0, [s1, s2, s3])
	var d := game.spawn_zombie("walker", s4, 10.0, false)
	d.speed = 0.0
	await _secs(0.6)
	await release.call(d, Vector3.ZERO, null)
	for k in 6:
		await _secs(0.06)
		await _shot_at(out, "k1_reaper_%02d" % k, (game.player.pos + s4) * 0.5 + Vector3(0, 1, 0))
	print("reaper: ammo ", game.player.ammo, " (fired one from 20)")
	game.player.bow.perks = []
	Bow.grant_perk(game.player.bow, "livewire")
	Bow.grant_perk(game.player.bow, "graviton")
	game._bow_look()
	var s5 := _open_spot(Vector3(-0.3, 0, -1).normalized(), 4.0, [s1, s2, s3, s4])
	var away := (s5 - game.player.pos).normalized()
	var row: Array = []
	for k in 4:
		var z := game.spawn_zombie("walker", s5 + away * 2.2 * k + away.cross(Vector3.UP) * (0.4 if k % 2 == 1 else -0.3), 120.0, false)
		z.speed = 0.0
		row.append(z)
	await _secs(0.6)
	var t_end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < t_end:
		game.script_target = s5 + away * 3.0 + Vector3(0, 1, 0)
		await game.get_tree().process_frame
	game.player.cool = 0.0
	var gshot := game.player._fire()
	var gorigin := game.rig.bow_tip()
	game.waves.volley(gorigin, s5 + away * 3.0 - gorigin, gshot)
	game.sfx.play("graviton", gorigin)
	game.rig.release()
	for k in 8:
		await _secs(0.05)
		await _shot_at(out, "g1_graviton_%02d" % k, s5 + away * 3.0 + Vector3(0, 1, 0))
	print("graviton: hit ", row.filter(func(z: Variant) -> bool: return not is_instance_valid(z) or (z as Zombie).hp < 120.0).size(), " of 4, cells ", snappedf(game.player.cells, 0.1))
	var o := game.odditron if game.odditron else Odditron.new()
	o.shown = "acid"
	o.upgrade = true
	o.use = "ready"
	if o != game.odditron:
		game.hud.roll = o.showing()
	await _secs(0.3)
	await _shot_at(out, "s1_swap", game.player.pos)
	o.use = ""
	o.shown = ""
	o.upgrade = false
	game.hud.roll = {}
	if o != game.odditron:
		o.free()
	game.get_tree().quit()


func _acid_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var acid := { "color": Bow.PERKS.acid.color, "acid": true }
	var s5 := _open_spot(Vector3(0, 0, -1), 5.0, [])
	var e := game.spawn_zombie("walker", s5, 2000.0, false)
	var f := game.spawn_zombie("walker", s5 + Vector3(1.6, 0, 0.3), 400.0, false)
	e.speed = 0.0
	f.speed = 0.0
	await _secs(0.8)
	game.effects.roll = func() -> float: return 0.5
	await _demo_fire(e, "torso", 0.4, 10.0, 0.9, 0.0, false, acid)
	await _secs(0.8)
	await _shot_at(out, "a1_corroding", s5 + Vector3(0.8, 1, 0))
	game.effects.roll = func() -> float: return 0.01
	await _demo_fire(f, "torso", 0.4, 10.0, 0.9, 0.0, false, acid)
	for k in 4:
		await _secs(0.3)
		game.effects.roll = randf
		await _shot_at(out, "a2_melt_%d" % k, s5 + Vector3(0.8, 0.8, 0))
	print("acid: corroding ", e.acid > 0.0, " melted ", not is_instance_valid(f) or not f.alive)
	game.get_tree().quit()


func _lake_probe() -> void:
	game.scripted = true
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 20)
	print("lake spots ", game.horde.lake_spots.size(), " lake_round(7) ", Horde.lake_round(7), " count ", Horde.round_count(7))
	await _secs(0.5)
	game._dbg_kill_all()
	game.horde.to_spawn = 0
	game.horde.start_wave(7)
	game.horde.nav.update(game.player.pos.x, game.player.pos.z)
	var reach := 0
	for sp: Array in game.horde.lake_spots:
		if game.horde.nav.dist_at((sp[1] as Vector3).x, (sp[1] as Vector3).z) < Nav.FAR:
			reach += 1
	for sp: Array in game.horde.lake_spots.slice(0, 6):
		var l: Vector3 = sp[1]
		var c := game.horde.nav.cell_of(l.x, l.z)
		print("spot ", l, " cell ", c, " blocked ", game.horde.nav.blocked[c] if c >= 0 else -1, " dist ", game.horde.nav.dist[c] if c >= 0 else -1, " area ", game.slice.built.layout.area_at(l.x, l.z))
	print("player cell ", game.horde.nav.cell_of(game.player.pos.x, game.player.pos.z), " d ", game.horde.nav.dist_at(game.player.pos.x, game.player.pos.z), " bounds ", game.horde.grid.bounds)
	print("hold ", game.horde.hold, " reachable spots ", reach, " direct spawn ", game.horde.spawn("lurker", 50.0, game.player.pos))
	for k in 12:
		await _secs(1.0)
		var near := INF
		var kinds := {}
		for z: Zombie in game.horde.zombies:
			if z.alive:
				near = minf(near, z.pos.distance_to(game.player.pos))
				kinds[z.variant] = int(kinds.get(z.variant, 0)) + 1
		print("t ", k + 1, " state ", game.horde.state, " round ", game.horde.round, " to_spawn ", game.horde.to_spawn, " alive ", kinds, " nearest %.1f" % near)
	game.get_tree().quit()


func _lurker_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.daylight.set_time(1.0)
	var spot: Array = game.horde.lake_spots[0]
	var best := INF
	for s: Array in game.horde.lake_spots:
		var d := (s[1] as Vector3).distance_to(Vector3(-8, 0, -40))
		if d < best:
			best = d
			spot = s
	var shore: Vector3 = spot[1]
	var away := (shore - Vector3((spot[0] as Vector3).x, 0, (spot[0] as Vector3).z)).normalized()
	game.player.pos = shore + away * 4.0
	game.cam.zoom = 0.3
	game.script_target = shore
	game.sight.on = false
	game.cam.snap(game.player.pos)
	await _secs(0.5)
	var a := game.spawn_zombie("lurker", shore + away * 3.0 + away.cross(Vector3.UP) * 1.5, 100.0, false)
	a.speed = 0.0
	await _secs(0.6)
	await _shot_at(out, "l1_standing", a.pos + Vector3(0, 0.5, 0))
	var vis := 0
	for m in a.meshes:
		if m and (m as MeshInstance3D).is_visible_in_tree():
			vis += 1
	var b := game.spawn_zombie("lurker", shore + away.cross(Vector3.UP) * -3.0, 100.0, false)
	for k in 4:
		await _secs(0.12)
		await _shot_at(out, "l2_trot_%d" % k, b.pos + Vector3(0, 0.5, 0))
	game.slice.lake.frenzy_to = 1.0
	var c: Zombie = game.horde._spawn_from_lake("lurker", 100.0, game.player.pos)
	for k in 5:
		await _secs(0.17)
		await _shot_at(out, "l3_emerge_%d" % k, c.pos + Vector3(0, 0.8, 0))
	game.daylight.set_time(0.0)
	await _secs(2.0)
	await _shot_at(out, "l4_night", game.player.pos)
	print("lurker demo done")
	game.get_tree().quit()


func _perks_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var perk := func(id: String) -> Dictionary:
		var p: Dictionary = { "color": Bow.PERKS[id].color }
		p.merge(Bow.PERKS[id].get("set", {}))
		return p
	var s1 := _open_spot(Vector3(0, 0, -1), 7.0, [])
	var a := game.spawn_zombie("walker", s1, 400.0, false)
	var b := game.spawn_zombie("walker", s1 + Vector3(0.8, 0, 0.3), 400.0, false)
	a.speed = 0.0
	b.speed = 0.0
	await _secs(0.6)
	await _demo_fire(a, "torso", 0.4, 10.0, 0.9, 0.0, false, perk.call("ember"))
	await _secs(1.5)
	await _shot_at(out, "p1_ember", s1 + Vector3(0, 1, 0))
	print("ember: burning ", a.burn > 0.0, " / spread ", b.burn > 0.0, " hp ", roundi(a.hp))
	var s2 := _open_spot(Vector3(1, 0, -1).normalized(), 7.0, [s1])
	var c := game.spawn_zombie("walker", s2, 300.0, false)
	c.speed = 0.0
	await _secs(0.6)
	for k in 3:
		await _demo_fire(c, "torso", 0.4, 10.0, 0.9, 0.0, false, perk.call("rime"))
		await _secs(0.2)
	await _secs(0.2)
	await _shot_at(out, "p2_frozen", s2 + Vector3(0, 1, 0))
	print("rime: frozen ", c.frozen > 0.0, " crust ", c.crust.size())
	await _demo_fire(c, "torso", 0.9, 400.0, 0.9, 0.0, false, perk.call("rime"))
	await _secs(0.12)
	await _shot_at(out, "p3_shatter", s2 + Vector3(0, 0.6, 0))
	var s3 := _open_spot(Vector3(-1, 0, -1).normalized(), 7.0, [s1, s2])
	var line: Array = []
	for k in 4:
		var z := game.spawn_zombie("walker", s3 + Vector3(-2.2 * k, 0, -0.6 * k), 400.0, false)
		z.speed = 0.0
		line.append(z)
	await _secs(0.6)
	await _demo_fire(line[0], "torso", 0.4, 10.0, 0.9, 0.0, false, perk.call("livewire"))
	await _secs(0.05)
	await _shot_at(out, "p4_livewire", s3 + Vector3(-3.3, 1, -0.9))
	await _secs(0.35)
	await _shot_at(out, "p5_locked_up", s3 + Vector3(-3.3, 1, -0.9))
	print("livewire: hit ", line.filter(func(z: Zombie) -> bool: return z.hp < z.max_hp).size(), "/4")
	Bow.grant_perk(game.player.bow, "splinter")
	Bow.grant_perk(game.player.bow, "ember")
	var s4 := _open_spot(Vector3(0, 0, -1), 5.0, [s1, s2, s3])
	game.script_target = s4
	await _secs(0.6)
	var shot := game.player.bow.duplicate()
	shot.range = 40.0
	shot.color = Bow.PERKS.ember.color
	var origin := game.rig.bow_tip()
	game.sfx.shoot(origin, game.arrows.volley(origin, (s4 + Vector3(0, 0.05, 0) - origin).normalized(), shot))
	game.rig.release()
	await _secs(0.5)
	await _shot_at(out, "p6_splinter_fire", s4)
	print("splinter: fx ", game.fx.n, " kills ", game.combat.stats.kills)
	game.get_tree().quit()


func _until_armed(limit := 2.0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while game.bombs.list.is_empty() and Time.get_ticks_msec() < end:
		await game.get_tree().process_frame


func _blast_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.player.pos = Vector3(4, 0, 18)
	game.cam.snap(game.player.pos)
	var s1 := _open_spot(Vector3(0, 0, -1), 7.0, [])
	var z := game.spawn_zombie("walker", s1, 90.0, false)
	z.speed = 0.0
	await _secs(0.6)
	await _demo_fire(z, "torso", 0.6, 10.0, 0.3, 0.0, true)
	await _until_armed()
	var at := s1 + Vector3(0, 1.1, 0)
	await _secs(0.35)
	await _shot_at(out, "b1_fuse", at)
	while not game.bombs.list.is_empty():
		await game.get_tree().process_frame
	await _secs(0.05)
	await _shot_at(out, "b2_burst", at)
	await _secs(1.4)
	await _shot_at(out, "b3_after", at)
	var far := 0.0
	for c in game.corpses.list:
		for pp in (c as Ragdoll).parts:
			if pp.body:
				far = maxf(far, Vector2((pp.body as Node3D).global_position.x - s1.x, (pp.body as Node3D).global_position.z - s1.z).length())
	print("inside: furthest piece %.1f m" % far)
	print("inside: alive ", is_instance_valid(z) and z.alive, " kills ", game.combat.stats.kills, " limbs ", game.combat.stats.limbs)
	var away := -game.cam.global_transform.basis.z
	away.y = 0.0
	var s2 := _open_spot(away.normalized(), 7.0, [s1])
	var group: Array = []
	for k in 3:
		var a := TAU * k / 3.0
		var zz := game.spawn_zombie("walker", s2 + Vector3(sin(a), 0, cos(a)) * 1.1, 90.0, false)
		zz.speed = 0.0
		group.append(zz)
	var tough := game.spawn_zombie("brute", s2 + Vector3(0, 0, 1.6), 4000.0, false)
	tough.speed = 0.0
	await _secs(0.6)
	game.combat.roll = func() -> float: return 0.4
	game.script_target = s2
	await _secs(0.5)
	var shot := Bow.create()
	shot.power = 0.6
	shot.dmg = 45.0
	shot.range = 40.0
	shot.explosive = true
	var origin := game.rig.bow_tip()
	game.sfx.shoot(origin, game.arrows.fire(origin, (s2 + Vector3(0, 0.05, 0) - origin).normalized(), shot))
	game.rig.release()
	await _until_armed()
	await _secs(0.3)
	await _shot_at(out, "b4_ground_fuse", s2)
	while not game.bombs.list.is_empty():
		await game.get_tree().process_frame
	await _secs(0.05)
	await _shot_at(out, "b5_ground_burst", s2)
	await _secs(1.5)
	await _shot_at(out, "b6_ground_after", s2 + Vector3(0, 0, 1))
	tough.speed = 1.0
	await _secs(2.0)
	await _shot_at(out, "b7_crawler", tough.pos)
	print("ground: group dead ", group.filter(func(g) -> bool: return not is_instance_valid(g) or not (g as Zombie).alive).size(),
		"/3, tough alive ", tough.alive, " crawler ", tough.crawler, " kills ", game.combat.stats.kills, " fx ", game.fx.n)
	game.get_tree().quit()


func _find_wall(from: Vector3) -> Array:
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var p0 := from + Vector3(0, 1.2, 0)
		var th := game.slice.grid.ray_segment(p0 + d * 4.0, p0 + d * 8.0)
		if not th.is_empty() and th.collider.kind != "rock" and th.collider.kind != "stone" \
				and game.slice.grid.ray_segment(p0, p0 + d * 4.0).is_empty():
			return [th.point, d]
	return []


func _open_spot(pref: Vector3, dist: float, taken: Array) -> Vector3:
	var base := atan2(pref.x, pref.z)
	for k in 24:
		var a := base + (k / 2 + 1) * 0.26 * (1 if k % 2 == 0 else -1) if k > 0 else base
		var d := Vector3(sin(a), 0, cos(a))
		var at := game.player.pos + d * dist
		var p0 := game.player.pos + Vector3(0, 1.2, 0)
		if not game.slice.grid.ray_segment(p0, at + Vector3(0, 1.2, 0)).is_empty() or game.slice.grid.resolve(at, 0.6) != at:
			continue
		if taken.any(func(t: Vector3) -> bool: return t.distance_to(at) < 3.0):
			continue
		return at
	return game.player.pos + pref * dist


func _gore_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	var found := []
	for c: Vector3 in [Vector3(4, 0, 18), Vector3(-6, 0, 10), Vector3(12, 0, 6), Vector3(0, 0, 0), Vector3(-10, 0, 24)]:
		found = _find_wall(c)
		if not found.is_empty():
			game.player.pos = c
			break
	if found.is_empty():
		print("gore demo: no wall found")
		game.get_tree().quit()
		return
	game.cam.snap(game.player.pos)
	var wall: Vector3 = found[0]
	var wd: Vector3 = found[1]
	var z := game.spawn_zombie("walker", Vector3(wall.x, 0, wall.z) - wd * 1.6, 90.0, false)
	z.speed = 0.0
	await _secs(0.6)
	await _demo_fire(z, "torso", 0.95, 400.0, 0.99)
	await _secs(0.25)
	await _shot_at(out, "g1_pinned", wall)
	await _secs(1.6)
	await _shot_at(out, "g1b_hanging", wall)
	print("pinned: ", game.combat.stats.pinned, " corpse pinned ", is_instance_valid(z) == false and game.corpses.list.back().pinned())
	var side := Vector3(-wd.z, 0, wd.x)
	var taken: Array = [Vector3(wall.x, 0, wall.z) - wd * 1.6]
	var s2 := _open_spot(side, 6.0, taken)
	taken.append(s2)
	var z2 := game.spawn_zombie("walker", s2, 90.0, false)
	z2.speed = 0.0
	await _secs(0.6)
	await _demo_fire(z2, "head", 0.9, 400.0, 0.99)
	await _secs(0.12)
	var head_at := s2 + Vector3(0, 1.5, 0)
	await _shot_at(out, "g2_head", head_at)
	await _secs(1.2)
	await _shot_at(out, "g2b_after", head_at)
	var s3 := _open_spot(-side, 7.0, taken)
	taken.append(s3)
	var z3 := game.spawn_zombie("walker", s3, 90.0, false)
	await _secs(0.6)
	await _demo_fire(z3, "armUL", 0.8, 5.0, 0.0, 0.05)
	await _secs(0.15)
	await _shot_at(out, "g3_arm_off", z3.pos + Vector3(0, 1.0, 0))
	await _secs(1.0)
	await _shot_at(out, "g3b_still_coming", z3.pos + Vector3(0, 1.0, 0))
	print("arm: alive ", z3.alive, " arm off ", z3.mesh_of("armUL") == null or z3.mesh_of("armLL") == null, " limbs ", game.combat.stats.limbs)
	var s4 := _open_spot(-wd, 7.0, taken)
	var z4 := game.spawn_zombie("walker", s4, 90.0, false)
	await _secs(0.6)
	await _demo_fire(z4, "legUL", 0.8, 5.0, 0.0)
	await _secs(0.2)
	await _shot_at(out, "g4_leg_off", z4.pos + Vector3(0, 0.6, 0))
	await _secs(2.0)
	await _shot_at(out, "g4b_crawling", z4.pos + Vector3(0, 0.4, 0))
	while is_instance_valid(z4) and z4.alive and Vector2(z4.pos.x - game.player.pos.x, z4.pos.z - game.player.pos.z).length() > 1.4:
		game.script_target = z4.pos
		await game.get_tree().process_frame
	await _secs(0.5)
	await _shot_at(out, "g4c_biting", game.player.pos)
	print("crawler: ", z4.crawler, " speed ", z4.speed, " hp ", game.player.hp)
	z3.speed = 0.0
	await _secs(5.0)
	await _shot_at(out, "g5_pools", wall)
	print("gore: drops %d decals %d gibs %d pools %d corpses %d" % [game.gore.p_n, game.gore.d_count, game.gore.g_count, game.gore.pools.size(), game.corpses.list.size()])
	game.get_tree().quit()


func _horde_perf(n_zombies := 30, n_bodies := 20, feast := false, at := Vector3(4, 0, 20), past := false) -> void:
	game.scripted = true
	game.horde.timer = INF
	if feast:
		await _feast_in_full_swing()
	if past:
		await _the_light_in_him()
	game.player.pos = at
	game.player.max_hp = 1e9
	game.player.hp = 1e9
	game.cam.snap(game.player.pos)
	game.script_target = at + Vector3(0, 0, -6)
	for k in n_bodies:
		var a := TAU * k / float(n_bodies) + 0.1
		var zd := game.spawn_zombie("walker", game.player.pos + Vector3(sin(a), 0, cos(a)) * (3.0 + float(k % 4)), 90.0, false)
		game.combat.kill(zd, "torso", game._part_pos(zd, "torso"), Vector3(sin(a), 0, cos(a)), 0.6)
	await _secs(0.3)
	for k in n_zombies:
		var a := TAU * k / float(n_zombies)
		var r := 6.0 + 8.0 * float(k % 3) / 2.0
		game.spawn_zombie(["walker", "walker", "jogger", "runner", "brute"][k % 5], game.player.pos + Vector3(sin(a), 0, cos(a)) * r, 90.0, false)
	await _secs(1.0)
	var frames := 0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var vp := game.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var sums := { "process": 0.0, "physics": 0.0, "render": 0.0, "gpu": 0.0 }
	var peaks := { "process": 0.0, "physics": 0.0, "render": 0.0 }
	var spikes: Array = []
	var ticks0 := game.frame_timer.ticks
	if past:
		game._kindle()
	while Time.get_ticks_usec() - t0 < 6000000:
		await game.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft := (now - last) / 1000.0
		worst = maxf(worst, ft)
		last = now
		frames += 1
		var w := { "process": float(game.frame_timer.last.process), "physics": float(game.frame_timer.last.physics),
			"render": RenderingServer.viewport_get_measured_render_time_cpu(vp),
			"gpu": RenderingServer.viewport_get_measured_render_time_gpu(vp) }
		for k: String in w:
			sums[k] += float(w[k])
			if peaks.has(k):
				peaks[k] = maxf(peaks[k], float(w[k]))
		if ft > 18.0:
			spikes.append("%.1f ms (process %.1f physics %.1f render %.1f; %s)" % [ft, w.process, w.physics, w.render,
				", ".join(game.perf.keys().map(func(k: String) -> String: return "%s %.1f" % [k, game.perf[k]]))])
	var avg := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("horde perf: %d zombies, %d ragdolls, %d frames, avg %.2f ms (%.0f fps), worst %.2f ms" % [game.horde.alive_count(),
		game.corpses.list.size(), frames, avg, 1000.0 / avg, worst])
	var ticks := maxi(1, game.frame_timer.ticks - ticks0)
	print("  cpu per frame avg: process %.2f physics %.2f render %.2f other %.2f (gpu %.2f) · peaks process %.2f physics %.2f render %.2f" % [
		sums.process / frames, sums.physics / frames, sums.render / frames,
		avg - (sums.process + sums.physics + sums.render) / frames, sums.gpu / frames, peaks.process, peaks.physics,
		peaks.render])
	print("  physics per tick avg %.2f (%d ticks)" % [sums.physics / ticks, ticks])
	print("  sections: %s" % ", ".join(game.perf.keys().map(func(k: String) -> String: return "%s %.2f" % [k, game.perf[k]])))
	print("  draw calls %d objects %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	if feast:
		print("  Feast Night at %.1f s, the ring %.0f m round the hook, %d lamps alight" % [game.lantern.feast_t, game.slice.era.radius,
			game.lantern_look.lamps_alight().size()])
	if past:
		print("  the drowned light %s %.1f s, the past %.0f m round him" % [game.drowned_light.state, game.drowned_light.t, game.slice.era.radius])
	for sp: String in spikes.slice(0, 6):
		print("  spike " + sp)
	game.get_tree().quit()


const DOOR_MOMENTS := [0.0, 0.25, 0.5, 0.9, 2.6]
const DOOR_CELL := Vector2i(460, 460)
const DOOR_STAND := 2.4


func _doors_demo(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	game.scripted = true
	game.horde.timer = INF
	game.player.god = true
	game.sight.on = false
	game.daylight.set_time(1.0)
	await _secs(1.0)
	for g: Dictionary in game.gates.list:
		if g.style in ["cage", "bricks"]:
			continue
		var away := Vector3(0, 0, DOOR_STAND) if g.axis == "x" else Vector3(DOOR_STAND, 0, 0)
		game.player.pos = Gates.mid(g, 0.0) + away
		game.player.vel = Vector3.ZERO
		game.script_target = Gates.mid(g, 1.0)
		game.cam.snap(game.player.pos)
		await _secs(0.8)
		var name := "%d_%s" % [int(g.id), String(g.name).to_snake_case().replace(" ", "_")]
		if g.style == "sealed":
			await _shot(out, "before_the_lab_opens")
		var strip := Image.create(DOOR_CELL.x * DOOR_MOMENTS.size(), DOOR_CELL.y, false, Image.FORMAT_RGB8)
		var began := Time.get_ticks_msec()
		for k in DOOR_MOMENTS.size():
			while Time.get_ticks_msec() - began < float(DOOR_MOMENTS[k]) * 1000.0:
				await game.get_tree().process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var img := game.get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				var c := game.cam.unproject_position(Gates.mid(g, 1.0)) * Vector2(img.get_size()) / game.get_viewport().get_visible_rect().size
				strip.blit_rect(img, Rect2i(Vector2i(c) - DOOR_CELL / 2, DOOR_CELL), Vector2i(DOOR_CELL.x * k, 0))
			if k == 0:
				game.gates.open(g, game.player.pos)
				began = Time.get_ticks_msec()
		if DisplayServer.get_name() != "headless":
			strip.save_png("%s/%s.png" % [out, name])
		print("door ", name)
	game.get_tree().quit()
