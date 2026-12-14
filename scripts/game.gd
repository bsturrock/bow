class_name Game
extends Node3D

const START := Vector3(4, 0, 18)
const HALLOWMERE := "res://assets/maps/hallowmere.json"
const HUNTER_CLIPS := "res://assets/anims/hunter_clips.json"
const ROUND_START := "res://assets/audio/sfx/round/round_start.wav"
const ROUND_START_DB := -3.0
const INTRO_AT := 1.0
const MAX_SHAKE := 0.8
const UP_TO_HIS_HEART := Vector3(0, 0.12, 0)
const KINDLED_SLOW := 0.35
const KINDLE_CUT_SHORT := 4.0
const SLICE_RUNS := ["--shots", "--combat", "--waves", "--gore", "--blast", "--perks", "--acid", "--armor", "--powers", "--newpowers", "--walls", "--debug", "--horde-perf"]
const AIM_HEIGHT := 1.15
const LINE_TOL := 0.6
const SHORE := 0.8

var slice: Slice
var player: Player
var rig: HunterRig
var blade_trail: BladeTrail
var arrows: Arrows
var waves: GravWaves
var pause_menu: PauseMenu
var sfx: Sfx
var music: Music
var weather: Weather
var daylight: Daylight
var sight: Sight
var voices: Voices
var dialogue: Dialogue
var barks: Barks
var _kills_seen := 0
var round_sting: AudioStreamPlayer
var cam: IsoCamera
var hud: Hud
var aim_point := Vector3.ZERO
const POINT_BLANK := 2.0
const LAID_BELOW_RELIC := 1.2
const DIP_T := 0.6
const DIP_FROM_R := 4.0
const LONG_MOVE := 1.0
const NAV_STRIPS := 3
const BENCH_REFUSED_CUE := "hit_metal"
var combat := Combat.new()
var gore: Gore
var fx: Fx
var bombs: Bombs
var effects: Effects
var physics: PhysicsWorld
var corpses: Corpses
var horde: Horde
var zombies: Array:
	get:
		return horde.zombies
var seen_zombies: Array:
	get:
		return horde.zombies.filter(func(z: Zombie) -> bool: return not z.alive or (z.seen > 0.5 and z.air == null))
var slow_t := 0.0
var time_scale := 1.0
var _swinging := false
var wheel_t := 0.0
var fire_pressed := false
var script_input := {}
var scripted := false
var scripted_crank := false
var script_target := Vector3.ZERO
var debug: DebugPanel
var lens: Lens
var aim_on_zombie := false
var aim_part: Node3D
var perf := {}
var frame_timer: FrameTimer
var _frame_ms: Array = []
var _perf_t := 0.0
var map_name := ""
var builder: MapBuilder
var whereabouts: Whereabouts
var gates: Gates
var quests: Quests
var workbench: Workbench
var fletcher: Fletcher
var shrine: Shrine
var odditron: Odditron
var lift: Lift
var lift_look: LiftLook
var hand_bell: HandBell
var mill: Mill
var crafting: Crafting
var offerings: Offerings
var monk_lock: MonkLock
var lab: Lab
var laid: LaidWeapons
var edmund: Edmund
var lantern: Lantern
var lantern_look: LanternLook
var drowned_light: DrownedLight
var drowned_light_look: DrownedLightLook
var figures: Figures
var climb: Climb
var feast: FeastNight
var machete: Machete
var _lab_lines: Array = []
var _edmund_over := false
var _dip := 0.0
var _nav_strips: Array[Rect2] = []
var _shed_t := 0.0
const SHED_KEEP := 20


const EDMUND_HP_MIN := 8000.0
const EDMUND_HP_MAX := 50000.0
const BARS_KNOCK := 6.0
const BARS_FLING := 0.8


func _edmund_hp() -> float:
	return clampf(55.0 * Horde.base_hp(maxi(horde.round, 10)), EDMUND_HP_MIN, EDMUND_HP_MAX)
var cellar: Cellar
var upstairs: Upstairs
var loft: Upstairs
var study: Study
var view := CloseView.new()
var dials_open := false
var _study_hp := 0.0
var _flame_t := 0.0
var _ride_off := Vector3.ZERO
var _chain_t := 0.0
var _jangle_t := 0.0
var keys_open := false
var _keys_hp := 0.0
var _gaoler_at := Vector3.INF
var _cut_set := Vector2(INF, INF)
var _kills := 0
var _wrath_t := 0.0
var gwave: GravityWave
var _upgrade_sound: AudioStreamPlayer3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	map_name = _pick_map(args)
	var si := args.find("--seed")
	var fixed_seed := int(args[si + 1]) if si >= 0 and si + 1 < args.size() else -1
	if fixed_seed >= 0:
		seed(fixed_seed)
	slice = Slice.new()
	if map_name == "hallowmere":
		builder = MapBuilder.build(MapLayout.load_file(HALLOWMERE))
		whereabouts = Whereabouts.new(builder.layout)
		slice.use_map(builder)
	add_child(slice)
	if whereabouts:
		whereabouts.era = slice.era
	var model := Slice.load_glb(Slice.DIR + "hunter.glb")
	slice.dress(model)
	rig = HunterRig.new()
	add_child(rig)
	rig.setup(model, slice.meta.rig, float(slice.meta.hunterLeg), slice.meta.bow)
	blade_trail = BladeTrail.new()
	add_child(blade_trail)
	if ResourceLoader.exists(HUNTER_CLIPS) or FileAccess.file_exists(HUNTER_CLIPS):
		rig.clips = ZombieClips.load_file(HUNTER_CLIPS)
	arrows = Arrows.new()
	var nk := rig.nocked as MeshInstance3D
	if nk:
		arrows.use_model(nk.mesh, nk.material_override)
	arrows.floor_surface = slice.floor_surface
	arrows.bounds = slice.grid.bounds
	arrows.flesh_ray = func(p0: Vector3, p1: Vector3, ig: Array) -> Dictionary:
		return Combat.ray_flesh(zombies, corpses, p0, p1, ig)
	arrows.on_flesh = combat.arrow_hit
	combat.grid = slice.grid
	add_child(arrows)
	sfx = Sfx.new()
	sfx.space_at = slice.space_at
	add_child(sfx)
	Tones.fill(sfx)
	music = Music.new()
	if fixed_seed >= 0:
		music.rng.seed = fixed_seed
	add_child(music)
	voices = Voices.new()
	voices.sfx = sfx
	dialogue = Dialogue.new()
	add_child(dialogue)
	barks = Barks.new(dialogue)
	round_sting = AudioStreamPlayer.new()
	if ResourceLoader.exists(ROUND_START):
		round_sting.stream = load(ROUND_START)
	round_sting.volume_db = ROUND_START_DB
	add_child(round_sting)
	weather = Weather.new()
	add_child(weather)
	weather.setup(slice)
	if fixed_seed >= 0:
		weather.rng.seed = fixed_seed
	weather.space_at = slice.space_at
	weather.heard = sfx.played
	daylight = Daylight.new()
	add_child(daylight)
	weather.daylight = daylight
	sight = Sight.new()
	sight.occlusion = slice.occlusion
	if slice.occlusion and builder:
		for key: String in builder.layout.buildings:
			if bool((builder.layout.buildings[key] as Dictionary).get("known", false)):
				slice.occlusion.opened[key] = true
	gore = Gore.new()
	gore.grid = slice.grid
	add_child(gore)
	combat.gore = gore
	fx = Fx.new()
	add_child(fx)
	slice.fires.fx = fx
	gwave = GravityWave.new()
	add_child(gwave)
	combat.fx = fx
	physics = PhysicsWorld.new()
	add_child(physics)
	physics.build(slice.world.colliders, slice.world.roofs)
	corpses = Corpses.new()
	corpses.world = physics
	corpses.on_pool = func(x: float, z: float, r: float) -> void: gore.pool(x, z, r)
	add_child(corpses)
	horde = Horde.new()
	horde.corpses = corpses
	add_child(horde)
	if builder:
		gates = Gates.new()
		gates.era = slice.era
		gates.setup(builder.gates, slice.grid)
		add_child(gates)
		gates.opened.connect(_gate_opened)
		gates.closed.connect(_gate_closed)
		quests = Quests.new().setup(builder.quest, gates, dialogue, sfx)
		add_child(quests)
		workbench = Workbench.new().setup(builder.quest)
		fletcher = Fletcher.new().setup(builder.quest, slice.era)
		shrine = Shrine.new().setup(builder.quest, gates, dialogue, sfx, fixed_seed)
		add_child(shrine)
		if builder.quest.has("odditron"):
			odditron = Odditron.new().setup(builder.quest, sfx, fixed_seed)
			add_child(odditron)
		if builder.quest.has("lift"):
			lift = Lift.new().setup(builder.quest, sfx)
			lift.grid = slice.grid
			add_child(lift)
		if builder.quest.has("crafting"):
			crafting = Crafting.new().setup(builder.quest, sfx)
			add_child(crafting)
		if builder.quest.has("offerings"):
			offerings = Offerings.new().setup(builder.quest, sfx)
			add_child(offerings)
		if builder.quest.has("monks"):
			monk_lock = MonkLock.new().setup(builder.quest, sfx, fixed_seed)
			add_child(monk_lock)
		if builder.quest.has("lab"):
			lab = Lab.new().setup(builder.quest, gates, sfx, fx)
			add_child(lab)
		if builder.quest.has("cellar"):
			cellar = Cellar.new().setup(builder.quest, sfx)
			add_child(cellar)
		if builder.quest.has("upstairs"):
			upstairs = Upstairs.new().setup(builder.quest)
			add_child(upstairs)
		if builder.quest.has("loft"):
			loft = Upstairs.new().setup(builder.quest, "loft")
			add_child(loft)
		if builder.quest.has("safe"):
			study = Study.new().setup(builder.quest, sfx, fixed_seed)
			add_child(study)
		if builder.quest.get("lift", {}).has("bell_hook"):
			hand_bell = HandBell.new().setup(builder.quest, sfx)
			add_child(hand_bell)
		if builder.quest.has("lantern"):
			lantern = Lantern.new().setup(builder.quest)
			drowned_light = DrownedLight.new()
			drowned_light_look = DrownedLightLook.new().setup(drowned_light, fx, sfx, gwave)
			add_child(drowned_light_look)
			lantern_look = LanternLook.new().setup(lantern, sfx, slice.era)
			lantern_look.fx = fx
			lantern_look.light = drowned_light
			add_child(lantern_look)
			figures = Figures.new().setup(builder.layout.data.get("past", {}), slice.era)
			add_child(figures)
			var on_roofs := figures.roof_nodes()
			for id: String in on_roofs:
				if slice.roofs.has(id):
					(slice.roofs[id].nodes as Array).append(on_roofs[id])
			climb = Climb.new().setup(lantern.data)
			add_child(climb)
			feast = FeastNight.new().setup(lantern, slice.era, horde, weather, daylight, music, sfx)
			feast.figures = figures
			feast.look = lantern_look
			feast.fx = fx
			add_child(feast)
		if builder.quest.has("mill"):
			mill = Mill.new().setup(builder.quest, sfx)
			mill.has_shovel = func() -> bool: return crafting != null and crafting.parts.get("shovel", "") == Items.CARRIED
			add_child(mill)
		if builder.quest.has("machete") and crafting:
			machete = Machete.new().setup(builder.quest, crafting, sfx)
			add_child(machete)
	horde.setup(slice.grid, slice.world.spawns, Zombie.load_looks(slice), slice.meta.zombie.parts, ZombieClips.load_file())
	if slice.map_meshes and not slice.map_meshes.water_rects.is_empty():
		horde.set_lake(slice.map_meshes.water_rects)
	Ragdoll.on_splash = func(at: Vector3, power: float, small: bool) -> void:
		_splash(at, power, false, small)
	gore.on_water = func(at: Vector3) -> void:
		_splash(Vector3(at.x, LakeGlow.SURFACE, at.z), 0.3, false, true)
	horde.living = Living.new().setup(slice.era)
	horde.nav.present = slice.era.ground_of_the_dead
	slice.era.on_present_change = horde.nav.rebuild_rect
	slice.era.on_cave = _cave_turned
	if gates:
		gates.nav = horde.nav
		slice.occlusion.rebuild_sight()
	bombs = Bombs.new()
	bombs.combat = combat
	bombs.arrows = arrows
	bombs.fx = fx
	bombs.zombies = horde.zombies
	bombs.corpses = corpses
	add_child(bombs)
	effects = Effects.new()
	effects.combat = combat
	effects.fx = fx
	effects.gore = gore
	effects.grid = slice.grid
	effects.zombies = horde.zombies
	effects.arrows = arrows
	add_child(effects)
	combat.effects = effects
	arrows.on_land = bombs.arm
	arrows.on_stop = func(a: Dictionary, p: Vector3, d: Vector3) -> void:
		if a.get("shrapnel", false):
			effects.shrapnel(a, p, d)
	arrows.on_trail = effects.patch
	arrows.on_beam_end = _beam_end
	arrows.seek = _seek
	arrows.next_target = _next_target
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	waves = GravWaves.new()
	waves.zombies = horde.zombies
	waves.corpses = func() -> Array: return corpses.list
	waves.grid = slice.grid
	waves.combat = combat
	waves.fx = fx
	add_child(waves)
	if shrine:
		shrine.offerings = offerings
		shrine.look = ShrineLook.new().setup(builder.quest, shrine.order, fx, effects, sfx, slice.fires)
		add_child(shrine.look)
	if odditron:
		odditron.look = OdditronLook.new().setup(builder.quest, fx, effects, sfx, slice.fires)
		add_child(odditron.look)
		odditron.look.build_hymn(odditron.order)
	if lift:
		lift.on_grid_change = func(r: Rect2) -> void: horde.nav.rebuild_rect(r)
		lift_look = LiftLook.new().setup(lift)
		add_child(lift_look)
		horde.gaoler_beat = lift.data.get("gaoler", {})
	_hide_what_fell_from_the_past()
	if machete:
		machete.fx = fx
		if slice.occlusion:
			machete.knows = slice.occlusion.knows_at
	if mill:
		mill.fx = fx
		if odditron and bool(odditron.data.get("handle", {}).get("pond", false)):
			odditron.handle_reachable = mill.drained
	player = Player.new()
	laid = LaidWeapons.new().setup(player, rig, sfx)
	add_child(laid)
	effects.bow = player.bow
	combat.bow = player.bow
	effects.bow_tip = func() -> Vector3:
		return rig.bow_tip() if player.alive and player.weapon == "bow" else Vector3.INF
	var start := START if not builder else Vector3(builder.layout.start.x, 0, builder.layout.start.y)
	player.pos = start
	effects.prewarm(start)
	cam = IsoCamera.new()
	add_child(cam)
	cam.make_current()
	cam.snap(start)
	aim_point = start + Vector3(0, AIM_HEIGHT, -4)
	hud = Hud.new()
	add_child(hud)
	var li := args.find("--lens")
	lens = Lens.new().setup(slice.env, cam, daylight, String(args[li + 1]) if li >= 0 and li + 1 < args.size() else Lens.ORDER[0])
	add_child(lens)
	_bow_look()
	hud.set_weapon_model(rig.bow)
	frame_timer = FrameTimer.new()
	add_child(frame_timer)
	_build_debug()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Demos.run(self, args)
	if not scripted:
		_intro()
	var di := args.find("--do")
	if di >= 0 and di + 1 < args.size():
		_start_with(String(args[di + 1]))


func _start_with(debug_action: String) -> void:
	await get_tree().process_frame
	if not debug.press(debug_action):
		push_error("--do: the debug panel has no action '%s'. It has: %s" % [debug_action, ", ".join(debug.actions.keys())])


func _intro() -> void:
	var id := map_name + "_intro"
	if not Dialogue.LINES.has(id):
		return
	horde.timer = maxf(horde.timer, INTRO_AT + dialogue.length(id))
	await get_tree().create_timer(INTRO_AT).timeout
	if not scripted:
		dialogue.play(id)


static func _pick_map(args: PackedStringArray) -> String:
	var i := args.find("--map")
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	for a: String in SLICE_RUNS:
		if args.has(a):
			return "slice"
	return "hallowmere"


func _press_e() -> void:
	if player.hammer_t >= 0.0:
		return
	var o := _offer()
	if not o.has("use"):
		return
	if o.has("cost"):
		if combat.points < int(o.cost):
			hud.popup("NOT ENOUGH POINTS", false, Hud.REFUSED)
			return
		combat.points -= int(o.cost)
	if o.has("hammer"):
		_swing_hammer(o.hammer, o.use)
	else:
		(o.use as Callable).call()


func _offer() -> Dictionary:
	if not gates or not player.alive:
		return {}
	var idle := {}
	for source: Callable in [_mode_offer, _near.bind(quests), _lantern_offer, _wall_offer, _shrine_offer, _odditron_offer, _bell_near,
			_near.bind(lab), _near.bind(machete), _near.bind(crafting), _near.bind(laid), _near.bind(study), _near.bind(lift), _near.bind(mill),
			_near.bind(cellar), _near.bind(offerings), _near.bind(monk_lock), _bench_offer, _fletcher_offer, _gate_offer]:
		var o: Dictionary = source.call()
		if o.is_empty():
			continue
		if not o.get("idle", false):
			return o
		if idle.is_empty():
			idle = o
	return idle


static func _offer_text(o: Dictionary) -> String:
	if o.is_empty():
		return ""
	return (String(o.prompt) if o.get("hold", false) else "E   %s" % o.prompt) \
		+ ("   %d" % int(o.cost) if o.has("cost") else "") \
		+ ("      F   %s" % o.alt.prompt if o.has("alt") else "")


func _offer_ok(o: Dictionary) -> bool:
	return bool(o.get("ok", combat.points >= int(o.get("cost", 0))))


func _near(thing: Variant) -> Dictionary:
	return thing.near(player.pos) if thing else {}


func _lantern_offer() -> Dictionary:
	return lantern.near(player.pos, _lantern_ctx()) if lantern and not climb.busy() else {}


func _lantern_ctx() -> Dictionary:
	return { "night": daylight.night(), "rain": weather.raining(), "outdoors": String(slice.space_at.call(player.pos)) == "",
		"wet": LakeGlow.wet(player.pos, -SHORE), "past": slice.era.lit_at, "opened": drowned_light.shows_past() }


func _lantern_frame(dt: float) -> void:
	var ctx := _lantern_ctx()
	lantern.hold(player.lantern_drawn())
	lantern.update(dt, player.pos, ctx)
	for e: Dictionary in lantern.events:
		barks.heard("lantern", e)
		lantern_look.heard(e, player.pos)
		feast.heard(e)
		if String(e.kind) == "feast_end":
			_wake_at_the_hearth()
		if String(e.kind) in ["dipped", "woken"]:
			lantern_look.steam(player.pos)
		if String(e.kind) == "woken" and dialogue.line == "lantern_found":
			dialogue.stop()
		if String(e.kind) == "rafter_read" and lantern.data.has("rafter_map"):
			view.open({ "draw": RafterMap.draw, "plan": lantern.data.rafter_map, "prompt": "E   STEP BACK" }, player.hp)
		if String(e.kind) == "climbed" and not climb.go(String(e.from), String(e.to), player.pos):
			player.pos = e.at
			player.vel = Vector3.ZERO
			cam.snap(player.pos)
	lantern.events.clear()
	_climb_frame(dt)
	lantern_look.update(dt, bool(ctx.night), player.pos, float(daylight.look().lamps))
	rig.set_rope(lantern.rope == "carried" and player.alive)
	lantern_look.dress(rig, player.alive)
	feast.update(dt, player.pos)
	hud.dark = maxf(hud.dark, feast.dark())
	_drowned_light_frame(dt)
	if not feast.on():
		_past_from_him()
	_dip_to_black(dt)
	horde.living.update()
	if slice.lake:
		slice.lake.still_falling = slice.era.lit_at(slice.era.crash)
	if lantern.done() and not slice.era.done:
		_after_the_quest()


func _past_from_him() -> void:
	var era := slice.era
	var whole := drowned_light.shows_past()
	era.anchor = Vector3.INF
	era.drawn = whole
	era.everywhere = whole
	era.front = drowned_light.front()
	era.field = DrownedLightLook.FIELD if whole else 1.0
	era.thaw(drowned_light_look.thaw())
	era.reach = drowned_light.radius(era.farthest(Vector2(player.pos.x, player.pos.z))) if whole else lantern_look.reach()
	era.lit = (whole or lantern.lit()) and not (lab and lab.smothers(player.pos, era.lit or whole))


func _dip_to_black(dt: float) -> void:
	_dip = move_toward(_dip, 0.0, dt / DIP_T)
	hud.dark = maxf(hud.dark, _dip)
	var era := slice.era
	var going := not era.lit or drowned_light.state == "closing"
	if lab and going and era.cave_open and lab.still_sealed() and lab.behind_the_door(player.pos):
		hud.dark = maxf(hud.dark, 1.0 - era.radius / DIP_FROM_R)


func _blink() -> void:
	_dip = 1.0
	hud.dark = 1.0
	player.vel = Vector3.ZERO
	cam.snap(player.pos)


func _put_out_of_the_lab() -> void:
	if lab == null or not lab.walls_in(player.pos):
		return
	player.pos = lab.before_the_door(player.pos)
	player.facing = atan2(-1.0, 0.0)
	sfx.play("door_dead", lab.data.door_at)
	_blink()


func _clear_of_what_came_back() -> void:
	var was := player.pos
	player.pos = slice.era.unstuck(was, Player.RADIUS)
	if player.pos.distance_to(was) > LONG_MOVE:
		_blink()


func _cave_turned() -> void:
	var era := slice.era
	_off_map_shown()
	slice.occlusion.rebuild_sight()
	_nav_strips = _strips(era.cave)
	_give_back_arrows(func(rec: Dictionary) -> bool:
		return not rec.get("riding", false) and era.cave.has_point(Vector2(rec.at.x, rec.at.z)))
	if laid:
		laid.put_away(era.cave, era.cave_open)
	if era.cave_open and dialogue.line.begins_with("edmund_"):
		_lab_lines.push_front(dialogue.line)
		dialogue.stop()


static func _strips(r: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var wide := r.size.x / NAV_STRIPS
	for k in NAV_STRIPS:
		out.append(Rect2(r.position.x + k * wide, r.position.y, wide, r.size.y))
	return out


func _drowned_light_frame(dt: float) -> void:
	if lantern.light == "hunter" and feast.dark() == 0.0:
		drowned_light.receive()
	drowned_light.update(dt)
	var chest: Vector3 = (rig.P["torso"] as Node3D).global_position + UP_TO_HIS_HEART
	if lantern_look.on_hook:
		drowned_light_look.hook = lantern_look.on_hook.position + LanternLook.GLASS_UP
	for e: Dictionary in drowned_light.events:
		drowned_light_look.heard(e, chest)
		match String(e.kind):
			"ready":
				if e.from == "coming":
					hud.popup(DrownedLight.NAME.to_upper(), true, DrownedLight.COLOR)
					_kick(0.35)
			"kindling":
				player.kindle_t = 0.0
			"open":
				slow_t = maxf(slow_t, KINDLED_SLOW)
				_kick(0.6)
			"gathering":
				_kick(0.15)
	drowned_light.events.clear()
	drowned_light_look.update(dt, chest)
	hud.dark = maxf(hud.dark, drowned_light_look.hush())
	if player.kindle_t >= 0.0:
		player.kindle_t += dt * (KINDLE_CUT_SHORT if player.trigger and drowned_light.shows_past() else 1.0)
		if player.kindle_t >= HunterRig.kindle_lasts():
			player.kindle_t = -1.0


func _power_chip() -> Dictionary:
	if drowned_light == null or not drowned_light.his():
		return {}
	return { "key": "F", "name": DrownedLight.NAME, "color": DrownedLight.COLOR, "fill": drowned_light.fill(), "ebb": drowned_light.ebb(),
		"ready": drowned_light.state == "ready", "open": drowned_light.state in ["kindling", "open", "closing"] }


func _hands_full() -> bool:
	return not player.alive or player.downed > 0.0 or player.locked or player.riding or player.hammer_t >= 0.0 or climb.busy() or feast.on() \
		or view.is_open() or dials_open or keys_open or (workbench and workbench.open) or (shrine and shrine.use_t >= 0.0)


func _kindle() -> void:
	if drowned_light and not _hands_full():
		drowned_light.kindle(lab != null and lab.smothers(player.pos, false))


func _wake_at_the_hearth() -> void:
	if climb.busy():
		climb.stop()
		player.locked = false
		player.walked = false
		player.riding = false
	if view.is_open():
		view.close()
	if lantern.data.hook.has("land"):
		player.pos = lantern.data.hook.land
	player.vel = Vector3.ZERO
	player.facing = atan2(-1.0, 0.0)
	cam.snap(player.pos)


func _hide_what_fell_from_the_past() -> void:
	for teller: Object in [shrine, odditron, mill, lab, monk_lock]:
		if teller:
			teller.set("era", slice.era)
	for look: Object in [shrine.look if shrine else null, odditron.look if odditron else null, mill, cellar, lab, lift_look]:
		if look:
			for n: Node3D in look.get("today"):
				slice.era.add_thing(n, Era.PRESENT)


func _after_the_quest() -> void:
	slice.era.finish()
	horde.after = true
	physics.show_era(slice.world.colliders + slice.world.era_colliders, slice.world.roofs, true)
	weather.shelter(true)
	slice.occlusion.rebuild_sight()


func _climb_frame(dt: float) -> void:
	var was := player.pos
	climb.update(dt)
	for e: Dictionary in climb.events:
		match String(e.kind):
			"start":
				player.locked = true
				player.walked = true
				player.riding = true
				player.vel = Vector3.ZERO
				sfx.play(String(e.sound), e.at)
			"swap":
				var to: Vector3 = e.at
				aim_point += Vector3(to.x - player.pos.x, 0, to.z - player.pos.z)
				player.pos = to
				was = to
				cam.snap(player.pos)
			"landed":
				player.locked = false
				player.walked = false
				player.riding = false
				player.pos = Vector3(player.pos.x, 0.0, player.pos.z)
	climb.events.clear()
	if climb.busy():
		var p := climb.pose()
		player.pos = p
		player.vel = Vector3.ZERO
		player.step = Vector2(p.x - was.x, p.z - was.z)
		var hd := climb.heading()
		if hd != Vector2.ZERO:
			player.facing = lerp_angle(player.facing, atan2(hd.x, hd.y), 1.0 - exp(-dt * 14.0))
	hud.dark = maxf(hud.dark, climb.dark())


func _mode_offer() -> Dictionary:
	if view.is_open():
		return { "prompt": view.prompt, "hold": true }
	if dials_open:
		return { "prompt": "A D   CHOOSE A DIAL      W S   TURN IT      E   TRY THE HANDLE      ESC   STEP BACK", "hold": true }
	if keys_open:
		return { "prompt": "1 - 6   PLAY      E   STEP BACK", "hold": true }
	return {}


func _wall_offer() -> Dictionary:
	var g := quests.wall_near(player.pos) if quests else {}
	if g.is_empty():
		return {}
	var o := { "prompt": "", "hold": true, "use": quests.hit_wall.bind(g, player.pos) }
	if quests.has_tool:
		o.hammer = Gates.mid(g)
	return o


func _shrine_offer() -> Dictionary:
	if not shrine:
		return {}
	shrine.round = horde.round
	return shrine.near(player.pos, player.buffs)


func _odditron_offer() -> Dictionary:
	return odditron.near(player.pos, player.weapon, player.held()) if odditron else {}


func _bench_offer() -> Dictionary:
	if not (workbench and workbench.near(player.pos)):
		return {}
	if workbench.open:
		return { "prompt": "CLICK OR 1 - %d   UPGRADE      E   CLOSE" % Workbench.keys(player.weapon).size(), "hold": true }
	if Workbench.keys(player.weapon).is_empty():
		return { "prompt": "USE THE WORKBENCH", "use": func() -> void: sfx.play(BENCH_REFUSED_CUE, workbench.at()) }
	return { "prompt": "USE THE WORKBENCH", "use": func() -> void: workbench.open = true }


func _fletcher_offer() -> Dictionary:
	if not (fletcher and fletcher.near(player.pos)):
		return {}
	var o := { "prompt": "CRAFT ARROWS   %d" % Fletcher.COST, "ok": false }
	if player.ammo < int(player.bow.quiver):
		o.ok = combat.points >= Fletcher.COST
		o.use = _craft_arrows
	return o


func _craft_arrows() -> void:
	var made := Fletcher.craft(player, combat.points)
	if String(made.error) != "":
		hud.popup(String(made.error), false, Hud.REFUSED)
		return
	combat.points -= int(made.spent)
	sfx.play("upgrade", player.pos)
	hud.popup("+%d ARROWS" % int(made.made), false, Color("#ffd36b"))


func _gate_offer() -> Dictionary:
	var g := gates.near(player.pos)
	if g.is_empty() or Gates.locked(g):
		return {}
	return { "prompt": String(g.name).to_upper(), "cost": int(g.cost), "use": gates.open.bind(g) }


func _gate_opened(g: Dictionary) -> void:
	slice.occlusion.rebuild_sight()
	if String(g.get("building", "")) != "":
		slice.occlusion.opened[g.building] = true
	var c: Dictionary = g.collider
	var mid := Gates.mid(g, 0.8)
	var by_it := EraWorld.rect_of(c).grow(1.2)
	_give_back_arrows(func(rec: Dictionary) -> bool: return by_it.has_point(Vector2(rec.at.x, rec.at.z)))
	fx.burst(mid, 70, { "colors": "dirt", "speed": 6.0, "up": 3.0, "size": [0.1, 0.3], "life": [0.6, 1.4], "grav": 8.0, "drag": 2.0, "spread": 1.4 })
	_kick(0.5)


func _give_back_arrows(which: Callable) -> void:
	for rec: Dictionary in arrows.stuck.filter(which):
		arrows.consume(rec.node)
		if rec.recoverable:
			player.ammo = mini(player.ammo + 1, int(player.bow.quiver))


func _gate_closed(g: Dictionary) -> void:
	slice.occlusion.rebuild_sight()
	slice.occlusion.opened.erase(String(g.get("building", "")))


func _unhandled_input(e: InputEvent) -> void:
	if scripted:
		return
	if e is InputEventMouseButton and e.pressed:
		if shrine and shrine.use_t >= 0.0:
			if e.button_index == MOUSE_BUTTON_LEFT:
				shrine.choose(hud.card_at(e.position))
			return
		if dials_open:
			if e.button_index == MOUSE_BUTTON_LEFT:
				var d := hud.safe_dial_at(e.position)
				if d >= 0:
					study.sel = d
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
				study.dial(study.sel, 1)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				study.dial(study.sel, -1)
			return
		if view.is_open():
			return
		if keys_open and e.button_index == MOUSE_BUTTON_LEFT:
			var k := hud.key_at(e.position)
			if k >= 0:
				odditron.play(k)
				return
		if workbench and workbench.open:
			var i := hud.bench_row_at(e.position) if e.button_index == MOUSE_BUTTON_LEFT else -1
			if i >= 0:
				_bench_upgrade(Workbench.keys(player.weapon)[i])
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			fire_pressed = true
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and wheel_t <= 0.0:
			wheel_t = 0.18
			player.select((player.slot + 1) % player.slots.size())
	elif e is InputEventKey and e.pressed and dials_open:
		match e.keycode:
			KEY_A, KEY_LEFT:
				if not e.echo:
					study.sel = posmod(study.sel - 1, 3)
			KEY_D, KEY_RIGHT:
				if not e.echo:
					study.sel = posmod(study.sel + 1, 3)
			KEY_W, KEY_UP:
				study.dial(study.sel, 1)
			KEY_S, KEY_DOWN:
				study.dial(study.sel, -1)
			KEY_E, KEY_ENTER, KEY_KP_ENTER:
				if not e.echo:
					study.try_open()
			KEY_ESCAPE:
				dials_open = false
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and view.is_open():
		view.key(e.keycode)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		if shrine and shrine.use_t >= 0.0:
			var c: int = [KEY_1, KEY_2].find(e.keycode)
			if c >= 0:
				shrine.choose(c)
				return
			if e.keycode in [KEY_E, KEY_Q, KEY_N]:
				return
		if keys_open:
			var n: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6].find(e.keycode)
			if n >= 0:
				odditron.play(n)
				return
			if e.keycode == KEY_ESCAPE or e.keycode == KEY_E:
				keys_open = false
				return
		if workbench and workbench.open:
			var k: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5].find(e.keycode)
			if k >= 0:
				if k < Workbench.keys(player.weapon).size():
					_bench_upgrade(Workbench.keys(player.weapon)[k])
				return
			if e.keycode == KEY_ESCAPE or e.keycode == KEY_E:
				workbench.open = false
				return
		match e.keycode:
			KEY_QUOTELEFT:
				_show_debug(not debug.visible)
			KEY_ESCAPE:
				if debug.visible:
					_show_debug(false)
				elif pause_menu:
					pause_menu.show_menu()
					get_viewport().set_input_as_handled()
			KEY_1:
				player.select(0)
			KEY_2:
				player.select(1)
			KEY_Q:
				player.select(player.last_slot)
			KEY_N:
				if player.alive:
					horde.call_next()
			KEY_X:
				_set_perk(not Bow.has_perk(player.bow, "powder"), "powder")
			KEY_I:
				_set_unlimited(not player.infinite_ammo)
			KEY_E:
				if not e.echo:
					_press_e()
			KEY_F:
				var q := _shrine_offer() if player.alive else {}
				if q.has("alt"):
					(q.alt.use as Callable).call()
				else:
					_kindle()
			KEY_R:
				if not player.alive:
					get_tree().reload_current_scene()


func spawn_zombie(variant: String, at: Vector3, base_hp: float, rising := true) -> Zombie:
	return horde.spawn_at(variant, at, base_hp, rising, player.pos)


func hurt_player(dmg: float, src: Zombie) -> void:
	if not player.alive or player.downed > 0.0 or player.riding or (feast and feast.on()):
		return
	var died := player.hurt(dmg, src.pos)
	if player.downed > 0.0:
		slow_t = maxf(slow_t, 0.5)
		hud.flash()
		_kick(0.6)
		fx.flash(player.pos + Vector3(0, 1, 0), Color("#f2e6c0"), 6.0, 0.8, 8.0)
		if shrine:
			shrine.cancel()
		if odditron:
			odditron.cancel()
		player.locked = false
		return
	if not died and player.buffs.has("wrath") and _wrath_t <= 0.0:
		_wrath()
	var away := Vector3(player.pos.x - src.pos.x, 0, player.pos.z - src.pos.z).normalized()
	gore.burst(player.pos + Vector3(0, 1.3, 0), away, 22, 4.0, "player")
	_kick(0.45)
	hud.flash()
	if died:
		gore.burst(player.pos + Vector3(0, 1.2, 0), away, 90, 7.0, "player")
		slow_t = maxf(slow_t, 1.2)
		var s := combat.stats
		var rounds := horde.round - (1 if horde.state == "active" else 0)
		hud.dead_stats = "survived %d wave%s · %d kills · %d headshots · %d points earned" % [
			rounds, "" if rounds == 1 else "s", s.kills, s.heads, s.earned]
		if shrine:
			shrine.cancel()
		if odditron:
			odditron.cancel()
		player.locked = false


func _wrath() -> void:
	_wrath_t = Buffs.WRATH_EVERY
	_gravity_wave(Buffs.WRATH_R, 1.0)


func _gravity_wave(r: float, power: float) -> void:
	var c := player.pos
	gwave.burst(c, r)
	for item: Variant in zombies:
		var z: Zombie = item as Zombie if is_instance_valid(item) else null
		if z == null or not z.alive or z.rise > 0.0:
			continue
		var d := Vector3(z.pos.x - c.x, 0, z.pos.z - c.z)
		if d.length() > r:
			continue
		var away := d.normalized() if d.length() > 0.05 else Vector3(sin(player.facing), 0, cos(player.facing))
		var k := 1.0 - 0.5 * d.length() / r
		var heavy := pow(z.body_scale, 1.5)
		var v := away * (7.0 + 5.0 * k) * power / heavy + Vector3.UP * (5.0 + 3.5 * k) * power / heavy
		if not z.launch(v, randf_range(4.0, 9.0)):
			z.hurt(away, 1.2)
			effects.stun(z, Buffs.WRATH_STUN)
	var dirt := fx.palette("dirt")
	var dark := fx.palette("void")
	for k in 56:
		var a := TAU * k / 56.0 + randf() * 0.1
		var dir := Vector3(cos(a), 0, sin(a))
		fx.spawn(c + dir * 0.7 + Vector3(0, 0.1, 0), dir * randf_range(7.0, 11.0) + Vector3(0, randf_range(0.5, 2.5), 0),
			randf_range(0.08, 0.2), randf_range(0.5, 1.0), dirt[k % dirt.size()], 6.0, 2.2)
		fx.spawn(c + dir * 0.4 + Vector3(0, randf_range(0.3, 1.6), 0), dir * randf_range(4.0, 8.0) + Vector3(0, randf_range(-0.5, 1.5), 0),
			randf_range(0.04, 0.1), randf_range(0.3, 0.7), dark[k % dark.size()], 0.0, 1.5)
	fx.flash(c + Vector3(0, 1.0, 0), GravityWave.VOID, 7.0, 0.5, 11.0)
	sfx.play("second_rising", c)
	_kick(0.5)


func _risen() -> void:
	_gravity_wave(Buffs.RISE_R, 1.2)
	hud.popup("SECOND RISING", false, Color(String(Buffs.LIST.rising.color)))
	fx.flash(player.pos + Vector3(0, 1.0, 0), Color("#f2e6c0"), 6.0, 0.7, 10.0)


func _input_state() -> Dictionary:
	if scripted:
		var d := script_input.duplicate()
		d.aim_point = aim_point
		d.fire_pressed = fire_pressed or bool(d.get("fire_pressed", false))
		script_input.erase("fire_pressed")
		return d
	var on_panel := debug.has_point(get_viewport().get_mouse_position()) or (workbench != null and workbench.open) or (shrine != null and shrine.use_t >= 0.0) \
		or view.is_open() or dials_open
	var k := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var move := Vector2.ZERO
	if view.is_open() or dials_open:
		k = Vector2.ZERO
	if k.length() > 0.0:
		k = k.normalized()
		var right := cam.global_transform.basis.x
		var fwd := -cam.global_transform.basis.z
		right.y = 0.0
		fwd.y = 0.0
		var m := right.normalized() * k.x - fwd.normalized() * k.y
		move = Vector2(m.x, m.z).normalized()
	return {
		"move": move,
		"sprint": Input.is_key_pressed(KEY_SHIFT),
		"fire_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not on_panel,
		"fire_pressed": fire_pressed,
		"aim_down": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not on_panel,
		"aim_point": aim_point,
	}


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if slow_t > 0.0:
		slow_t = maxf(0.0, slow_t - dt)
		time_scale = 0.2
	else:
		time_scale = minf(1.0, time_scale + dt * 3.0)
	dt *= time_scale
	wheel_t -= dt
	var mouse := get_viewport().get_mouse_position()
	if scripted:
		mouse = cam.unproject_position(script_target) if script_target.y > 0.01 else _over(script_target)
	var at_shrine := shrine != null and shrine.use_t >= 0.0
	if not (workbench and workbench.open) and not at_shrine and not view.is_open() and not dials_open:
		aim_point = _aim(mouse)
	var want_cursor := debug.visible or (workbench != null and workbench.open) or at_shrine or dials_open
	var mode := Input.MOUSE_MODE_VISIBLE if want_cursor else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mode and not scripted:
		Input.mouse_mode = mode
	var t0 := Time.get_ticks_usec()
	var input := _input_state()
	if lantern and lantern.no_sprint():
		input.sprint = false
	fire_pressed = false
	if drowned_light and drowned_light.state == "kindling":
		input.fire_down = false
		input.fire_pressed = false
	player.carry_lantern(lantern != null and lantern.with_him())
	var shot := player.update(dt, input, slice.grid)
	if player.events.has("risen"):
		_risen()
	_wrath_t = maxf(0.0, _wrath_t - dt)
	_tithe()
	if player.swing_t >= 0.0 and not _swinging:
		sfx.play(String(player.melee.swing_cue), player.pos)
	_swinging = player.swing_t >= 0.0
	if shot.has("strike"):
		if combat.melee_strike(player, zombies, slice.grid) > 0:
			_kick(0.28)
		if shrine and shrine.strike(player.pos, player.facing):
			_kick(0.15)
	elif not shot.is_empty():
		var origin := rig.bow_tip()
		var dir := Player.lead(origin, aim_point, player.aim_yaw(), shot.speed, shot.range)
		if aim_on_zombie and Vector2(aim_point.x - player.pos.x, aim_point.z - player.pos.z).length() < POINT_BLANK:
			origin = Vector3(player.pos.x, origin.y, player.pos.z)
			dir = (aim_point - origin).normalized()
		if shot.get("wave", false):
			waves.volley(origin, (aim_point - origin), shot)
			sfx.play("graviton", origin)
		else:
			sfx.shoot(origin, arrows.volley(origin, dir, shot, _aim_arrow.bind(origin, shot), aim_point, aim_part))
		if shot.get("overload", false):
			fx.flash(origin, Color("#fff0a0"), 6.0, 0.25, 9.0)
			fx.burst(origin, 22, { "colors": "spark", "speed": 5.0, "up": 1.0, "size": [0.03, 0.07], "life": [0.15, 0.4], "grav": 6.0 })
			sfx.play("overload_shot", origin)
			_kick(0.12)
		rig.release()
	var t1 := _lap("hunter", t0)
	_update_zombies(dt)
	voices.update(dt, zombies)
	_barks_frame(dt)
	dialogue.update(dt)
	hud.subtitle = dialogue.sub
	hud.subtitle_who = dialogue.who
	t1 = _lap("zombies", t1)
	if shrine:
		_shrine_events()
	if odditron:
		_odditron_frame(dt)
	if lift:
		_lift_frame(dt)
	if cellar:
		_cellar_frame(dt)
	if upstairs:
		_upstairs_frame(dt, upstairs)
	if loft:
		_upstairs_frame(dt, loft)
	if study:
		_study_frame(dt)
	view.watch(player.alive, player.hp)
	if view.is_open():
		player.vel = Vector3.ZERO
	hud.view = view
	_off_map_shown()
	_hammer_frame(dt)
	if crafting:
		_crafting_frame(dt)
	if machete:
		_machete_frame(dt)
	if offerings:
		for e: Dictionary in offerings.events:
			_cue(e)
		offerings.events.clear()
	if monk_lock:
		_monk_lock_frame(dt)
	if lab:
		_lab_frame(dt)
	if mill:
		_mill_frame(dt)
	if quests:
		_quests_frame()
	if lantern:
		_lantern_frame(dt)
	weather.night_vision = move_toward(weather.night_vision, 1.0 if player.buffs.has("lucy") else 0.0, dt * 0.8)
	rig.pose(dt, player)
	rig.penitent_frame(dt)
	blade_trail.update(dt, rig.cutting_edge(), WeaponLooks.trail(player.melee))
	var ph := rig.penitent_head()
	if ph != Vector3.INF and randf() < dt * 7.0:
		fx.spawn(ph + Vector3(0, 0.1, 0), Vector3(randf_range(-0.2, 0.2), 0.6, randf_range(-0.2, 0.2)), randf_range(0.05, 0.1), randf_range(0.8, 1.4),
			Color("#5a6a78") if randf() < 0.7 else WeaponLooks.spark(player.melee), -0.3, 1.0, 0.25)
	if lab and lab.state in ["told", "fight"]:
		for a: Dictionary in arrows.flying:
			var p0: Vector3 = a.pos
			if lab.shot(p0, p0 + (a.vel as Vector3) * dt * 1.5):
				a.vel = (a.vel as Vector3) * 0.1
	if mill and not mill.log_out:
		for a: Dictionary in arrows.flying:
			var p0: Vector3 = a.pos
			if mill.shot(p0, p0 + (a.vel as Vector3) * dt * 1.5):
				a.vel = (a.vel as Vector3) * 0.15
				break
	if machete and machete.hanging():
		for a: Dictionary in arrows.flying:
			var p0: Vector3 = a.pos
			if machete.shot(p0, p0 + (a.vel as Vector3) * dt * 1.5):
				a.vel = (a.vel as Vector3) * 0.5
				break
	sfx.arrow_events(arrows.update(dt, slice.grid))
	waves.update(dt)
	for item: Variant in horde.zombies:
		if is_instance_valid(item) and not (item as Zombie).armor_fell.is_empty():
			for f: Dictionary in (item as Zombie).armor_fell:
				sfx.play("armor_fall", f.at)
			(item as Zombie).armor_fell.clear()
	sfx.listen(player.pos)
	if player.alive:
		for _k in rig.stepped:
			sfx.step(player.pos, player.sprinting, slice.floor_surface)
			if slice.floor_surface(player.pos) == "puddle":
				_drops(player.pos, 4)
	arrows.update_pickup(dt, player)
	bombs.update(dt)
	effects.update(dt)
	_drain_combat()
	t1 = _lap("arrows", t1)
	gore.update(dt)
	fx.update(dt)
	t1 = _lap("gore+fx", t1)
	cam.follow(dt, player.pos, aim_point, 0.0)
	_update_sight(dt)
	if slice.lake:
		slice.lake.sfx = sfx
		slice.lake.night = daylight.t < 0.5
	if not _nav_strips.is_empty():
		horde.nav.rebuild_rect(_nav_strips.pop_back())
	slice.update(dt, player.pos)
	if not climb or not climb.busy():
		_put_out_of_the_lab()
		_clear_of_what_came_back()
	daylight.update(dt)
	for e: Dictionary in daylight.events:
		if e.kind == "nightfall":
			hud.popup("NIGHT FALLS", false, Color("#9fb4ff"))
		else:
			hud.popup("DAYBREAK", false, Hud.GOLD)
	daylight.events.clear()
	weather.update(dt, player.pos, cam.target)
	slice.set_view_globals(cam, player.pos + Vector3(0, 1.1, 0), aim_point, cam.target)
	Grey.trail(player.pos, dt)
	t1 = _lap("walls", t1)
	hud.points = combat.points
	hud.wave = horde.round
	hud.buffs = player.buffs
	hud.buff_cool = { "wrath": 1.0 - _wrath_t / Buffs.WRATH_EVERY }
	hud.inventory = _inventory()
	hud.cards = shrine.cards() if shrine and shrine.use_t >= 0.0 else []
	hud.cards_choosing = shrine != null and shrine.choosing()
	hud.meter = odditron.charge if odditron and odditron.state == "charging" and odditron.charge > 0.0 else -1.0
	if odditron:
		hud.roll = odditron.showing()
	if not hud.roll.is_empty() and hud.roll.settled:
		hud.roll.name = String(player.bow.get("title", "")) if odditron == null or odditron.weapon == "bow" else ""
	var through := 1.0 - float(horde.left()) / maxf(1.0, float(Horde.round_count(horde.round)))
	hud.dial = Daylight.wheel(horde.round, horde.state == "active", through)
	hud.sky_t = daylight.t
	hud.phase = daylight.phase()
	if feast and feast.on():
		hud.wave_sub = ""
	elif horde.hold:
		hud.wave_sub = "WAVES HELD"
	elif horde.state == "break" and horde.timer > 1e6:
		hud.wave_sub = ""
	elif horde.state == "break":
		hud.wave_sub = "%s IN %d · N TO CALL IT" % ["NEXT WAVE" if horde.round > 0 else "FIRST WAVE", ceili(horde.timer)]
	else:
		hud.wave_sub = "%d LEFT" % horde.left()
	hud.slots = player.slots.map(func(id: String) -> String: return String(player.melee.name) if id == String(player.melee.id) else id.to_upper())
	hud.slot = player.slot
	hud.lantern = "" if not player.lantern_in_set else ("lit" if lantern.lit() else "dark")
	hud.power = _power_chip()
	hud.melee_hot = player.reaches(zombies)
	if gates:
		var at_bench := workbench != null and player.alive and workbench.near(player.pos)
		if workbench and workbench.open and not (at_bench and Workbench.keys(player.weapon).size() > 0):
			workbench.open = false
		hud.bench = _bench_panel() if workbench and workbench.open else {}
		var o := _offer()
		hud.prompt = _offer_text(o)
		hud.prompt_ok = o.is_empty() or _offer_ok(o)
	if whereabouts and player.alive:
		var place := whereabouts.update(dt, player.pos.x, player.pos.z)
		if place != "":
			hud.popup(place, false, Hud.GOLD)
	hud.update(dt, player, cam, aim_point, mouse)
	_lap("hud", t1)
	_perf_frame(delta)


func _shrine_events() -> void:
	shrine.look.hunter = player.pos
	shrine.look.resting = shrine.state == "awake" and shrine.bought_round == horde.round
	if shrine.look.shed_cell and slice.occlusion:
		shrine.look.shed_known = slice.occlusion.knows_at(shrine.look.shed_cell.global_position)
	if player.alive:
		shrine.notice(player.pos)
	for e: Dictionary in shrine.events:
		_cue(e)
		barks.heard("shrine", e)
		match String(e.kind):
			"use":
				player.locked = true
				var d: Vector3 = shrine.data.shrine.dial
				player.facing = atan2(d.x - player.pos.x, d.z - player.pos.z)
				aim_point = Vector3(d.x, AIM_HEIGHT, d.z)
			"chosen":
				Buffs.grant(player, String(e.id))
				if shrine.look:
					shrine.look.set_taint(Buffs.taint(player))
				debug.refresh()
			"done":
				player.locked = false
			"vines_cut":
				fx.burst(e.at, 30, { "colors": "leaf", "speed": 3.0, "up": 1.5, "size": [0.05, 0.12], "life": [0.6, 1.4], "grav": 4.0, "drag": 2.5 })
			"vines":
				fx.burst(e.at, 140, { "colors": "leaf", "speed": 4.0, "up": 2.0, "size": [0.06, 0.16], "life": [0.8, 1.8],
					"grav": 4.0, "drag": 2.5, "spread": 1.2 })
	shrine.events.clear()


func _lift_frame(dt: float) -> void:
	_gaoler_frame(dt)
	lift.update(dt)
	for e: Dictionary in lift.events:
		_cue(e)
		barks.heard("lift", e)
		match String(e.kind):
			"start":
				if lift.level == "up":
					barks.once("lift_first_ride", 0.8)
				var s := lift.spot(lift.level)
				var h := float(lift.data.half) - 0.45
				_ride_off = Vector3(clampf(player.pos.x - s.x, -h, h), 0, clampf(player.pos.z - s.z, -h, h))
				player.riding = true
				player.locked = true
				player.vel = Vector3.ZERO
			"landed":
				player.riding = false
				player.locked = false
				player.pos.y = 0.0
				cam.lift_y = 0.0
				if String(e.level) == "down":
					barks.landed_below(player.pos)
	lift.events.clear()
	if lift.riding():
		var p := lift.at() + _ride_off
		var jump := Vector3(p.x - player.pos.x, 0, p.z - player.pos.z)
		if jump.length() > 20.0:
			cam.target += jump
			aim_point += jump
		player.pos = p
		player.vel = Vector3.ZERO
		cam.lift_y = p.y
		_chain_t -= dt
		if _chain_t <= 0.0:
			_chain_t = 0.22
			sfx.play("lift_chain", p + Vector3(0, 2.0, 0))
	var c := Vector2(lift.cut(), lift.floor_cut())
	if c != _cut_set:
		_cut_set = c
		RenderingServer.global_shader_parameter_set("bh_cut_y", c.x)
		RenderingServer.global_shader_parameter_set("bh_floor_y", c.y)
	weather.under = lift.under()
	slice.fires.dims[String(lift.data.down)] = lift.reveal()
	if slice.lake:
		slice.lake.visible = lift.under() < 0.01
	if slice.occlusion:
		for id: String in lift.data.parts:
			lift_look.known[id] = slice.occlusion.knows_at(lift.data.parts[id].at)
	lift_look.update(dt)


func _cellar_frame(dt: float) -> void:
	cellar.powered = mill != null and mill.powered()
	var down_here := _underground(player.pos)
	if not cellar.busy():
		cellar.below = down_here
		if player.alive and not player.locked:
			var to := cellar.walk_in(player.pos, Vector2(player.vel.x, player.vel.z))
			if to != "":
				cellar.go(to, player.pos)
	var was := player.pos
	cellar.update(dt)
	slice.fires.dims[Cellar.PIPE] = cellar.glow
	for e: Dictionary in cellar.events:
		match String(e.kind):
			"start":
				player.locked = true
				player.walked = true
				player.vel = Vector3.ZERO
			"swap":
				var to: Vector3 = e.at
				var jump := Vector3(to.x - player.pos.x, 0, to.z - player.pos.z)
				player.pos = to
				was = to
				player.vel = Vector3.ZERO
				aim_point += jump
				cam.snap(player.pos)
			"landed":
				player.locked = false
				player.walked = false
				player.pos.y = 0.0
	cellar.events.clear()
	if cellar.busy():
		var p := cellar.pose()
		player.pos = p
		player.step = Vector2(p.x - was.x, p.z - was.z)
		var hd := cellar.heading()
		if hd != Vector2.ZERO:
			player.facing = lerp_angle(player.facing, atan2(hd.x, hd.y), 1.0 - exp(-dt * 14.0))
	hud.dark = cellar.dark()
	if cellar.busy():
		weather.under = cellar.under()
	elif not (lift and lift.riding()):
		weather.under = 1.0 if down_here else 0.0
	if slice.lake:
		slice.lake.visible = weather.under < 0.01


func _upstairs_frame(dt: float, u: Upstairs) -> void:
	if not u.busy():
		u.up = builder.layout.area_at(player.pos.x, player.pos.z) == String(u.data.get("in", ""))
		var shut := u == loft and study != null and not study.stair_open()
		if player.alive and not player.locked and not (cellar and cellar.busy()) and not shut:
			var to := u.walk_in(player.pos, Vector2(player.vel.x, player.vel.z))
			if to != "":
				u.go(to, player.pos)
	var was := player.pos
	u.update(dt)
	for e: Dictionary in u.events:
		match String(e.kind):
			"start":
				player.locked = true
				player.walked = true
				player.vel = Vector3.ZERO
			"swap":
				var to: Vector3 = e.at
				aim_point += Vector3(to.x - player.pos.x, 0, to.z - player.pos.z)
				player.pos = to
				was = to
				player.vel = Vector3.ZERO
				cam.snap(player.pos)
				if String(e.to) == "up" and u != loft:
					_raise_smith()
			"landed":
				player.locked = false
				player.walked = false
				player.pos.y = 0.0
	u.events.clear()
	if u.busy():
		var p := u.pose()
		player.pos = p
		player.step = Vector2(p.x - was.x, p.z - was.z)
		var hd := u.heading()
		if hd != Vector2.ZERO:
			player.facing = lerp_angle(player.facing, atan2(hd.x, hd.y), 1.0 - exp(-dt * 14.0))
	hud.dark = maxf(hud.dark, u.dark())
	var here := builder.layout.area_at(player.pos.x, player.pos.z)
	for z: Zombie in horde.zombies:
		if z.resident != "":
			z.dormant = here != z.resident


func _off_map_shown() -> void:
	if builder == null or slice == null:
		return
	var up := false
	if study and builder.layout.buildings.has("A"):
		up = builder.layout.area_at(player.pos.x, player.pos.z) == "A" or (loft != null and loft.busy())
		slice.show_area("A", up)
		study.rooms_visible(up)
	var way := builder.layout.area_at(player.pos.x, player.pos.z) == "R"
	if builder.layout.buildings.has("R"):
		slice.show_area("R", way)
		if lantern_look:
			lantern_look.below = way
	var attic := builder.layout.area_at(player.pos.x, player.pos.z) == "T"
	if builder.layout.buildings.has("T"):
		slice.show_area("T", attic)
	var away := up or way or attic
	for k: String in ["U", "D"]:
		if builder.layout.buildings.has(k):
			slice.show_area(k, not away)
	if builder.layout.buildings.has("P"):
		var broken := quests != null and quests.bricks.any(func(g: Dictionary) -> bool: return bool(g.open))
		slice.show_area("P", broken and not away)
	if lab and builder.layout.buildings.has("X"):
		var era := slice.era
		slice.occlusion.stand_aside("X", era.cave_open)
		slice.show_area(CaveDress.GROUP, era.cave_open)
		slice.fires.dims[CaveDress.GROUP] = CaveDress.lit_for(EraWorld.gap_to(era.cave, Vector2(player.pos.x, player.pos.z)))
		slice.show_area("X", lab.state != "sealed" and not away and not (era.cave_open and era.lit and era.cave_whole()))


func _study_frame(dt: float) -> void:
	study.has_keys = lab != null and lab.items.get("ring", "") == Items.CARRIED
	study.update(dt)
	for e: Dictionary in study.events:
		_cue(e)
		match String(e.kind):
			"grille":
				if lab:
					lab.items.ring = "given"
			"chart":
				view.open({ "draw": LakeChart.draw, "plan": study.plan, "prompt": "E   PUT THE CHART DOWN" }, player.hp)
			"dials":
				dials_open = true
				_study_hp = player.hp
			"opened":
				dials_open = false
				if lab:
					lab.reveal("key")
	study.events.clear()
	if dials_open and (not player.alive or player.hp < _study_hp - 0.01):
		dials_open = false
	if dials_open:
		_study_hp = maxf(_study_hp, player.hp)
		player.vel = Vector3.ZERO
	hud.safe = { "dials": study.dials.duplicate(), "sel": study.sel } if dials_open else {}


var _smith_raised := false


func _raise_smith() -> void:
	var sd: Dictionary = builder.quest.get("smith", {})
	if _smith_raised or sd.is_empty():
		return
	_smith_raised = true
	var z := horde.spawn_at("brute", sd.at, Horde.wave_hp(maxi(horde.round, 3)) * 3.0, false, sd.face)
	z.resident = String(sd.in)
	Smith.dress(z)


const HAMMER_T := 1.35
const HAMMER_HIT := 0.74
var _hammer_blow := Callable()
var _hammer_at := Vector3.ZERO


func _swing_hammer(at: Vector3, blow: Callable) -> void:
	player.hammer_t = 0.0
	player.locked = true
	player.vel = Vector3.ZERO
	_hammer_at = at
	_hammer_blow = blow


func _hammer_frame(dt: float) -> void:
	if player.hammer_t < 0.0:
		return
	var t0 := player.hammer_t
	player.hammer_t += dt
	player.step = Vector2.ZERO
	var to := Vector2(_hammer_at.x - player.pos.x, _hammer_at.z - player.pos.z)
	if to.length() > 0.05:
		player.facing = lerp_angle(player.facing, atan2(to.x, to.y), 1.0 - exp(-dt * 10.0))
	if t0 < HAMMER_HIT - 0.16 and player.hammer_t >= HAMMER_HIT - 0.16:
		sfx.play("machete_swing", player.pos, -2.0)
	if t0 < HAMMER_HIT and player.hammer_t >= HAMMER_HIT and _hammer_blow.is_valid():
		_hammer_blow.call()
		_hammer_blow = Callable()
		_kick(0.15)
	if player.hammer_t >= HAMMER_T:
		player.hammer_t = -1.0
		player.locked = false


func _underground(p: Vector3) -> bool:
	var a := builder.layout.area_at(p.x, p.z)
	return a != "" and bool((builder.layout.buildings.get(a, {}) as Dictionary).get("under", false))


func _bell_near() -> Dictionary:
	if hand_bell == null or crafting == null:
		return {}
	return hand_bell.near(player.pos, crafting.parts.get("bell", "") == Items.CARRIED, horde.round)


func _gaoler_frame(dt: float) -> void:
	horde.gaoler_wanted = lift.held()
	if hand_bell:
		for e: Dictionary in hand_bell.events:
			_cue(e)
			match String(e.kind):
				"hung":
					crafting.parts["bell"] = "used"
				"rung":
					if lift.held():
						horde.gaoler_called = true
						get_tree().create_timer(1.4).timeout.connect(func() -> void:
							sfx.play("keys_jangle", player.pos + Vector3(14, 1, -10), -6.0)
							barks.once("gaoler_bell", 1.1))
		hand_bell.events.clear()
	var g := horde.gaoler
	if g == null or not is_instance_valid(g):
		return
	if g.alive:
		if g.rise <= 0.0 and slice.grid.is_clear(g.pos.x, g.pos.z, 0.3):
			_gaoler_at = g.pos
		_jangle_t -= dt
		if _jangle_t <= 0.0 and g.rise <= 0.0 and g.fade_t < 0.0 and g.patrol_wait <= 0.0:
			_jangle_t = randf_range(0.25, 0.6) if randf() < Gaoler.JANGLE_AGAIN else randf_range(Gaoler.JANGLE_EVERY[0], Gaoler.JANGLE_EVERY[1])
			sfx.play("keys_jangle", g.pos + Vector3(0, 0.9, 0))


func _cog_spot(at: Vector3) -> Vector3:
	if slice.grid.is_clear(at.x, at.z, 0.3):
		return at
	for ring in range(1, 7):
		for k in 12:
			var a := TAU * k / 12.0
			var p := at + Vector3(cos(a), 0, sin(a)) * ring * 0.4
			if slice.grid.is_clear(p.x, p.z, 0.3):
				return p
	return _gaoler_at if _gaoler_at != Vector3.INF else at


func _barks_frame(dt: float) -> void:
	var night := horde.state == "active" and Horde.lake_round(horde.round)
	var k := int(combat.stats.kills)
	if k > _kills_seen:
		_kills_seen = k
		if night and barks.said.has("night_first") and not barks.said.has("night_first_kill"):
			barks.once("night_first_kill", 0.4)
		else:
			barks.killed(night)
	if night and barks.said.has("night_first") and not barks.said.has("glowing_first") and dialogue.line == "":
		for z: Zombie in zombies:
			if z.alive and z.rise <= 0.0 and z.pos.distance_to(player.pos) < 12.0:
				barks.once("glowing_first")
				break
	if lift and lift.level == "down" and not lift.riding():
		barks.below(player.pos, player.lantern)
	barks.update(dt)


func _crafting_frame(dt: float) -> void:
	for e: Dictionary in crafting.events:
		_cue(e)
		barks.heard("crafting", e)
		match String(e.kind):
			"built":
				if String(e.id) == "lantern":
					player.lantern = true
				elif String(e.id) == "machete":
					_machete_made()
	crafting.events.clear()
	if slice.occlusion:
		for id: String in crafting.data.parts:
			crafting.known[id] = slice.occlusion.knows_at(crafting.data.parts[id].at)
	crafting.update(dt)
	rig.set_lantern(player.lantern and player.alive)
	if rig.lantern:
		_flame_t += dt
		var l := rig.lantern.get_node_or_null("Light") as OmniLight3D
		if l:
			l.light_energy = Crafting.LIGHT * Crafting.flicker(_flame_t)


func _machete_frame(dt: float) -> void:
	var held := player.alive and machete.near(player.pos).has("hold") and not scripted and Input.is_key_pressed(KEY_E)
	machete.hood_drawn = player.pos.z > float(machete.data.smithy[1])
	machete.update(dt, held)
	if held:
		var h: Vector3 = machete.data.hinge
		player.facing = atan2(h.x - player.pos.x, h.z - player.pos.z)
	for e: Dictionary in machete.events:
		_cue(e)
		barks.heard("machete", e)
	machete.events.clear()


func _machete_made() -> void:
	laid.lay(player.wield(Melee.create("machete")), machete.data.lay, float(machete.data.lay_yaw))
	player.select(Player.MELEE_SLOT)


func _debug_machete() -> void:
	if machete == null or machete.data.is_empty():
		return
	for id: String in Machete.PARTS:
		debug.action("Machete: the " + id, machete.give.bind([id]))
	debug.action("Machete: all parts", machete.give.bind(["pattern", "blade", "antler"]))


func _inventory() -> Array:
	var key := Color("#d8b25a")
	var out: Array = []
	if quests:
		if quests.has_key and not quests.opened:
			out.append({ "name": "SMITHY KEY", "color": key })
		if quests.has_tool and not (quests.cell.is_empty() or quests.cell.open):
			out.append({ "name": String(quests.tool.name), "color": Color("#8a8c92") })
	if mill and mill.has_key:
		out.append({ "name": "FLOODGATE KEY", "color": key })
	if lantern and lantern.rope == "carried":
		out.append({ "name": "ROPE", "color": Color("#c9a86a") })
	if lantern and lantern.with_him():
		out.append({ "name": "OLD LANTERN", "color": Color(LanternLook.VERDIGRIS) })
	if lantern and lantern.chest == "carried":
		out.append({ "name": "ALMS CHEST", "color": Color("#c9a86a") })
	if crafting:
		for id: String in Items.carried(crafting.parts):
			out.append({ "name": String(crafting.data.parts[id].name), "color": Color("#c9a86a") })
	if lift:
		for id: String in lift.carrying():
			out.append({ "name": String(lift.data.parts[id].name), "color": Color("#8a8c92") })
	if odditron and odditron.has_handle:
		out.append({ "name": "IRON HANDLE", "color": Color("#8a8c92") })
	if shrine and shrine.has_cell:
		out.append({ "name": "STRANGE OBJECT", "color": Hud.HOLY })
	if lab:
		for id: String in lab.carried():
			out.append({ "name": String(lab.data.items[id].name), "color": Color("#9fd8e8") })
	if offerings:
		for id: String in offerings.carried():
			out.append({ "name": String(offerings.data[id].name), "color": Color(String(Buffs.LIST[id].color)) if Buffs.LIST.has(id) else Hud.HOLY })
	return out


func _lab_frame(dt: float) -> void:
	lab.solved = monk_lock != null and monk_lock.solved
	lab.powered = mill != null and mill.powered()
	if monk_lock:
		monk_lock.opened = lab.state != "sealed"
	if lift_look and lift_look.door_seam:
		lift_look.door_seam.visible = lab.state == "sealed"
	if edmund == null and horde:
		var c: Vector3 = lab.data.cage
		var z := Edmund.make(horde, c, c + Vector3(1, 0, 1))
		edmund = Edmund.new().setup(z, lab)
		add_child(edmund)
		edmund.sfx = sfx
		edmund.fx = fx
		edmund.hurt_player = hurt_player
		edmund.knock = func(d: Vector3, k: float) -> void: player.vel += d * k
		edmund.shake = func(k: float) -> void: _kick(k)
		slice.era.add_thing(z, Era.PRESENT)
	if edmund == null:
		return
	var zv := is_instance_valid(edmund.z)
	var gone := lab.walled_off()
	var known := slice.occlusion == null or not gone and lab.state != "sealed" and slice.occlusion.knows_at(lab.data.font)
	lab.visible = known
	edmund.visible = known
	if zv and edmund.mode != "boss":
		edmund.z.visible = known
	if zv and not gone and edmund.mode in ["caged", "out", "turning"]:
		edmund.z.update(dt, { "player": player, "grid": slice.grid, "hurt_player": hurt_player, "others": [] })
	var feed := edmund.chest() if zv and edmund.mode in ["out", "turning", "boss"] else Vector3.INF
	if lab.cage_live and lab.state != "sealed" and not gone:
		for z: Zombie in horde.zombies.duplicate():
			if z.alive and lab.arc(z.pos):
				_hurt_through(z, z.hp, _off_the_cage(z.pos), BARS_FLING)
	lab.update(dt, player.pos, feed)
	for e: Dictionary in lab.events:
		_cue(e)
		match String(e.kind):
			"say":
				dialogue.play(String(e.line))
				_lab_lines.clear()
			"say_after":
				_lab_lines.append(String(e.line))
			"door":
				fx.burst(lab.data.door_at + Vector3(0, 1.5, 0), 30, { "colors": "smoke", "speed": 1.5, "up": 0.8, "size": [0.2, 0.5], "life": [1.0, 2.0], "grav": -0.2 })
			"took":
				if String(e.id) == "penitent":
					lab.items.penitent = "given"
					laid.lay(player.wield(Melee.create("penitent")), lab.data.items.penitent.at, Lab.PENITENT_YAW)
					sfx.play("upgrade", player.pos)
			"given":
				if edmund:
					edmund.drink()
			"trapped":
				if not slice.grid.is_clear(player.pos.x, player.pos.z, 0.3):
					var d: Vector3 = lab.data.door_at
					player.pos = Vector3(d.x - 1.6, 0, clampf(player.pos.z, d.z - 1.5, d.z + 1.5))
					player.vel = Vector3.ZERO
			"shocked":
				if zv:
					hurt_player(float(e.dmg), edmund.z)
				player.vel += _off_the_cage(player.pos) * BARS_KNOCK
			"freed":
				var c: Vector3 = lab.data.cage
				var f: Vector3 = lab.data.font
				edmund.release(c + (f - c).normalized() * 3.2)
				_lab_lines.clear()
			"pain":
				edmund.pain()
			"burn":
				if zv:
					hurt_player(float(e.dmg), edmund.z)
	lab.events.clear()
	for e: Dictionary in edmund.events:
		_cue(e)
		match String(e.kind):
			"say":
				dialogue.play(String(e.line))
			"taken":
				if edmund.mode == "out":
					edmund.turn(_edmund_hp())
					horde.hold = true
					music.boss()
			"goo":
				if zv and edmund.z.alive:
					_hurt_through(edmund.z, edmund.z.max_hp * float(e.k), Vector3.FORWARD, 0.6, { "quiet": true })
					_kick(0.4)
			"boss":
				lab.start_fight()
				horde.zombies.append(edmund.z)
	edmund.events.clear()
	var drinking := edmund.drink_t >= 0.0
	if dialogue.line == "" and not _lab_lines.is_empty() and not drinking and not gone:
		dialogue.play(String(_lab_lines.pop_front()))
	var rl := lab.ramble(dt, player.pos, dialogue.line == "" and _lab_lines.is_empty())
	if rl != "":
		dialogue.play(rl)
	if zv and edmund.mode == "boss" and edmund.z.alive:
		_shed_t -= dt
		if _shed_t <= 0.0:
			_shed_t = 0.5
			if arrows.shed(edmund.z, SHED_KEEP, slice.grid) > 0:
				sfx.play("hit_wood", edmund.z.pos)
	if edmund.mode == "boss" and not _edmund_over and (not zv or not edmund.z.alive):
		_edmund_over = true
		edmund.finish()
		lab.finish(edmund.last_pos)
		horde.hold = false
		music.boss_end()
		dialogue.play("edmund_death")
	hud.boss = { "name": "EDMUND, THE UNFEELING", "k": edmund.z.hp / edmund.z.max_hp, "fed": lab.fed() > 0 } \
		if edmund.mode == "boss" and zv and edmund.z.alive else {}


func _hurt_through(z: Zombie, dmg: float, dir: Vector3, power: float, o := {}) -> void:
	var keep := z.dmg_in
	z.dmg_in = 1.0
	combat.hurt(z, dmg, dir, power, o)
	if is_instance_valid(z):
		z.dmg_in = keep


func _off_the_cage(at: Vector3) -> Vector3:
	var c: Vector3 = lab.data.cage
	return Vector3(at.x - c.x, 0, at.z - c.z).normalized()


func _monk_lock_frame(dt: float) -> void:
	if lift:
		lift.coded = true
	monk_lock.update(dt)
	for e: Dictionary in monk_lock.events:
		_cue(e)
		barks.heard("monk_lock", e)
		match String(e.kind):
			"clue":
				hud.clue = { "sym": String(e.sym), "n": 0, "t": 0.0 }
	monk_lock.events.clear()


func _quests_frame() -> void:
	if slice.occlusion and not quests.tool.is_empty() and not quests.tool_known:
		quests.tool_known = slice.occlusion.knows_at(quests.tool.at)
	for e: Dictionary in quests.events:
		_cue(e)
		barks.heard("quests", e)
		match String(e.kind):
			"broke":
				var at: Vector3 = e.at
				fx.burst(at, 26, { "colors": "stone", "speed": 3.5, "up": 1.2, "size": [0.04, 0.12], "life": [0.4, 0.9], "grav": 9.0 })
				fx.burst(at + (e.push as Vector3) * 0.6, 22, { "colors": "smoke", "speed": 1.2, "up": 0.6, "size": [0.2, 0.5], "life": [0.9, 1.8], "grav": -0.3 })
			"knock":
				fx.burst(e.at, 4, { "colors": "smoke", "speed": 0.4, "up": 0.2, "size": [0.05, 0.1], "life": [0.4, 0.8], "grav": 0.5 })
			"smashed":
				fx.burst(e.at, 18, { "colors": "spark", "speed": 4.0, "up": 1.5, "size": [0.03, 0.07], "life": [0.2, 0.5], "grav": 9.0 })
	quests.events.clear()


func _mill_frame(dt: float) -> void:
	mill.hunter = player.pos
	if slice.occlusion and not (mill.data.get("key", {}) as Dictionary).is_empty():
		mill.key_known = slice.occlusion.knows_at(mill.data.key.at)
	mill.update(dt)
	for e: Dictionary in mill.events:
		_cue(e)
		barks.heard("mill", e)
		match String(e.kind):
			"key":
				var read := dialogue.heard.has("register_cells")
				barks.said["key_unread" if read else "key_read"] = true
				barks.once("key_read" if read else "key_unread", 0.8)
			"strain":
				if player.pos.distance_to(mill.data.wheel) < 20.0:
					_kick(0.05)
	mill.events.clear()
	if odditron:
		odditron.powered = mill.powered()
	if lift:
		lift.powered = mill.powered()


func _odditron_frame(dt: float) -> void:
	var lk := odditron.look
	lk.hunter = player.pos
	lk.hand = _offered_from()
	if slice.occlusion:
		lk.known = slice.occlusion.knows_at(odditron.data.orb)
		lk.handle_known = slice.occlusion.knows_at(odditron.data.handle.at) and odditron.handle_reachable.call()
	var at_crank := player.alive and _odditron_offer().has("hold")
	var held := at_crank and (scripted_crank or (not scripted and Input.is_key_pressed(KEY_E)))
	odditron.crank(dt, held)
	if held:
		var sp: Vector3 = odditron.data.organ.spindle
		player.facing = atan2(sp.x - player.pos.x, sp.z - player.pos.z)
	if keys_open and (not player.alive or player.hp < _keys_hp - 0.01 or not odditron.at_keys(player.pos) or odditron.state != "ready"):
		keys_open = false
	if keys_open:
		_keys_hp = maxf(_keys_hp, player.hp)
	hud.keys = { "lit": lk.key_lit, "notes": Odditron.NOTES.size() } if keys_open else {}
	for e: Dictionary in odditron.events:
		_cue(e)
		barks.heard("odditron", e)
		match String(e.kind):
			"charged":
				keys_open = false
			"keys":
				keys_open = true
				_keys_hp = player.hp
			"ebbed":
				keys_open = false
			"sour":
				keys_open = false
			"awake":
				if slice.lake:
					slice.lake.surge()
			"take":
				if odditron.weapon != "bow":
					_offer_melee(lk)
					continue
				lk.set_weapon(rig.bow)
				lk.hand = rig.bow_tip()
				lk.take()
				player.give_up(Player.BOW_SLOT)
				rig.bow_away = true
			"granted":
				if String(e.weapon) != "bow":
					Melee.grant(odditron.held, String(e.id))
					debug.refresh()
					continue
				Bow.grant_perk(player.bow, String(e.id))
				player.refill()
				_rename_bow()
				_bow_look()
				lk.dress_copy(player.bow.perks, hash(String(player.bow.title)), fx)
				debug.refresh()
			"returned":
				if String(e.weapon) != "bow":
					laid.lay(player.wield(odditron.held), _below_the_relic(), player.facing)
					if player.alive:
						player.select(Player.MELEE_SLOT)
					continue
				player.slots[0] = "bow"
				rig.bow_away = false
				if String(player.bow.get("title", "")) != "":
					hud.popup(String(player.bow.title).to_upper(), true, hud.bow_title_color)
				if player.alive and not (lantern and lantern.lit()):
					player.select(Player.BOW_SLOT)
	odditron.events.clear()


func _offered_from() -> Vector3:
	if odditron.weapon == "bow" or odditron.use == "":
		return rig.bow_tip() if not rig.bow_away else player.pos + Vector3(0, 1.3, 0)
	var hand := rig.machete.get_parent() as Node3D if rig.machete else null
	return hand.global_position if hand else player.pos + Vector3(0, 1.3, 0)


func _below_the_relic() -> Vector3:
	var front: Vector2 = odditron.data.front
	var out := (front - (odditron.data.at as Vector2)).normalized() * LAID_BELOW_RELIC
	return Vector3(front.x + out.x, 0, front.y + out.y)


func _offer_melee(lk: OdditronLook) -> void:
	var src := WeaponLooks.lying(String(odditron.held.id), rig, Melee.glow(odditron.held))
	lk.set_weapon(src)
	src.free()
	lk.hand = _offered_from()
	lk.take()
	player.give_up(Player.MELEE_SLOT)


func _tithe() -> void:
	var k: int = combat.stats.kills
	if k > _kills and player.alive and player.buffs.has("tithe"):
		player.hp = minf(player.max_hp, player.hp + Buffs.TITHE * (k - _kills))
	if k > _kills and player.alive and player.bow.get("reaper", false):
		_reap(k - _kills)
	combat.kill_spots.clear()
	_kills = k


func _reap(n: int) -> void:
	player.reap(n)
	if fx == null:
		return
	var hip := player.pos + Vector3(0, 1.2, 0)
	var col := Color(Bow.PERKS.reaper.color)
	for at: Vector3 in combat.kill_spots:
		var d := hip - at
		var t := clampf(d.length() / 9.0, 0.1, 1.0)
		for j in 12:
			var jitter := Gore.rand_dir() * 0.3
			fx.spawn(at + jitter, (d - jitter) / t, randf_range(0.07, 0.12), t, col.lightened(0.4) if j % 3 == 0 else col, 0.0, 0.0)


func _build_debug() -> void:
	debug = DebugPanel.new()
	add_child(debug)
	debug.heading("TOGGLES", "", 3)
	debug.toggle("God mode", func() -> bool: return player.god, func(on: bool) -> void: player.god = on)
	debug.toggle("Endless arrows", func() -> bool: return player.infinite_ammo, _set_unlimited)
	debug.toggle("Hold waves", func() -> bool: return horde.hold, func(on: bool) -> void: horde.hold = on)
	debug.toggle("Music", func() -> bool: return music.on, music.set_on)
	debug.toggle("4-layer blast", func() -> bool: return sfx.layered_blasts, func(on: bool) -> void: sfx.layered_blasts = on)
	debug.live_action(func() -> String: return "Time: " + daylight.phase().capitalize(), func() -> void:
		daylight.set_time(0.5 if daylight.t > 0.75 else 0.0 if daylight.t > 0.25 else 1.0))
	debug.live_action(func() -> String: return "Lens: " + lens.current.capitalize(), lens.cycle)
	debug.action("Lake surge", func() -> void:
		if slice.lake:
			slice.lake.surge())
	debug.toggle("Sight", func() -> bool: return sight.on, func(on: bool) -> void: sight.on = on)
	debug.toggle("Sight fade", func() -> bool: return sight.fade, func(on: bool) -> void: sight.fade = on)
	debug.toggle("Mixamo anims", func() -> bool: return rig.use_clips and rig.clips != null, func(on: bool) -> void: rig.use_clips = on)
	debug.heading("BOW PERKS", "one element; powder / rift: one; splinter / trinity: one; graviton: no rift, homing, powder", 3)
	for id: String in Bow.PERKS:
		debug.toggle(String(Bow.PERKS[id].name).capitalize(), func() -> bool: return Bow.has_perk(player.bow, id), _set_perk.bind(id))
		if Bow.PERKS[id].get("excl", "") == "element" or Bow.PERKS[id].has("plus"):
			debug.toggle(String(Bow.PERKS[id].name).capitalize() + " +",
				func() -> bool: return (player.bow.get("perks", []) as Array).count(id) >= 2, _set_perk_plus.bind(id))
	_debug_melee_gifts()
	debug.heading("WORKBENCH", "free here, on the weapon in hand")
	for i in Melee.LADDERS.keys().reduce(func(most: int, id: String) -> int: return maxi(most, Workbench.keys(id).size()), Workbench.keys("bow").size()):
		debug.live_action(_bench_label.bind(i), _bench_buy.bind(i))
	debug.live_action(func() -> String: return "Reset bow", _bench_reset)
	debug.heading("BUFFS", "the shrine's gifts", 4)
	for id: String in Buffs.LIST:
		debug.toggle(id.capitalize(), func() -> bool: return player.buffs.has(id), _set_buff.bind(id))
	if drowned_light:
		debug.toggle(DrownedLight.NAME, func() -> bool: return drowned_light.state != "none", func(on: bool) -> void:
			if on:
				drowned_light.receive()
			else:
				drowned_light.lose())
		debug.action("Gather it again", drowned_light.refill)
	debug.heading("SPAWN", "in front of him", 3)
	for v: String in Zombie.VARIANTS:
		debug.action(v.capitalize(), _dbg_spawn.bind(v))
	debug.action("Crawler", _dbg_crawler)
	debug.heading("WEATHER", "moves each wave", 4)
	for s: String in Weather.ORDER:
		debug.action(s.capitalize(), weather.choose.bind(s))
	debug.heading("VOICE", "with subtitles", 4)
	for id: String in Dialogue.LINES:
		debug.action(id.get_slice("_", id.get_slice_count("_") - 1).capitalize(), dialogue.play.bind(id))
	debug.action("Sting", func() -> void: round_sting.play())
	debug.heading("WORLD", "waves · bodies · map", 3)
	debug.action("Skip wave", _dbg_skip_wave)
	debug.action("Kill all", _dbg_kill_all)
	if gates:
		debug.action("Open gates", func() -> void: gates.open_all())
		debug.action("+5000 pts", func() -> void: combat.points += 5000)
	if shrine:
		debug.action("Shrine cell", func() -> void:
			shrine.cell_taken = true
			shrine.has_cell = true
			shrine.look.cell_taken())
		debug.action("Ring next", func() -> void:
			if shrine.state == "dormant":
				shrine.cell_taken = true
				shrine.has_cell = true
				shrine.look.cell_taken()
				shrine.place_cell()
			elif shrine.state == "powered":
				shrine.ring(String(shrine.order[shrine.got])))
		debug.action("Wake shrine", func() -> void:
			if shrine.state != "awake":
				shrine.wake())
	if odditron:
		debug.action("Organ handle", func() -> void:
			if not odditron.handle_taken:
				odditron.take_handle())
		debug.action("Wake relic", func() -> void:
			if odditron.state != "awake":
				odditron.wake())
	if lift:
		debug.toggle("Lantern", func() -> bool: return player.lantern, func(on: bool) -> void:
			player.lantern = on
			if on and crafting:
				crafting.give("lantern"))
		if mill:
			debug.action("Run mill", func() -> void:
				if not mill.powered():
					mill.run())
		debug.action("Mend lift", func() -> void:
			if not lift.fixed():
				lift.mend())
		debug.action("Ride lift", func() -> void:
			if lift.riding():
				return
			if not lift.fixed():
				lift.mend()
			if not lift.on_platform(player.pos):
				player.pos = lift.spot(lift.level)
				cam.snap(player.pos)
			lift.ride())
	if lab:
		debug.action("Lab: go in", _dbg_lab_in)
		debug.action("Lab: the live bars", func() -> void:
			_dbg_lab_in()
			_dbg_lab_ale_and_key())
		debug.action("Lab: free Edmund", func() -> void:
			_dbg_lab_bars_dead()
			lab.unlock())
		debug.action("Lab: boss now", func() -> void:
			_dbg_lab_bars_dead()
			lab.unlock()
			lab.wake()
			if edmund and edmund.mode in ["caged", "out"]:
				var c: Vector3 = lab.data.cage
				var f: Vector3 = lab.data.font
				edmund.release(c + (f - c).normalized() * 3.2)
				edmund.turn(_edmund_hp())
				horde.hold = true
				music.boss()
				dialogue.stop()
				_lab_lines.clear())
		debug.action("Study: go up", func() -> void:
			if study == null:
				return
			if lab:
				lab.items.ring = "given"
			study.grille_open = true
			study._grille_t = 0.0
			player.pos = (study.data.at as Vector3) + Vector3(0, 0, -1.4)
			player.vel = Vector3.ZERO
			cam.snap(player.pos))
		debug.action("Study: the combination", func() -> void:
			if study:
				hud.popup("SAFE  %d · %d · %d" % study.combo, false, Hud.GOLD))
		debug.action("Lab: pylons down", func() -> void:
			for i in lab.pylons.size():
				lab.overload(i))
		debug.action("Lab: wound Edmund", func() -> void:
			if edmund and edmund.mode == "boss" and is_instance_valid(edmund.z) and edmund.z.alive:
				_hurt_through(edmund.z, edmund.z.max_hp * 0.2, Vector3.FORWARD, 0.5, { "quiet": true }))
	if lantern:
		for stage: String in Lantern.STAGES:
			debug.action("Lantern: " + stage, _dbg_lantern.bind(stage))
		debug.action("Lantern: one breath", func() -> void: figures.breathe())
		if lantern.data.has("rope_below"):
			debug.action("Lantern: at the cistern", _dbg_lantern_at.bind("rope tied", "rope_below"))
			debug.action("Lantern: in the tunnel", _dbg_lantern_at.bind("lantern in hand", "pocket_arch"))
			debug.action("Lantern: at the strongroom", _dbg_lantern_at.bind("lantern in hand", "strongroom"))
		if lantern.data.has("ladder"):
			debug.action("Lantern: in the linen store", _dbg_lantern_at.bind("lantern in hand", "ladder"))
	_debug_machete()
	debug.action("Ragdolls", _dbg_ragdolls)
	debug.action("Sink bodies", func() -> void:
		for item: Variant in corpses.list:
			var rd: Ragdoll = item as Ragdoll if is_instance_valid(item) else null
			if rd and rd.sinking <= 0.0:
				rd.start_sink())
	debug.heading("PERF", "ms per frame")
	debug.readout()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _dbg_lantern_at(stage: String, by: String) -> void:
	_dbg_lantern_skip(stage)
	lantern.place = String(Lantern.SPOTS.get(by, "below"))
	player.pos = lantern.data[by].land if lantern.data.has(by) else lantern.data.zones[by]
	player.vel = Vector3.ZERO
	cam.snap(player.pos)


func _dbg_lantern_skip(stage: String) -> void:
	lantern.skip_to(stage)
	lantern.events.clear()
	if lantern.with_him():
		player.carry_lantern(true)
		player.select(Player.MELEE_SLOT)


func _dbg_lantern(stage: String) -> void:
	_dbg_lantern_skip(stage)
	if feast.on():
		feast.heard({ "kind": "hung" })
	var by := ""
	if stage in ["rope in hand", "rope tied"]:
		by = "well"
	elif stage in ["Feast Night", "the morning after"]:
		by = "hook"
	if by != "" and lantern.data.has(by):
		player.pos = lantern.data[by].land
		player.vel = Vector3.ZERO
		cam.snap(player.pos)


func _dbg_lab_in() -> void:
	if monk_lock:
		monk_lock.solved = true
	if mill and not mill.powered():
		mill.run()
	lab.solved = true
	lab.powered = true
	lab.open_door()
	var c: Vector3 = lab.data.cage
	player.pos = c + Vector3(2.4, 0, 2.6)
	player.vel = Vector3.ZERO
	player.facing = atan2(-2.4, -2.6)
	cam.snap(player.pos)


func _dbg_lab_ale_and_key() -> void:
	if not lab.state in ["open", "asking"]:
		return
	lab.met = true
	lab.state = "asking"
	lab.take("stout")
	lab.give("stout")
	lab.reveal("key")
	lab.take("key")
	lab.events.clear()


func _dbg_lab_bars_dead() -> void:
	_dbg_lab_in()
	_dbg_lab_ale_and_key()
	lab.cut_power()
	lab.events.clear()


func _set_buff(on: bool, id: String) -> void:
	if on:
		Buffs.grant(player, id)
	else:
		Buffs.take(player, id)
	hud.popup(String(Buffs.LIST[id].name).to_upper() + ("" if on else " OFF"), false, Color(String(Buffs.LIST[id].color)))
	debug.refresh()


func _show_debug(on: bool) -> void:
	if on:
		debug.open()
		_perf_t = 0.0
	else:
		debug.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN


func _set_perk(on: bool, id: String) -> void:
	var name_: String = Bow.PERKS[id].name
	if on:
		var gone := Bow.grant_perk(player.bow, id)
		_rename_bow()
		_bow_look()
		hud.popup(name_ + ("  (NO MORE %s)" % Bow.PERKS[gone].name if gone != "" else ""), false, Color(String(Bow.PERKS[id].color)))
	else:
		Bow.drop_perk(player.bow, id)
		_rename_bow()
		_bow_look()
		hud.popup(name_ + " OFF", false, Hud.GOLD)
	debug.refresh()


func _set_perk_plus(on: bool, id: String) -> void:
	var name_: String = Bow.PERKS[id].name
	var ps: Array = player.bow.get("perks", [])
	if on:
		if not ps.has(id):
			Bow.grant_perk(player.bow, id)
		if Bow.can_upgrade(player.bow, id):
			Bow.grant_perk(player.bow, id)
		hud.popup(name_ + " +", false, Color(String(Bow.PERKS[id].color)))
	else:
		if ps.count(id) >= 2:
			ps.remove_at(ps.find(id))
			player.bow.perks = ps
			Bow.rebuild(player.bow)
		hud.popup(name_ + " + OFF", false, Hud.GOLD)
	_rename_bow()
	_bow_look()
	debug.refresh()


func _debug_melee_gifts() -> void:
	debug.heading("MELEE GIFTS", "on the blade in slot 2, if it's that blade's; two at most", 3)
	for kind: String in Melee.PERKS:
		for id: String in Melee.PERKS[kind]:
			debug.toggle(String(Melee.PERKS[kind][id].name).capitalize(), _has_gift.bind(id), _set_gift.bind(id))
	for id: String in Melee.FORMS:
		debug.toggle(String(Melee.FORMS[id].name).capitalize(), _has_gift.bind(id), _set_gift.bind(id))
	for id: String in Melee.WEAPONS:
		debug.action(String(Melee.WEAPONS[id].name).capitalize().trim_prefix("The ") + " in hand", _debug_wield.bind(id))


func _debug_wield(id: String) -> void:
	if String(player.melee.id) != id:
		laid.lay(player.wield(Melee.create(id)), player.pos + Vector3(0.6, 0, 0.6), player.facing)
	player.select(Player.MELEE_SLOT)
	debug.refresh()


func _has_gift(id: String) -> bool:
	return (player.melee.get("perks", []) as Array).has(id) or String(player.melee.get("form", "")) == id


func _set_gift(on: bool, id: String) -> void:
	if not Melee.fits(player.melee, id):
		hud.popup("NOT FOR " + Melee.the(player.melee), false, Hud.REFUSED)
	elif on and Melee.open_gifts(player.melee).has(id):
		Melee.grant(player.melee, id)
		hud.popup(String(Melee.gift(id).name), false, Color(String(Melee.gift(id).color)))
	elif not on:
		Melee.drop(player.melee, id)
		hud.popup(String(Melee.gift(id).name) + " OFF", false, Hud.GOLD)
	debug.refresh()


func _bench_label(i: int) -> String:
	var keys := Workbench.keys(player.weapon)
	if i >= keys.size():
		return ""
	var ladder := Workbench.ladder_of(player.weapon)
	return "%s %d/%d" % [ladder.stats[keys[i]].name, Ranks.rank_of(player.held(), keys[i]), Ranks.top(ladder, keys[i])]


func _bench_buy(i: int) -> void:
	var keys := Workbench.keys(player.weapon)
	if i >= keys.size():
		return
	var w := player.held()
	var before := int(player.bow.quiver)
	var desc := Workbench.desc(w, player.weapon, keys[i])
	var r := Workbench.upgrade(w, player.weapon, keys[i], Ranks.cost(w, Workbench.ladder_of(player.weapon)))
	r.spent = 0
	_bench_work(keys[i], desc, r)
	player.ammo += maxi(0, int(player.bow.quiver) - before)
	debug.refresh()


func _bench_upgrade(key: String) -> void:
	var desc := Workbench.desc(player.held(), player.weapon, key)
	_bench_work(key, desc, Workbench.upgrade(player.held(), player.weapon, key, combat.points))


func _bench_work(key: String, desc: String, r: Dictionary) -> void:
	if r.error != "":
		hud.popup(String(r.error), false, Hud.REFUSED)
		return
	combat.points -= int(r.spent)
	if player.weapon == "bow" and int(r.spent) > 0:
		player.refill()
	var ladder := Workbench.ladder_of(player.weapon)
	hud.popup("%s %d · %s" % [String(ladder.stats[key].name).to_upper(), Ranks.rank_of(player.held(), key), desc.to_upper()], false, Hud.GOLD)
	_upgrade_strikes()


func _upgrade_strikes() -> void:
	var p := _upgrade_sound
	if p and is_instance_valid(p) and p.playing and p.stream in sfx.streams.get("upgrade", []):
		p.stop()
	_upgrade_sound = sfx.play("upgrade", player.pos)


func _bench_panel() -> Dictionary:
	var w := player.held()
	var ladder := Workbench.ladder_of(player.weapon)
	var rows: Array = []
	for key: String in Workbench.keys(player.weapon):
		rows.append({ "name": ladder.stats[key].name, "rank": Ranks.rank_of(w, key), "top": Ranks.top(ladder, key),
			"desc": Workbench.desc(w, player.weapon, key) })
	var titled := String(player.bow.get("title", ""))
	var name_ := (titled if titled != "" else Bow.NAME) if player.weapon == "bow" else String(w.name)
	return { "weapon": player.weapon, "name": name_, "level": Ranks.level(w), "max": Ranks.max_level(ladder) if not ladder.is_empty() else 0,
		"cost": Ranks.cost(w, ladder) if not ladder.is_empty() else 0, "points": combat.points, "rows": rows }


const SLUNG_FRAME := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -0.93), Vector3(0, 0.93, 0)), Vector3.ZERO)


func _bow_look() -> void:
	var title := String(player.bow.get("title", ""))
	for n: Node3D in [rig.bow, rig.slung]:
		if n == null:
			continue
		var aura := n.get_node_or_null("BowAura") as BowAura
		if aura == null:
			aura = BowAura.new().setup(fx)
			if n == rig.slung:
				aura.transform = SLUNG_FRAME
			n.add_child(aura)
		aura.set_perks(player.bow.get("perks", []), hash(title))
	hud.bow_title = title
	var ps: Array = player.bow.get("perks", [])
	if rig.nocked:
		BowAura.glow_over(rig.nocked, ps.map(func(id: String) -> Color: return Color(String(Bow.PERKS[id].color))))
	hud.bow_title_color = Color(String(Bow.PERKS[ps[-1]].color)) if not ps.is_empty() else Hud.GOLD


func _beam_end(point: Vector3, color: Color) -> void:
	if fx == null:
		return
	fx.flash(point + Vector3(0, 0.2, 0), color, 3.0, 0.18, 6.0)
	for k in 14:
		var d := Gore.rand_dir()
		fx.spawn(point, d * randf_range(2.0, 6.0) + Vector3(0, 1.0, 0), randf_range(0.03, 0.06), randf_range(0.12, 0.3),
			color.lightened(0.3) if k % 3 == 0 else color, 4.0, 3.0)


func _rename_bow() -> void:
	var ps: Array = player.bow.get("perks", [])
	player.bow.title = BowNames.make(ps, randf, String(player.bow.get("title", ""))) if not ps.is_empty() else ""


func _bench_reset() -> void:
	player.bow.ranks = {}
	player.bow.perks = []
	player.bow.title = ""
	Bow.rebuild(player.bow)
	_bow_look()
	player.ammo = mini(player.ammo, int(player.bow.quiver))
	hud.popup("PLAIN BOW", false, Hud.GOLD)
	debug.refresh()


func _set_unlimited(on: bool) -> void:
	player.infinite_ammo = on
	if on:
		player.ammo = int(player.bow.quiver)
	hud.popup("UNLIMITED ARROWS " + ("ON" if on else "OFF"), false, Hud.GOLD)
	debug.refresh()


func _spot_ahead(dist := 7.0, turn := 0.0) -> Vector3:
	var fwd := Vector3(aim_point.x - player.pos.x, 0, aim_point.z - player.pos.z)
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3(0, 0, -1)
	for k in 24:
		var a := turn + (0.35 * ceili(k / 2.0) * (1.0 if k % 2 == 0 else -1.0))
		var d := dist + float(k % 3) - 1.0
		var p := player.pos + fwd.rotated(Vector3.UP, a) * d
		var blocked := slice.grid.query(p.x, p.z, 0.7).any(func(c: Dictionary) -> bool:
			return not c.noPhysics and c.h > 0.3)
		if not blocked and slice.grid.bounds.has_point(Vector2(p.x, p.z)):
			return p
	return player.pos + fwd * dist


func _dbg_spawn(variant: String) -> Zombie:
	return spawn_zombie(variant, _spot_ahead(), Horde.wave_hp(maxi(1, horde.round)), false)


func _dbg_crawler() -> void:
	var z := _dbg_spawn("walker")
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(z) and z.alive:
		combat.sever_live(z, "legUL" if randf() < 0.5 else "legUR", Vector3(0, 0, 1), 0.0)


func _dbg_kill_all() -> int:
	var n := 0
	for item: Variant in zombies.duplicate():
		var z: Zombie = item as Zombie if is_instance_valid(item) else null
		if z and z.alive:
			var away := Vector3(z.pos.x - player.pos.x, 0, z.pos.z - player.pos.z).normalized()
			combat.kill(z, "torso", _part_pos(z, "torso"), away, 0.4, { "quiet": true, "points": 0 })
			n += 1
	return n


func _dbg_skip_wave() -> void:
	if not player.alive:
		return
	_dbg_kill_all()
	horde.to_spawn = 0
	horde.start_wave(horde.round + 1)


func _dbg_ragdolls() -> void:
	var c := _spot_ahead(6.0)
	for k in 10:
		var a := TAU * k / 10.0 + 0.1
		var zd := spawn_zombie("walker", c + Vector3(sin(a), 0, cos(a)) * (1.0 + float(k % 3)), 90.0, false)
		combat.kill(zd, "torso", _part_pos(zd, "torso"), Vector3(sin(a), 0, cos(a)), 0.6, { "quiet": true, "points": 0 })


func _lap(name: String, from: int) -> int:
	var now := Time.get_ticks_usec()
	var ms := (now - from) / 1000.0
	perf[name] = lerpf(float(perf.get(name, ms)), ms, 0.1)
	return now


func _perf_frame(delta: float) -> void:
	_frame_ms.append(delta * 1000.0)
	if _frame_ms.size() > 60:
		_frame_ms.pop_front()
	if not debug.visible:
		return
	_perf_t -= delta
	if _perf_t > 0.0:
		return
	_perf_t = 0.25
	var worst := 0.0
	var sum := 0.0
	for f: float in _frame_ms:
		worst = maxf(worst, f)
		sum += f
	var avg := sum / maxf(1.0, _frame_ms.size())
	var vp := get_viewport().get_viewport_rid()
	var lines := PackedStringArray()
	lines.append("%d fps · frame %.1f avg %.1f worst" % [Engine.get_frames_per_second(), avg, worst])
	var parts := PackedStringArray()
	for k: String in ["hunter", "zombies", "arrows", "gore+fx", "walls", "hud"]:
		parts.append("%s %.2f" % [k, float(perf.get(k, 0.0))])
	lines.append(" · ".join(parts.slice(0, 3)))
	lines.append(" · ".join(parts.slice(3)))
	lines.append("process %.2f · physics %.2f" % [frame_timer.smooth.process, frame_timer.smooth.physics])
	lines.append("render cpu %.2f · gpu %.2f" % [RenderingServer.viewport_get_measured_render_time_cpu(vp),
		RenderingServer.viewport_get_measured_render_time_gpu(vp)])
	lines.append("draw calls %d · objects %d · tris %dk" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	lines.append("zombies %d · bodies %d · particles %d" % [horde.alive_count(), corpses.list.size(), fx.n + gore.p_n])
	lines.append("sounds: " + ", ".join(PackedStringArray(sfx.played.slice(-6))))
	debug.perf_label.text = "\n".join(lines)


func _update_sight(dt: float) -> void:
	var face := Vector2(sin(player.facing), cos(player.facing))
	sight.near = player.sense
	sight.cone = player.cone
	sight.update(dt, player.pos, face, horde.zombies)
	var hc := Sight.half_cos(player.cone)
	if slice.occlusion:
		slice.occlusion.face = face
		slice.occlusion.cone_cos = hc if sight.on else -2.0
		slice.occlusion.near = Sight.NEAR
	RenderingServer.global_shader_parameter_set("bh_face", face)
	RenderingServer.global_shader_parameter_set("bh_cone", Vector4(hc, Sight.NEAR, Sight.DIM, 1.0 if sight.on else 0.0))


func _aim(mouse: Vector2) -> Vector3:
	aim_on_zombie = true
	aim_part = null
	var hit := Combat.under_cursor(mouse, seen_zombies, cam, corpses)
	if not hit.is_empty():
		aim_part = hit.get("mesh") as Node3D
		return hit.point
	var z := Combat.assist(mouse, seen_zombies, cam)
	if z:
		aim_part = z.mesh_of("torso")
		return z.mesh_of("torso").global_transform.origin
	aim_on_zombie = false
	if lab and lab.state in ["told", "fight"]:
		var o := cam.project_ray_origin(mouse)
		var on := lab.cap_under(o, o + cam.project_ray_normal(mouse) * 200.0)
		if on != Vector3.INF:
			return on
	if mill and not mill.log_out:
		var o := cam.project_ray_origin(mouse)
		var on := mill.log_under(o, o + cam.project_ray_normal(mouse) * 200.0)
		if on != Vector3.INF:
			return on
	if machete and machete.hanging():
		var o := cam.project_ray_origin(mouse)
		var on := machete.strike_under(o, o + cam.project_ray_normal(mouse) * 200.0)
		if on != Vector3.INF:
			return on
	return cam.cursor_on_plane(mouse, AIM_HEIGHT)


func _seek(pos: Vector3, dir: Vector3, ignore: Array) -> Variant:
	var best: Variant = null
	var bd := Bow.HOMING_R
	var cone := cos(Bow.HOMING_CONE)
	for z: Zombie in seen_zombies:
		if not z.alive or z.rise > 0.0 or ignore.has(z):
			continue
		var torso := z.mesh_of("torso")
		var c := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
		var to := c - pos
		var l := to.length()
		if l > bd or l < 0.3 or to.dot(dir) / l < cone:
			continue
		if slice.grid and slice.grid.wall_between(pos.x, pos.z, c.x, c.z):
			continue
		bd = l
		best = c
	return best


func _next_target(point: Vector3, ignore: Array) -> Variant:
	var best: Variant = null
	var bd := Bow.RICOCHET_R
	for z: Zombie in seen_zombies:
		if not z.alive or z.rise > 0.0 or ignore.has(z):
			continue
		var torso := z.mesh_of("torso")
		var c := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
		var l := c.distance_to(point)
		if l > bd or l < 0.2:
			continue
		if slice.grid and slice.grid.wall_between(point.x, point.z, c.x, c.z):
			continue
		bd = l
		best = c
	return best


func _aim_arrow(d: Vector3, middle: bool, origin: Vector3, shot: Dictionary) -> Vector3:
	if not (middle and aim_on_zombie):
		var tol := LINE_TOL * (4.0 if shot.get("homing", false) and shot.get("beam", false) else 1.0)
		var z := Combat.on_line(seen_zombies, origin, d, minf(float(shot.range), 40.0), tol, slice.grid)
		var torso := z.mesh_of("torso") if z else null
		if torso:
			d = Player.lead(origin, torso.global_position, player.aim_yaw(), float(shot.speed), float(shot.range))
	return Player.scatter(d, float(shot.spread))


var _small_splash_t := 0
func _splash(at: Vector3, power: float, glow := false, small := false) -> void:
	if fx == null:
		return
	if small:
		var now := Time.get_ticks_msec()
		if now - _small_splash_t < 150:
			return
		_small_splash_t = now
		_drops(at, 6)
		sfx.play("splash_small", at, -5.0 * (1.0 - power))
		return
	for k in int(8 + 18 * power):
		var v := Vector3(randf_range(-1.4, 1.4), randf_range(1.5, 4.5) * (0.5 + 0.5 * power), randf_range(-1.4, 1.4))
		fx.spawn(at + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)), v, randf_range(0.04, 0.09),
			randf_range(0.5, 0.9), Color("#8ffff0") if glow and k % 3 == 0 else Color("#cfe8ec"), 9.0, 0.5)
	sfx.play("splash_large", at, -6.0 * (1.0 - power))


func _drops(at: Vector3, n: int) -> void:
	for k in n:
		fx.spawn(at + Vector3(randf_range(-0.15, 0.15), 0.05, randf_range(-0.15, 0.15)), Vector3(randf_range(-0.8, 0.8), randf_range(1.0, 2.5), randf_range(-0.8, 0.8)),
			randf_range(0.03, 0.06), randf_range(0.4, 0.7), Color("#cfe8ec"), 9.0, 0.5)


func _lair_cue(lair: String, at: Vector3) -> void:
	if fx == null:
		return
	match lair:
		"grave", "pit", "hatch":
			for k in 16:
				var v := Vector3(randf_range(-1.2, 1.2), randf_range(1.5, 3.5), randf_range(-1.2, 1.2))
				fx.spawn(at + Vector3(randf_range(-0.35, 0.35), 0.05, randf_range(-0.35, 0.35)), v, randf_range(0.05, 0.11),
					randf_range(0.5, 0.9), Color("#4a3c2a") if k % 3 else Color("#2e2618"), 9.0, 0.5)
			sfx.play("hit_earth", at, -2.0)
		"mire", "strand":
			for k in 14:
				var v := Vector3(randf_range(-1.0, 1.0), randf_range(1.2, 3.0), randf_range(-1.0, 1.0))
				fx.spawn(at + Vector3(randf_range(-0.35, 0.35), 0.05, randf_range(-0.35, 0.35)), v, randf_range(0.04, 0.09),
					randf_range(0.4, 0.8), Color("#2a2a1e") if lair == "mire" else Color("#9ab8bc"), 9.0, 0.5)
			sfx.play("step_mud", at, -7.0)
		"trail":
			for k in 12:
				var v := Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 2.0), randf_range(-0.8, 0.8))
				fx.spawn(at + Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 1.8), randf_range(-0.8, 0.8)), v, randf_range(0.04, 0.08),
					randf_range(0.7, 1.2), [Color("#3a4a26"), Color("#5a4a2a"), Color("#2e3a20")][k % 3], 3.0, 0.5)
			sfx.play("step_dry_grass", at, 2.0)


func _update_zombies(dt: float) -> void:
	var ctx := { "player": player, "grid": slice.grid, "hurt_player": hurt_player }
	var years_turn := drowned_light != null and drowned_light.front() > 0.0
	horde.nav_every = Horde.NAV_EVERY_WHILE_THE_YEARS_TURN if years_turn else Horde.NAV_EVERY
	if drowned_light and drowned_light.shows_past():
		ctx.cap = slice.era.pace_at
	horde.update(dt, ctx)
	if slice.lake:
		slice.lake.frenzy_to = 1.0 if horde.state == "active" and Horde.lake_round(horde.round) else 0.0
	for e: Dictionary in horde.events:
		if e.kind == "wave_start":
			hud.popup("WAVE %d" % e.round)
			if Horde.lake_round(int(e.round)):
				barks.once("night_first", 2.5)
			weather.roll()
			daylight.wave_started(e.round)
			if round_sting.stream:
				round_sting.play()
		elif e.kind == "splash":
			_splash(e.at, 1.0, true)
		elif e.kind == "lair":
			_lair_cue(String(e.lair), e.at)
		elif e.kind == "lone_runs":
			sfx.play("zombie_aggro", e.at, 4.0)
			hud.popup("THE LAST ONE RUNS", false, Color("#d86a4a"))
		elif e.kind == "gaoler_killed":
			if lift:
				lift.drop("cog", _cog_spot(e.at))
			_gaoler_at = Vector3.INF
		elif e.kind == "wave_end":
			hud.popup("WAVE CLEARED", false, Hud.GOLD)
			if Horde.lake_round(int(e.round)):
				barks.once("night_survived", 1.8)
			daylight.wave_ended(e.round)
	horde.events.clear()


func _drain_combat() -> void:
	for e: Dictionary in combat.events:
		if e.kind == "points":
			hud.add_points(int(e.n))
		elif e.kind == "popup":
			if e.big:
				hud.popup(e.text)
			else:
				hud.popup(e.text, false, Hud.GOLD)
		elif e.kind == "shake":
			_kick(float(e.amount))
		elif e.kind == "slowmo":
			slow_t = maxf(slow_t, float(e.t))
		elif e.kind == "sound":
			sfx.play(e.cue, e.at, float(e.get("db", 0.0)))
	combat.events.clear()


func _kick(k: float) -> void:
	cam.shake = minf(MAX_SHAKE, cam.shake + k)


func _cue(e: Dictionary) -> void:
	if e.has("title"):
		hud.popup(String(e.title), bool(e.get("big", false)), e.get("color", Hud.GOLD))
	if e.has("shake"):
		_kick(float(e.shake))


func _over(w: Vector3) -> Vector2:
	return cam.unproject_position(Vector3(w.x, AIM_HEIGHT, w.z))


func _part_pos(z: Zombie, part: String) -> Vector3:
	return z.meshes[z.parts.find(part)].global_transform.origin
