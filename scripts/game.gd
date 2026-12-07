extends Node3D
## The game: the hunter with his bow and machete in the Hallowmere slice, isometric camera, zombies.
## WASD move (screen-relative), Shift sprint, LMB shoot / swing (hold repeats), RMB aim,
## 1 / 2 / Q / mouse wheel switch weapons, N calls the next wave, R restarts after death.
## `-- --shots <dir>` runs a scripted shooting demo, saves screenshots and quits;
## `-- --combat <dir>` does the same against a few walkers (headshot, machete, dying);
## `-- --waves <dir>` calls wave 1 and watches it rise and close in;
## `-- --gore <dir>` stages a pin, a head burst, an arm off and a crawler, with close-ups;
## `-- --horde-perf` times 30 zombies on the hunter over 20 fresh ragdolls and quits.

const START := Vector3(4, 0, 18)   # in the exported slice
const HALLOWMERE := "res://assets/maps/hallowmere.json"
const HUNTER_CLIPS := "res://assets/anims/hunter_clips.json"
const ROUND_START := "res://assets/audio/sfx/round/round_start.wav"
const ROUND_START_DB := -3.0
const INTRO_AT := 1.0           # s in, the map's opening line
## The demos and the perf run are staged in the exported slice; they use it unless --map says otherwise.
const MAX_SHAKE := 0.8          # camera offset is shake² × 0.6 m: 0.38 m at most
const SLICE_RUNS := ["--shots", "--combat", "--waves", "--gore", "--blast", "--perks", "--acid", "--armor", "--powers", "--newpowers", "--walls", "--debug", "--horde-perf"]
const AIM_HEIGHT := 1.15
const LINE_TOL := 0.6           # an arrow whose line passes this close to a torso goes for it (_aim_arrow)

var slice: Slice
var player: Player
var rig: HunterRig
var arrows: Arrows
var waves: GravWaves
var pause_menu: PauseMenu
var sfx: Sfx
var music: Music                # quiet background tracks, crossfading round
var weather: Weather            # rain, moving a step each wave (ambience for now)
var daylight: Daylight          # day for 5 waves, night for 3, turning in the breaks
var sight: Sight
var voices: Voices
var dialogue: Dialogue
var barks: Barks
var _kills_seen := 0            # combat.stats.kills as Barks last heard of it
var round_sting: AudioStreamPlayer
var cam: IsoCamera
var hud: Hud
var aim_point := Vector3.ZERO
const POINT_BLANK := 2.0        # m: a zombie aimed at nearer than this is shot from his middle (see _frame)
var combat := Combat.new()
var gore: Gore
var fx: Fx
var bombs: Bombs
var effects: Effects
var physics: PhysicsWorld
var corpses: Corpses
var horde: Horde
var zombies: Array:             # alive and dead, until the bodies sink (Horde owns them)
	get:
		return horde.zombies
## The zombies he can see (Sight), and the dead: what the cursor and the arrows' aim pick from, so an
## arrow never bends toward one he can't see.
var seen_zombies: Array:
	get:
		return horde.zombies.filter(func(z: Zombie) -> bool: return not z.alive or (z.seen > 0.5 and z.air == null))
var slow_t := 0.0               # slow motion left (the hunter's death, a pin, a big shot)
var time_scale := 1.0
var _swinging := false
var wheel_t := 0.0
var fire_pressed := false
var script_input := {}
var scripted := false
var scripted_crank := false     # demos: E held at the organ's crank
var script_target := Vector3.ZERO  # scripted demo: the world point the cursor sits on
var debug: DebugPanel
var aim_on_zombie := false      # the cursor is on a zombie or close enough for the aim assist (_aim)
var aim_part: Node3D            # the zombie part it's on (_aim), null if none: TRINITY's mark follows it
var perf := {}                  # section -> ms this frame, smoothed (the debug readout)
var frame_timer: FrameTimer     # physics / process ms per frame (the engine's own monitors are per-second peaks)
var _frame_ms: Array = []
var _perf_t := 0.0
var map_name := ""              # "hallowmere" (built in Godot) or "slice" (the web export)
var builder: MapBuilder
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
var lab: Lab                    # Anselm's laboratory beyond the sealed door, and Edmund's quest (Lab)
var edmund: Edmund              # Brother Edmund: in his cage, then the boss (Edmund)
var _lab_lines: Array = []      # Edmund's lines waiting their turn
var _edmund_over := false
var _shed_t := 0.0
const SHED_KEEP := 20           # arrows Edmund carries before the oldest fall out of him (the quiver mustn't run dry)


## Edmund's health as a boss: by the round (55x a zombie's that round, at least 8000), capped (user: "round 40 he
## has so much hp I don't think he's killable ... round is a good proxy, we just need to cap his hp").
const EDMUND_HP_MIN := 8000.0
const EDMUND_HP_MAX := 50000.0
func _edmund_hp() -> float:
	return clampf(55.0 * Horde.base_hp(maxi(horde.round, 10)), EDMUND_HP_MIN, EDMUND_HP_MAX)
var cellar: Cellar
var upstairs: Upstairs
var loft: Upstairs              # the Lady chapel's stair up to Anselm's rooms (Upstairs; Study's grille keeps it)
var study: Study                # Anselm's rooms: the grille, his chart, his safe (Study)
var chart_open := false         # his chart of the mere's up on screen (Hud.chart)
var dials_open := false         # the safe's dials are (Hud.safe)
var _study_hp := 0.0            # his health when one of them opened: hit, it shuts
var _flame_t := 0.0
var _ride_off := Vector3.ZERO   # where he stands on the platform as it rides
var _chain_t := 0.0
var _jangle_t := 0.0            # s to the gaoler's keys' next jangle
var keys_open := false          # the organ's keyboard panel's up (Odditron "keys"; Hud.keys)
var _keys_hp := 0.0             # his health when it opened: hit, it shuts
var _gaoler_at := Vector3.INF   # where he last stood on his feet (the cog drops there)
var _cut_set := Vector2(INF, INF)
var _kills := 0                 # kills counted so far (Blood Tithe heals on new ones)
var _wrath_t := 0.0             # Heaven's Wrath: s until it can strike again
var gwave: GravityWave
var _upgrade_sound: AudioStreamPlayer3D   # the last upgrade's strikes (cut short by the next one)
var reached := { "S": true }


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	map_name = _pick_map(args)
	slice = Slice.new()
	if map_name == "hallowmere":
		builder = MapBuilder.build(MapLayout.load_file(HALLOWMERE))
		slice.use_map(builder)
	add_child(slice)
	var model := Slice.load_glb(Slice.DIR + "hunter.glb")
	slice.dress(model)
	rig = HunterRig.new()
	add_child(rig)
	rig.setup(model, slice.meta.rig, float(slice.meta.hunterLeg), slice.meta.bow)
	if ResourceLoader.exists(HUNTER_CLIPS) or FileAccess.file_exists(HUNTER_CLIPS):
		rig.clips = ZombieClips.load_file(HUNTER_CLIPS)   # Mixamo longbow pack (tools/bake_hunter_clips.gd)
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
	Tones.fill(sfx)   # stand-ins for the sounds still waiting on names
	music = Music.new()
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
	weather.space_at = slice.space_at
	weather.heard = sfx.played
	daylight = Daylight.new()
	add_child(daylight)
	weather.daylight = daylight
	sight = Sight.new()
	sight.occlusion = slice.occlusion
	if slice.occlusion and builder:   # buildings marked `known` show from the start (the old passage: user, 2026-12-05)
		for key: String in builder.layout.buildings:
			if bool((builder.layout.buildings[key] as Dictionary).get("known", false)):
				slice.occlusion.opened[key] = true
	gore = Gore.new()
	gore.grid = slice.grid
	add_child(gore)
	combat.gore = gore
	fx = Fx.new()
	add_child(fx)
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
		# before the horde builds nav: shut gates are walls to it
		gates = Gates.new().setup(builder.gates, slice.grid)
		add_child(gates)
		gates.after_open = _gate_opened
		quests = Quests.new().setup(builder.quest, gates, dialogue, sfx)
		add_child(quests)
		workbench = Workbench.new().setup(builder.quest)
		fletcher = Fletcher.new().setup(builder.quest)
		shrine = Shrine.new().setup(builder.quest, gates, dialogue, sfx)
		add_child(shrine)
		if builder.quest.has("odditron"):
			odditron = Odditron.new().setup(builder.quest, sfx)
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
			monk_lock = MonkLock.new().setup(builder.quest, sfx)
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
			study = Study.new().setup(builder.quest, sfx)
			add_child(study)
		if builder.quest.get("lift", {}).has("bell_hook"):
			hand_bell = HandBell.new().setup(builder.quest, sfx)
			add_child(hand_bell)
		if builder.quest.has("mill"):
			mill = Mill.new().setup(builder.quest, sfx)
			mill.has_shovel = func() -> bool: return crafting != null and crafting.parts.get("shovel", "") == "carried"
			add_child(mill)
	horde.setup(slice.grid, slice.world.spawns, Zombie.load_looks(slice), slice.meta.zombie.parts, ZombieClips.load_file())
	if slice.map_meshes and not slice.map_meshes.water_rects.is_empty():
		horde.set_lake(slice.map_meshes.water_rects)
	Ragdoll.on_splash = func(at: Vector3, power: float, small: bool) -> void:
		_splash(at, power, false, small)
	gore.on_water = func(at: Vector3) -> void:
		_splash(Vector3(at.x, LakeGlow.SURFACE, at.z), 0.3, false, true)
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
		shrine.look = ShrineLook.new().setup(builder.quest, shrine.order, fx, effects, sfx)
		add_child(shrine.look)
	if odditron:
		odditron.look = OdditronLook.new().setup(builder.quest, fx, effects, sfx)
		add_child(odditron.look)
		odditron.look.build_hymn(odditron.order)
	if lift:
		lift.on_grid_change = func(r: Rect2) -> void: horde.nav.rebuild_rect(r)
		lift_look = LiftLook.new().setup(lift)
		add_child(lift_look)
		horde.gaoler_beat = lift.data.get("gaoler", {})
	if mill:
		mill.fx = fx
		if odditron and bool(odditron.data.get("handle", {}).get("pond", false)):
			odditron.handle_reachable = mill.drained
	player = Player.new()
	effects.bow = player.bow
	combat.bow = player.bow
	effects.bow_tip = func() -> Vector3:
		return rig.bow_tip() if player.alive and player.weapon == "bow" else Vector3.INF
	var start := START if not builder else Vector3(builder.layout.start.x, 0, builder.layout.start.y)
	player.pos = start
	effects.prewarm(start)   # (the first RIME used to hitch while its ice compiled)
	cam = IsoCamera.new()
	add_child(cam)
	cam.make_current()
	cam.snap(start)
	aim_point = start + Vector3(0, AIM_HEIGHT, -4)
	hud = Hud.new()
	add_child(hud)
	_bow_look()
	hud.set_weapon_model(rig.bow)
	frame_timer = FrameTimer.new()
	add_child(frame_timer)
	_build_debug()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var i := args.find("--shots")
	if i >= 0:
		_demo(args[i + 1] if i + 1 < args.size() else "res://compare/game")
	i = args.find("--combat")
	if i >= 0:
		_combat_demo(args[i + 1] if i + 1 < args.size() else "res://compare/combat")
	i = args.find("--waves")
	if i >= 0:
		_waves_demo(args[i + 1] if i + 1 < args.size() else "res://compare/waves")
	i = args.find("--gore")
	if i >= 0:
		_gore_demo(args[i + 1] if i + 1 < args.size() else "res://compare/gore")
	i = args.find("--blast")
	if i >= 0:
		_blast_demo(args[i + 1] if i + 1 < args.size() else "res://compare/blast")
	i = args.find("--armor")
	if i >= 0:
		_armor_demo(args[i + 1] if i + 1 < args.size() else "res://compare/armor")
	i = args.find("--newpowers")
	if i >= 0:
		_new_powers_demo(args[i + 1] if i + 1 < args.size() else "res://compare/newpowers")
	i = args.find("--powers")
	if i >= 0:
		_powers_demo(args[i + 1] if i + 1 < args.size() else "res://compare/powers")
	i = args.find("--acid")
	if i >= 0:
		_acid_demo(args[i + 1] if i + 1 < args.size() else "res://compare/acid")
	if args.has("--lake-probe"):
		_lake_probe()
	i = args.find("--lurker")
	if i >= 0:
		_lurker_demo(args[i + 1] if i + 1 < args.size() else "res://compare/lurker")
	i = args.find("--perks")
	if i >= 0:
		_perks_demo(args[i + 1] if i + 1 < args.size() else "res://compare/perks")
	i = args.find("--walls")
	if i >= 0:
		_walls_demo(args[i + 1] if i + 1 < args.size() else "res://compare/walls")
	i = args.find("--debug")
	if i >= 0:
		_debug_demo(args[i + 1] if i + 1 < args.size() else "res://compare/debug")
	i = args.find("--horde-perf")
	if i >= 0:
		# optional counts: --horde-perf [zombies] [bodies]
		var nz := int(args[i + 1]) if i + 1 < args.size() and args[i + 1].is_valid_int() else 30
		var nb := int(args[i + 2]) if i + 2 < args.size() and args[i + 2].is_valid_int() else 20
		_horde_perf(nz, nb)
	i = args.find("--weather")
	if i >= 0:
		_weather_demo(args[i + 1] if i + 1 < args.size() else "res://compare/weather")
	if args.has("--no-sight"):
		sight.on = false   # e.g. --horde-perf with and without it
	i = args.find("--sight")
	if i >= 0:
		_sight_demo(args[i + 1] if i + 1 < args.size() else "res://compare/sight")
	i = args.find("--smithy")
	if i >= 0:
		_smithy_demo(args[i + 1] if i + 1 < args.size() else "res://compare/smithy")
	i = args.find("--anim")
	if i >= 0:
		_anim_demo(args[i + 1] if i + 1 < args.size() else "res://compare/anim")
	i = args.find("--odditron")
	if i >= 0 and odditron:
		_odditron_demo(args[i + 1] if i + 1 < args.size() else "res://compare/odditron")
	i = args.find("--lift")
	if i >= 0 and lift:
		_lift_demo(args[i + 1] if i + 1 < args.size() else "res://compare/lift")
	i = args.find("--look")
	if i >= 0:
		_look_demo(args.slice(i + 1))
	i = args.find("--cellar")
	if i >= 0 and cellar:
		_cellar_demo(args[i + 1] if i + 1 < args.size() else "res://compare/cellar")
	i = args.find("--gaoler")
	if i >= 0 and lift:
		_gaoler_demo(args[i + 1] if i + 1 < args.size() else "res://compare/gaoler")
	i = args.find("--mill")
	if i >= 0 and mill:
		_mill_demo(args[i + 1] if i + 1 < args.size() else "res://compare/mill")
	i = args.find("--lab")
	if i >= 0 and lab:
		_lab_demo(args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "res://compare/lab")
	i = args.find("--shrine")
	if i >= 0:
		_shrine_demo(args[i + 1] if i + 1 < args.size() else "res://compare/shrine")
	i = args.find("--tour")
	if i >= 0:
		_tour(args[i + 1] if i + 1 < args.size() else "res://compare/tour")
	i = args.find("--soak")
	if i >= 0:
		var secs := float(args[i + 1]) if i + 1 < args.size() and args[i + 1].is_valid_float() else 90.0
		_soak(secs, args[i + 2] if i + 2 < args.size() else "S", i + 3 < args.size() and args[i + 3] == "shoot")
	if not scripted:
		_intro()


## The map's opening line, if it has one (Dialogue.LINES "<map>_intro"): a beat after he arrives the Ranger
## takes in the place, and the first wave holds until he's done.
func _intro() -> void:
	var id := map_name + "_intro"
	if not Dialogue.LINES.has(id):
		return
	horde.timer = maxf(horde.timer, INTRO_AT + dialogue.length(id))
	await get_tree().create_timer(INTRO_AT).timeout
	if not scripted:
		dialogue.play(id)


## `--map slice|hallowmere`; without it Hallowmere, except for the demos staged in the slice.
static func _pick_map(args: PackedStringArray) -> String:
	var i := args.find("--map")
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	for a: String in SLICE_RUNS:
		if args.has(a):
			return "slice"
	return "hallowmere"


## E: what the quest has here (the smithy's doors, the cart), else buy the gate in reach (web main.js pressE).
func _press_e() -> void:
	if not gates or not player.alive:
		return
	if player.hammer_t >= 0.0:
		return
	var q := quests.near(player.pos) if quests else {}
	if not q.is_empty():
		if q.has("hammer"):   # the sledgehammer's work: out, up, down, and the blow lands as it comes down
			_swing_hammer(q.hammer, q.use)
		else:
			(q.use as Callable).call()
		return
	q = quests.wall_near(player.pos) if quests else {}   # the old passage's bricked ends: no prompt, the hammer or a knock
	if not q.is_empty():
		if quests.has_tool:
			_swing_hammer(quests._gate_mid(q), quests.hit_wall.bind(q, player.pos))
		else:
			quests.hit_wall(q, player.pos)
		return
	if shrine:
		shrine.round = horde.round
	q = shrine.near(player.pos, player.buffs) if shrine else {}
	if not q.is_empty():
		if q.has("cost"):
			if combat.points < int(q.cost):
				hud.popup("NOT ENOUGH POINTS", false, Color("#c96a4a"))
				return
			combat.points -= int(q.cost)
		(q.use as Callable).call()
		return
	q = odditron.near(player.pos, player.weapon, player.bow) if odditron else {}
	if not q.is_empty():
		if q.has("use"):
			if q.has("cost"):
				if combat.points < int(q.cost):
					hud.popup("NOT ENOUGH POINTS", false, Color("#c96a4a"))
					return
				combat.points -= int(q.cost)
			(q.use as Callable).call()
		return   # the crank's held, not pressed (_odditron_frame)
	q = _bell_near()
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = lab.near(player.pos) if lab else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = study.near(player.pos) if study else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = lift.near(player.pos) if lift else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = mill.near(player.pos) if mill else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = cellar.near(player.pos) if cellar else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = crafting.near(player.pos) if crafting else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = offerings.near(player.pos) if offerings else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	q = monk_lock.near(player.pos) if monk_lock else {}
	if not q.is_empty():
		(q.use as Callable).call()
		return
	if workbench and workbench.near(player.pos):
		workbench.open = true
		return
	if fletcher and fletcher.near(player.pos):
		var made := Fletcher.craft(player, combat.points)
		if String(made.error) != "":
			hud.popup(String(made.error), false, Color("#c96a4a"))
			return
		combat.points -= int(made.spent)
		sfx.play("upgrade", player.pos)
		hud.popup("+%d ARROWS" % int(made.made), false, Color("#ffd36b"))
		return
	var g := gates.near(player.pos)
	if g.is_empty() or String(g.get("lock", "")) != "":
		return
	if combat.points < int(g.cost):
		hud.popup("NOT ENOUGH POINTS", false, Color("#c96a4a"))
		return
	combat.points -= gates.buy(g, combat.points)


## A gate came down (bought, or from the debug panel): sight lines catch up, the arrows stuck in it
## go back in the quiver, dust, and the name of whatever opened up.
func _gate_opened(g: Dictionary) -> void:
	slice.occlusion.rebuild_sight()
	if String(g.get("building", "")) != "":
		slice.occlusion.opened[g.building] = true
	var c: Dictionary = g.collider
	var mid := Vector3((float(c.min[0]) + float(c.max[0])) / 2.0, 0.8, (float(c.min[1]) + float(c.max[1])) / 2.0)
	var locked := String(g.get("lock", "")) != ""   # a quest door: the Ranger's line says it, no popup
	for rec: Dictionary in arrows.stuck.duplicate():
		var at: Vector3 = rec.at
		if at.x > float(c.min[0]) - 1.2 and at.x < float(c.max[0]) + 1.2 and at.z > float(c.min[1]) - 1.2 and at.z < float(c.max[1]) + 1.2:
			arrows.consume(rec.node)
			if rec.recoverable:
				player.ammo = mini(player.ammo + 1, int(player.bow.quiver))
	fx.burst(mid, 70, { "colors": "dirt", "speed": 6.0, "up": 3.0, "size": [0.1, 0.3], "life": [0.6, 1.4], "grav": 8.0, "drag": 2.0, "spread": 1.4 })
	cam.shake = minf(MAX_SHAKE, cam.shake + 0.5)
	if locked:
		return
	var fresh := ""
	for k: String in g.between:
		if not reached.has(k):
			reached[k] = true
			fresh = k
	hud.popup(String(builder.layout.areas[fresh].name).to_upper() if fresh != "" else "PATH CLEARED", fresh != "", Hud.GOLD)


func _unhandled_input(e: InputEvent) -> void:
	if scripted:
		return  # demos run on their own; keys typed elsewhere while the window has focus don't count
	if e is InputEventMouseButton and e.pressed:
		if shrine and shrine.use_t >= 0.0:
			# before the shrine: a click on a card chooses it, and nothing else
			if e.button_index == MOUSE_BUTTON_LEFT:
				shrine.choose(hud.card_at(e.position))
			return
		if dials_open:
			# the safe's dials: a click picks one, the wheel turns the one in hand
			if e.button_index == MOUSE_BUTTON_LEFT:
				var d := hud.safe_dial_at(e.position)
				if d >= 0:
					study.sel = d
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
				study.dial(study.sel, 1)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				study.dial(study.sel, -1)
			return
		if chart_open:
			return
		if keys_open and e.button_index == MOUSE_BUTTON_LEFT:
			var k := hud.key_at(e.position)
			if k >= 0:
				odditron.play(k)
				return
		if workbench and workbench.open:
			# the workbench's panel: a click on a stat buys it (the bow doesn't fire)
			var i := hud.bench_row_at(e.position) if e.button_index == MOUSE_BUTTON_LEFT else -1
			if i >= 0:
				_bench_upgrade(Workbench.ORDER[i])
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			fire_pressed = true
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and wheel_t <= 0.0:
			wheel_t = 0.18
			player.select((player.slot + 1) % player.slots.size())
	elif e is InputEventKey and e.pressed and dials_open:
		# the safe's dials: A D (or the arrows) pick one, W S turn it (held, it runs on), E or Enter tries the handle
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
	elif e is InputEventKey and e.pressed and not e.echo and chart_open:
		if e.keycode in [KEY_E, KEY_ESCAPE]:
			chart_open = false
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		if shrine and shrine.use_t >= 0.0:
			var c: int = [KEY_1, KEY_2].find(e.keycode)
			if c >= 0:
				shrine.choose(c)
				return
			if e.keycode in [KEY_E, KEY_Q, KEY_N]:
				return   # held before it: no switching weapons, no calling a wave
		if keys_open:
			# the organ's keyboard: 1-6 play, E or Esc step back (the rest of the keys as ever)
			var n: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6].find(e.keycode)
			if n >= 0:
				odditron.play(n)
				return
			if e.keycode == KEY_ESCAPE or e.keycode == KEY_E:
				keys_open = false
				return
		if workbench and workbench.open:
			# the workbench's panel: 1-5 buy, E or Esc close (the rest of the keys as ever)
			var k: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5].find(e.keycode)
			if k >= 0:
				_bench_upgrade(Workbench.ORDER[k])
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
				_press_e()
			KEY_F:   # the second thing to do here (the shrine: lay an offering)
				if shrine and player.alive:
					shrine.round = horde.round
					var q := shrine.near(player.pos, player.buffs)
					if q.has("alt"):
						(q.alt.use as Callable).call()
			KEY_R:
				if not player.alive:
					get_tree().reload_current_scene()


## A zombie placed by hand (demos): rising out of the ground facing the hunter, or standing.
func spawn_zombie(variant: String, at: Vector3, base_hp: float, rising := true) -> Zombie:
	return horde.spawn_at(variant, at, base_hp, rising, player.pos)


## A zombie's blow lands: knocked back, shake, red flash; at 0 hp he goes down.
func hurt_player(dmg: float, src: Zombie) -> void:
	if not player.alive or player.downed > 0.0 or player.riding:
		return
	var died := player.hurt(dmg, src.pos)
	if player.downed > 0.0:
		slow_t = maxf(slow_t, 0.5)
		hud.flash()
		cam.shake = minf(MAX_SHAKE, cam.shake + 0.6)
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
	cam.shake = minf(MAX_SHAKE, cam.shake + 0.45)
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


## Heaven's Wrath: struck, a gravity wave bursts out of him and throws the dead round him up into the air and
## back; then it needs WRATH_EVERY to come back.
func _wrath() -> void:
	_wrath_t = Buffs.WRATH_EVERY
	_gravity_wave(Buffs.WRATH_R, 1.0)


## A gravity wave out from him reaching `r`: every living zombie in it thrown up and away, limp till it lands
## (Zombie.launch; nearer, harder; the big ones less), or just shoved if it can't fly (frozen, rising); the
## purple ring and the ground heaving (GravityWave), dust and dark sparks blown out, a flash, the boom.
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
	cam.shake = minf(MAX_SHAKE, cam.shake + 0.5)


## Second Rising: up again, a gravity wave throwing the dead round him into the air.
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
	# a click on the debug panel is the panel's; with the workbench open, the mouse is the bench's
	var on_panel := debug.has_point(get_viewport().get_mouse_position()) or (workbench != null and workbench.open) or (shrine != null and shrine.use_t >= 0.0) \
		or chart_open or dials_open
	var k := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var move := Vector2.ZERO
	if chart_open or dials_open:   # (the keys are the chart's or the dials')
		k = Vector2.ZERO
	if k.length() > 0.0:
		k = k.normalized()
		# screen-relative: right and "up the screen", flattened onto the ground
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
		# a point up off the ground is aimed at directly; a ground point at the aim plane above it
		mouse = cam.unproject_position(script_target) if script_target.y > 0.01 else _over(script_target)
	var at_shrine := shrine != null and shrine.use_t >= 0.0
	if not (workbench and workbench.open) and not at_shrine and not chart_open and not dials_open:
		aim_point = _aim(mouse)   # at the bench (or the shrine) he stays facing as he was while the mouse picks
	var want_cursor := debug.visible or (workbench != null and workbench.open) or at_shrine or dials_open
	var mode := Input.MOUSE_MODE_VISIBLE if want_cursor else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mode and not scripted:
		Input.mouse_mode = mode
	var t0 := Time.get_ticks_usec()
	var input := _input_state()
	fire_pressed = false
	var shot := player.update(dt, input, slice.grid)
	if player.events.has("risen"):
		_risen()
	_wrath_t = maxf(0.0, _wrath_t - dt)
	_tithe()
	# the swish peaks ~0.35 s into the swing sound, about when the blade lands (0.3 s in)
	if player.swing_t >= 0.0 and not _swinging:
		sfx.play("machete_swing", player.pos)
	_swinging = player.swing_t >= 0.0
	if shot.has("strike"):
		if combat.melee_strike(player, zombies, slice.grid) > 0:
			cam.shake = minf(MAX_SHAKE, cam.shake + 0.28)
		if shrine and shrine.strike(player.pos, player.facing):
			cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
	elif not shot.is_empty():
		var origin := rig.bow_tip()
		var dir := Player.lead(origin, aim_point, player.aim_yaw(), shot.speed, shot.range)
		if aim_on_zombie and Vector2(aim_point.x - player.pos.x, aim_point.z - player.pos.z).length() < POINT_BLANK:
			# point blank: the bow's tip can be in or past it already, so the arrow leaves from his middle,
			# straight at it
			origin = Vector3(player.pos.x, origin.y, player.pos.z)
			dir = (aim_point - origin).normalized()
		if shot.get("wave", false):
			waves.volley(origin, (aim_point - origin), shot)
			sfx.play("graviton", origin)
		else:
			sfx.shoot(origin, arrows.volley(origin, dir, shot, _aim_arrow.bind(origin, shot), aim_point, aim_part))
		if shot.get("overload", false):   # OVERLOAD's charged shot: a flash off the bow, a crack, sparks
			fx.flash(origin, Color("#fff0a0"), 6.0, 0.25, 9.0)
			fx.burst(origin, 22, { "colors": "spark", "speed": 5.0, "up": 1.0, "size": [0.03, 0.07], "life": [0.15, 0.4], "grav": 6.0 })
			sfx.play("overload_shot", origin)
			cam.shake = minf(MAX_SHAKE, cam.shake + 0.12)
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
	_off_map_shown()
	_hammer_frame(dt)
	if crafting:
		_crafting_frame(dt)
	if monk_lock:
		_monk_lock_frame(dt)
	if lab:
		_lab_frame(dt)
	if mill:
		_mill_frame(dt)
	if quests:
		_quests_frame()
	weather.night_vision = move_toward(weather.night_vision, 1.0 if player.buffs.has("lucy") else 0.0, dt * 0.8)
	rig.pose(dt, player)
	rig.penitent_frame(dt)
	var ph := rig.penitent_head()
	if ph != Vector3.INF and randf() < dt * 7.0:   # the censer: incense and a spark now and then
		fx.spawn(ph + Vector3(0, 0.1, 0), Vector3(randf_range(-0.2, 0.2), 0.6, randf_range(-0.2, 0.2)), randf_range(0.05, 0.1), randf_range(0.8, 1.4),
			Color("#5a6a78") if randf() < 0.7 else Color("#9fe8ff"), -0.3, 1.0, 0.25)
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
	sfx.arrow_events(arrows.update(dt, slice.grid))
	waves.update(dt)
	for item: Variant in horde.zombies:
		if is_instance_valid(item) and not (item as Zombie).armor_fell.is_empty():
			for f: Dictionary in (item as Zombie).armor_fell:
				sfx.play("armor_fall", f.at)
			(item as Zombie).armor_fell.clear()
	sfx.listen(player.pos)
	if player.alive:
		for _k in rig.stepped:   # each foot as it comes down (the gait's own stride, not a fixed distance)
			sfx.step(player.pos, player.sprinting, slice.floor_surface)
	arrows.update_pickup(dt, player)
	bombs.update(dt)
	effects.update(dt)
	_drain_combat()
	t1 = _lap("arrows", t1)
	gore.update(dt)
	fx.update(dt)
	t1 = _lap("gore+fx", t1)
	cam.follow(dt, player.pos, aim_point, 0.0)   # aiming doesn't zoom or lean the view
	_update_sight(dt)
	if slice.lake:
		slice.lake.sfx = sfx
		slice.lake.night = daylight.t < 0.5
	slice.update(dt, player.pos)
	daylight.update(dt)
	for e: Dictionary in daylight.events:
		if e.kind == "nightfall":
			hud.popup("NIGHT FALLS", false, Color("#9fb4ff"))
		else:
			hud.popup("DAYBREAK", false, Hud.GOLD)
	daylight.events.clear()
	weather.update(dt, player.pos, cam.target)
	slice.set_view_globals(cam, player.pos + Vector3(0, 1.1, 0), aim_point, cam.target)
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
		hud.roll.name = String(player.bow.get("title", ""))
	var through := 1.0 - float(horde.left()) / maxf(1.0, float(Horde.round_count(horde.round)))
	hud.dial = Daylight.wheel(horde.round, horde.state == "active", through)
	hud.sky_t = daylight.t
	hud.phase = daylight.phase()
	if horde.hold:
		hud.wave_sub = "WAVES HELD"
	elif horde.state == "break" and horde.timer > 1e6:
		hud.wave_sub = ""
	elif horde.state == "break":
		hud.wave_sub = "%s IN %d · N TO CALL IT" % ["NEXT WAVE" if horde.round > 0 else "FIRST WAVE", ceili(horde.timer)]
	else:
		hud.wave_sub = "%d LEFT" % horde.left()
	hud.slots = player.slots.map(func(id: String) -> String: return Melee.WEAPONS[id].name if Melee.WEAPONS.has(id) else id.to_upper())
	hud.slot = player.slot
	hud.melee_hot = player.alive and player.weapon != "bow" and not Melee.targets(player.pos, player.facing, zombies, null, player.melee).is_empty()
	if gates:
		var q := quests.near(player.pos) if quests and player.alive else {}
		if shrine:
			shrine.round = horde.round
		var sq := shrine.near(player.pos, player.buffs) if shrine and player.alive and q.is_empty() else {}
		if sq.is_empty() and q.is_empty() and odditron and player.alive:
			sq = odditron.near(player.pos, player.weapon, player.bow)
		if keys_open:
			sq = { "prompt": "1 - 6   PLAY      E   STEP BACK", "hold": true }
		var lq := _bell_near() if player.alive and q.is_empty() and sq.is_empty() else {}
		if lq.is_empty() and lab and player.alive and q.is_empty() and sq.is_empty():
			lq = lab.near(player.pos)
		if lq.is_empty() and study and player.alive and q.is_empty() and sq.is_empty():
			lq = study.near(player.pos)
		if chart_open:
			sq = { "prompt": "E   PUT THE CHART DOWN", "hold": true }
		elif dials_open:
			sq = { "prompt": "A D   CHOOSE A DIAL      W S   TURN IT      E   TRY THE HANDLE      ESC   STEP BACK", "hold": true }
		if lq.is_empty() and lift and player.alive and q.is_empty() and sq.is_empty():
			lq = lift.near(player.pos)
		if lq.is_empty() and mill and player.alive and q.is_empty() and sq.is_empty():
			lq = mill.near(player.pos)
		if lq.is_empty() and cellar and player.alive and q.is_empty() and sq.is_empty():
			lq = cellar.near(player.pos)
		if lq.is_empty() and crafting and player.alive and q.is_empty() and sq.is_empty():
			lq = crafting.near(player.pos)
		if lq.is_empty() and offerings and player.alive and q.is_empty() and sq.is_empty():
			lq = offerings.near(player.pos)
		if lq.is_empty() and monk_lock and player.alive and q.is_empty() and sq.is_empty():
			lq = monk_lock.near(player.pos)
		var g := gates.near(player.pos) if player.alive and q.is_empty() and sq.is_empty() and lq.is_empty() else {}
		if String(g.get("lock", "")) != "":
			g = {}
		var at_bench := workbench != null and player.alive and workbench.near(player.pos)
		if workbench and workbench.open and not at_bench:
			workbench.open = false
		hud.bench = _bench_panel() if workbench and workbench.open else {}
		if not q.is_empty():
			hud.prompt = "E   %s" % q.prompt
			hud.prompt_ok = true
		elif at_bench:
			hud.prompt = "CLICK OR 1 - 5   UPGRADE      E   CLOSE" if workbench.open else "E   WORKBENCH"
			hud.prompt_ok = true
		elif fletcher and player.alive and fletcher.near(player.pos):
			var full := player.ammo >= int(player.bow.quiver)
			hud.prompt = "QUIVER FULL" if full else "E   CRAFT ARROWS   %d" % Fletcher.COST
			hud.prompt_ok = not full and combat.points >= Fletcher.COST
		elif not sq.is_empty():
			hud.prompt = (String(sq.prompt) if sq.has("hold") else "E   %s" % sq.prompt) + ("   %d" % int(sq.cost) if sq.has("cost") else "") 				+ ("      F   %s" % sq.alt.prompt if sq.has("alt") else "")
			hud.prompt_ok = not sq.has("cost") or combat.points >= int(sq.cost)
		elif not lq.is_empty():
			hud.prompt = "E   %s" % lq.prompt
			hud.prompt_ok = bool(lq.ok)
		else:
			hud.prompt = "" if g.is_empty() else "E   %s   %d" % [String(g.name).to_upper(), int(g.cost)]
			hud.prompt_ok = g.is_empty() or combat.points >= int(g.cost)
	hud.update(dt, player, cam, aim_point, mouse)
	_lap("hud", t1)
	_perf_frame(delta)


## What the shrine did this frame: hold him while he stands before it, his gift, the vines' leaves, the news.
func _shrine_events() -> void:
	shrine.look.hunter = player.pos
	if shrine.look.shed_cell and slice.occlusion:
		shrine.look.shed_known = slice.occlusion.knows_at(shrine.look.shed_cell.global_position)
	if player.alive:
		shrine.notice(player.pos)
	for e: Dictionary in shrine.events:
		match String(e.kind):
			"use":
				player.locked = true
				var d: Vector3 = shrine.data.shrine.dial
				player.facing = atan2(d.x - player.pos.x, d.z - player.pos.z)
				aim_point = Vector3(d.x, AIM_HEIGHT, d.z)
			"chosen":
				Buffs.grant(player, String(e.id))
				var b: Dictionary = Buffs.LIST[e.id]
				hud.popup(String(b.name).to_upper(), true, Color(String(b.color)))
				if shrine.look:
					shrine.look.set_taint(Buffs.taint(player))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.35)
				debug.refresh()
			"done":
				player.locked = false
			"vines_cut":
				fx.burst(e.at, 30, { "colors": "leaf", "speed": 3.0, "up": 1.5, "size": [0.05, 0.12], "life": [0.6, 1.4], "grav": 4.0, "drag": 2.5 })
			"vines":
				fx.burst(e.at, 140, { "colors": "leaf", "speed": 4.0, "up": 2.0, "size": [0.06, 0.16], "life": [0.8, 1.8],
					"grav": 4.0, "drag": 2.5, "spread": 1.2 })
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
			"cell":
				hud.popup("A STRANGE OBJECT", false, Hud.HOLY)
			"awake":
				hud.popup("THE SHRINE AWAKENS", false, Hud.HOLY)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.3)
	shrine.events.clear()


## The lift this frame: him riding it (held on the deck, the view going down with him, crossing to the
## Undercroft half way with the view kept on him exactly), the world cut away over his head and the room below
## shown as he sinks into it, the light going underground, its chain's rattle, the news.
func _lift_frame(dt: float) -> void:
	_gaoler_frame(dt)
	lift.update(dt)
	for e: Dictionary in lift.events:
		match String(e.kind):
			"took":
				hud.popup(String(e.name), false, Hud.GOLD)
			"dropped":
				hud.popup("SOMETHING FELL FROM HIM", false, Hud.GOLD)
			"fitted":
				hud.popup("FITTED: %s" % ", ".join(e.names), false, Hud.GOLD)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
			"fixed":
				hud.popup("THE LIFT IS MENDED", false, Hud.GOLD)
			"broken":
				hud.popup("MISSING: %s" % ", ".join(e.missing), false, Color("#c96a4a"))
				barks.once("lift_broken", 0.3)
			"door":
				hud.popup("IT NEEDS POWER", false, Color("#6ae8ff"))
			"barred":
				hud.popup("SOMETHING SHIFTS BEHIND IT", false, Color("#c96a4a"))
			"calling":
				hud.popup("THE CHAIN RUNS", false, Hud.GOLD)
			"start":
				if lift.level == "up":
					barks.once("lift_first_ride", 0.8)
				var s := lift.spot(lift.level)
				var h := float(lift.data.half) - 0.45
				_ride_off = Vector3(clampf(player.pos.x - s.x, -h, h), 0, clampf(player.pos.z - s.z, -h, h))
				player.riding = true
				player.locked = true
				player.vel = Vector3.ZERO
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.2)
			"landed":
				player.riding = false
				player.locked = false
				player.pos.y = 0.0
				cam.lift_y = 0.0
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.2)
				if String(e.level) == "down":
					hud.popup(String(builder.layout.buildings[lift.data.down].name).to_upper(), false, Color("#b9a4ff"))
					barks.landed_below(player.pos)
	lift.events.clear()
	if lift.riding():
		var p := lift.at() + _ride_off
		var jump := Vector3(p.x - player.pos.x, 0, p.z - player.pos.z)
		if jump.length() > 20.0:   # the switch half way: the view goes with him, to the metre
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
	slice.area_dim[String(lift.data.down)] = lift.reveal()
	if slice.lake:
		slice.lake.visible = lift.under() < 0.01
	if slice.occlusion:
		for id: String in lift.data.parts:
			lift_look.known[id] = slice.occlusion.knows_at(lift.data.parts[id].at)
	lift_look.update(dt)


## The cellar stairs: black while he goes down or up them, moved below or back to the doors while it's black,
## the light underground while he's down there.
func _cellar_frame(dt: float) -> void:
	cellar.powered = mill != null and mill.powered()
	# below or not by where he is, not by how he got there: the old passage joins the cellar and the Undercroft,
	# so he can go down by one and come up by the other
	var down_here := _underground(player.pos)
	if not cellar.busy():
		cellar.below = down_here
		if player.alive and not player.locked:   # walking into the open doors, or into the stair from its foot
			var to := cellar.walk_in(player.pos, Vector2(player.vel.x, player.vel.z))
			if to != "":
				cellar.go(to, player.pos)
	var was := player.pos
	cellar.update(dt)
	slice.area_dim[Cellar.PIPE] = cellar.glow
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
				if String(e.to) == "down":
					hud.popup(String(builder.layout.buildings[cellar.data.in].name).to_upper(), false, Color("#b9a4ff"))
			"landed":
				player.locked = false
				player.walked = false
				player.pos.y = 0.0
	cellar.events.clear()
	if cellar.busy():   # on the stair: walked there, his legs going, turning to face the way he goes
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


## A stair up to a floor off the map (Upstairs: the inn's back stair, the Lady chapel's to Anselm's rooms): walked
## like the cellar's, black for a blink at the swap, moved up or down then. The Lady chapel's only once Study's
## grille is open.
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
				if String(e.to) == "up":
					hud.popup(String(builder.layout.buildings[u.data.in].name).to_upper(), false, Color("#e0b080"))
					if u != loft:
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
	for z: Zombie in horde.zombies:   # a resident waits in its room while he's out of its building
		if z.resident != "":
			z.dormant = here != z.resident


## The buildings off the map that must not be seen before their time (Slice.show_area): the old passage till a bricked
## end of it's broken; Anselm's laboratory till its door opens; his rooms over the chapel only while he's up there (or on the stair to them), and while he is, the
## Undercroft's side of things isn't drawn (it lies to the west of them, in the camera's sight).
func _off_map_shown() -> void:
	if builder == null or slice == null:
		return
	var up := false
	if study and builder.layout.buildings.has("A"):
		up = builder.layout.area_at(player.pos.x, player.pos.z) == "A" or (loft != null and loft.busy())
		slice.show_area("A", up)
		study.rooms_visible(up)
	for k: String in ["U", "D"]:
		if builder.layout.buildings.has(k):
			slice.show_area(k, not up)
	if builder.layout.buildings.has("P"):   # the old passage: not there at all till one of its bricked ends comes down
		var broken := quests != null and quests.bricks.any(func(g: Dictionary) -> bool: return bool(g.open))
		slice.show_area("P", broken and not up)
	if lab and builder.layout.buildings.has("X"):
		slice.show_area("X", lab.state != "sealed" and not up)   # (Lab's own things go with it: Game._lab_frame)


## Anselm's rooms (Study): his keys from the lab open the grille on the stair; his chart up on screen; the safe's
## dials; the safe opened, the cage key's in it (Lab). The chart and the dials shut if he's hit.
func _study_frame(dt: float) -> void:
	study.has_keys = lab != null and lab.items.get("ring", "") == "carried"
	study.update(dt)
	for e: Dictionary in study.events:
		match String(e.kind):
			"grille":
				if lab:
					lab.items.ring = "given"
				hud.popup("THE GRILLE SWINGS BACK", false, Hud.GOLD)
			"chart":
				chart_open = true
				_study_hp = player.hp
			"dials":
				dials_open = true
				_study_hp = player.hp
			"wrong":
				hud.popup("THE HANDLE WON'T TURN", false, Color("#c96a4a"))
			"opened":
				dials_open = false
				if lab:
					lab.reveal("key")
				hud.popup("THE SAFE SWINGS OPEN", false, Hud.GOLD)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
	study.events.clear()
	if (chart_open or dials_open) and (not player.alive or player.hp < _study_hp - 0.01):
		chart_open = false
		dials_open = false
	if chart_open or dials_open:
		_study_hp = maxf(_study_hp, player.hp)
		player.vel = Vector3.ZERO
	hud.chart = study.plan if chart_open else {}
	hud.safe = { "dials": study.dials.duplicate(), "sel": study.sel } if dials_open else {}


## The smith (Smith), in his room upstairs: raised the first time the hunter comes up the back stair, standing (not
## out of the floor), facing his door; tough, no part of any wave, and once killed gone for good.
var _smith_raised := false


func _raise_smith() -> void:
	var sd: Dictionary = builder.quest.get("smith", {})
	if _smith_raised or sd.is_empty():
		return
	_smith_raised = true
	var z := horde.spawn_at("brute", sd.at, Horde.wave_hp(maxi(horde.round, 3)) * 3.0, false, sd.face)
	z.resident = String(sd.in)
	Smith.dress(z)


## The sledgehammer: he turns to `at`, pulls it off his back, swings it up over his head and brings it down;
## `blow` lands on the downswing (HAMMER_HIT), then he puts it away. Held still the while (HunterRig draws it).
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
	if t0 < HAMMER_HIT - 0.16 and player.hammer_t >= HAMMER_HIT - 0.16:   # the downswing's rush
		sfx.play("machete_swing", player.pos, -2.0)
	if t0 < HAMMER_HIT and player.hammer_t >= HAMMER_HIT and _hammer_blow.is_valid():
		_hammer_blow.call()
		_hammer_blow = Callable()
		cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
	if player.hammer_t >= HAMMER_T:
		player.hammer_t = -1.0
		player.locked = false


## Whether a point's in a building under the ground (the Undercroft, the cellar, the passage between).
func _underground(p: Vector3) -> bool:
	var a := builder.layout.area_at(p.x, p.z)
	return a != "" and bool((builder.layout.buildings.get(a, {}) as Dictionary).get("under", false))


## What E does at the gaoler's bell's hook ({} if nothing there).
func _bell_near() -> Dictionary:
	if hand_bell == null or crafting == null:
		return {}
	return hand_bell.near(player.pos, crafting.parts.get("bell", "") == "carried", horde.round)


## The gaoler (Gaoler): whether the horde should raise him, his keys jangling as he walks, and the cog down
## where he fell once he's dead. Lost and recycled (freed on his feet), he keeps it, and rises again.
func _gaoler_frame(dt: float) -> void:
	horde.gaoler_wanted = lift.held()
	if hand_bell:
		for e: Dictionary in hand_bell.events:
			match String(e.kind):
				"hung":
					crafting.parts["bell"] = "used"
					hud.popup("THE BELL HANGS BY HIS DESK", false, Hud.GOLD)
				"rung":
					if lift.held():
						horde.gaoler_called = true
						get_tree().create_timer(1.4).timeout.connect(func() -> void:
							sfx.play("keys_jangle", player.pos + Vector3(14, 1, -10), -6.0)
							hud.popup("SOMETHING ANSWERS", false, Color("#c9b07a"))
							barks.once("gaoler_bell", 1.1))
					else:
						get_tree().create_timer(1.4).timeout.connect(func() -> void:
							hud.popup("NOBODY ANSWERS", false, Color(0.8, 0.8, 0.8)))
		hand_bell.events.clear()
	var g := horde.gaoler
	if g == null or not is_instance_valid(g):
		return   # (his death and the cog: Horde's gaoler_killed, _update_zombies)
	if g.alive:
		if g.rise <= 0.0 and slice.grid.is_clear(g.pos.x, g.pos.z, 0.3):
			_gaoler_at = g.pos
		_jangle_t -= dt
		if _jangle_t <= 0.0 and g.rise <= 0.0 and g.fade_t < 0.0 and g.patrol_wait <= 0.0:
			_jangle_t = randf_range(0.25, 0.6) if randf() < Gaoler.JANGLE_AGAIN else randf_range(Gaoler.JANGLE_EVERY[0], Gaoler.JANGLE_EVERY[1])
			sfx.play("keys_jangle", g.pos + Vector3(0, 0.9, 0))


## Where the cog lands when he's killed at `at`: there if it's open ground, else the nearest open spot round it,
## else the last open spot he walked.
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


## The Ranger's asides this frame (Barks): kills (his quips; the first of the night), the night's dead close
## for the first time, and the dark below without the lantern.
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


## The bench and the lantern's parts this frame: what happened, the parts shown once their rooms are known,
## the lantern on his belt once made (and off him if he's died).
func _crafting_frame(dt: float) -> void:
	for e: Dictionary in crafting.events:
		match String(e.kind):
			"took":
				hud.popup(String(e.name), false, Hud.GOLD)
			"wanting":
				hud.popup("WANTS  " + "  ·  ".join(e.missing), false, Color("#c96a4a"))
			"built":
				hud.popup(String(e.name), false, Hud.GOLD)
				if String(e.id) == "lantern":
					player.lantern = true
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


## What he carries for the HUD's panel: keys and tools while they're still to be used, the parts he's picked
## up. A built thing's parts are gone (Crafting "used"), and the lantern is his, not carried.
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
	if crafting:
		for id: String in crafting.parts:
			if crafting.parts[id] == "carried":
				out.append({ "name": String(crafting.data.parts[id].name), "color": Color("#c9a86a") })
	if lift:
		for id: String in lift.parts:
			if lift.parts[id] == "carried":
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


## Anselm's laboratory and Brother Edmund (Lab, Edmund): the door, his things, the pylons, the cage, his turning,
## the fight, the end. Before he's the boss he isn't in the horde (arrows pass him by): he's moved here.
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
		edmund.shake = func(k: float) -> void: cam.shake = minf(MAX_SHAKE, cam.shake + k)
	if edmund == null:
		return
	var zv := is_instance_valid(edmund.z)
	# none of it shows till he knows the room (from the antechamber the camera sees over the wall into it)
	var known := slice.occlusion == null or lab.state != "sealed" and slice.occlusion.knows_at(lab.data.font)
	lab.visible = known
	edmund.visible = known
	if zv and edmund.mode != "boss":
		edmund.z.visible = known
	if zv and edmund.mode in ["caged", "out", "turning"]:   # (not in the horde yet: moved here)
		edmund.z.update(dt, { "player": player, "grid": slice.grid, "hurt_player": hurt_player, "others": [] })
	var feed := edmund.chest() if zv and edmund.mode in ["out", "turning", "boss"] else Vector3.INF
	lab.update(dt, player.pos, feed)
	for e: Dictionary in lab.events:
		match String(e.kind):
			"say":
				dialogue.play(String(e.line))
				_lab_lines.clear()
			"say_after":
				_lab_lines.append(String(e.line))
			"door":
				hud.popup("THE BAR GIVES", false, Hud.GOLD)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.4)
				fx.burst(lab.data.door_at + Vector3(0, 1.5, 0), 30, { "colors": "smoke", "speed": 1.5, "up": 0.8, "size": [0.2, 0.5], "life": [1.0, 2.0], "grav": -0.2 })
			"took":
				if String(e.id) == "penitent":   # his flail: into the melee slot, in hand if a blade was
					lab.items.penitent = "given"
					player.slots[1] = "penitent"
					player.melee = Melee.create("penitent")
					if player.slot == 1:
						player.weapon = "penitent"
					sfx.play("upgrade", player.pos)
					hud.popup("THE PENITENT", true, Color("#7fe8ff"))
				else:
					hud.popup(String(e.name), false, Hud.GOLD)
			"given":
				if edmund:
					edmund.drink()
			"tank":   # a cracked tank: what was in it is out
				var lz := horde.spawn_at("lurker", e.at, Horde.wave_hp(maxi(horde.round, 1)), false, lab.data.font)
				lz.resident = "X"
			"trapped":   # the door slams behind him: out of its way if he's in it
				hud.popup("THE DOOR SLAMS SHUT", true, Color("#ff5a4a"))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.5)
				if not slice.grid.is_clear(player.pos.x, player.pos.z, 0.3):
					var d: Vector3 = lab.data.door_at
					player.pos = Vector3(d.x - 1.6, 0, clampf(player.pos.z, d.z - 1.5, d.z + 1.5))
					player.vel = Vector3.ZERO
			"released":
				hud.popup("THE DOOR GRINDS OPEN", false, Hud.GOLD)
			"power_cut":
				hud.popup("THE BARS GO DEAD", false, Color("#5ff2e0"))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.15)
			"shocked":
				if zv:
					hurt_player(float(e.dmg), edmund.z)
			"woke":
				hud.popup("THE PILLARS WAKE", true, Color("#5ff2e0"))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.5)
			"pylon":
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.3)
				if bool(e.rammed):
					hud.popup("HE BROKE A PYLON", false, Color("#5ff2e0"))
			"freed":
				var c: Vector3 = lab.data.cage
				var f: Vector3 = lab.data.font
				edmund.release(c + (f - c).normalized() * 3.2)
				_lab_lines.clear()
			"pain":
				edmund.pain()
				hud.popup("HE FEELS IT", true, Color("#ff5a6e"))
			"pain_end":
				hud.popup("THE PYLONS WAKE", false, Color("#5ff2e0"))
			"burn":
				if zv:
					hurt_player(float(e.dmg), edmund.z)
	lab.events.clear()
	for e: Dictionary in edmund.events:
		match String(e.kind):
			"say":
				dialogue.play(String(e.line))
			"taken":
				if edmund.mode == "out":
					edmund.turn(_edmund_hp())
					horde.hold = true
					music.boss()
			"goo":   # a tank burst over him: it hurts, the pylons or no
				if zv and edmund.z.alive:
					var keep := edmund.z.dmg_in
					edmund.z.dmg_in = 1.0
					combat.hurt(edmund.z, edmund.z.max_hp * float(e.k), Vector3.FORWARD, 0.6, { "quiet": true })
					if is_instance_valid(edmund.z):
						edmund.z.dmg_in = keep
					hud.popup("THE GOO BURNS HIM", false, Color("#7fd06a"))
					cam.shake = minf(MAX_SHAKE, cam.shake + 0.4)
			"boss":
				lab.start_fight()
				horde.zombies.append(edmund.z)
				hud.popup("EDMUND, THE UNFEELING", true, Color("#5ff2e0"))
	edmund.events.clear()
	var drinking := edmund.drink_t >= 0.0
	if dialogue.line == "" and not _lab_lines.is_empty() and not drinking:   # (what he says on the ale waits till it's down)
		dialogue.play(String(_lab_lines.pop_front()))
	var rl := lab.ramble(dt, player.pos, dialogue.line == "" and _lab_lines.is_empty())
	if rl != "":
		dialogue.play(rl)
	if zv and edmund.mode == "boss" and edmund.z.alive:   # past SHED_KEEP arrows in him, the oldest fall out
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
		hud.popup("BROTHER EDMUND IS AT PEACE", true, Hud.GOLD)
		dialogue.play("edmund_death")
	hud.boss = { "name": "EDMUND, THE UNFEELING", "k": edmund.z.hp / edmund.z.max_hp, "fed": lab.fed() > 0 } \
		if edmund.mode == "boss" and zv and edmund.z.alive else {}


## The four brothers before the sealed door (MonkLock): their turning, a coffin's sign looked at (shown large), the
## lock giving.
func _monk_lock_frame(dt: float) -> void:
	if lift:
		lift.coded = true
	monk_lock.update(dt)
	for e: Dictionary in monk_lock.events:
		match String(e.kind):
			"clue":
				hud.clue = { "sym": String(e.sym), "n": 0, "t": 0.0 }
			"solved":
				hud.popup("THE LOCK GIVES", false, Hud.GOLD)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.25)
	monk_lock.events.clear()


## The sledgehammer shows once seen; its pick-up and the ferryman's padlock, said.
func _quests_frame() -> void:
	if slice.occlusion and not quests.tool.is_empty() and not quests.tool_known:
		quests.tool_known = slice.occlusion.knows_at(quests.tool.at)
	for e: Dictionary in quests.events:
		match String(e.kind):
			"tool":
				hud.popup("A " + String(e.name), false, Hud.GOLD)
			"padlocked":
				hud.popup("PADLOCKED  ·  IT MIGHT BREAK", false, Color("#c96a4a"))
			"broke":   # the bricks come down: dust, a shake, and nothing said
				var at: Vector3 = e.at
				fx.burst(at, 26, { "colors": "stone", "speed": 3.5, "up": 1.2, "size": [0.04, 0.12], "life": [0.4, 0.9], "grav": 9.0 })
				fx.burst(at + (e.push as Vector3) * 0.6, 22, { "colors": "smoke", "speed": 1.2, "up": 0.6, "size": [0.2, 0.5], "life": [0.9, 1.8], "grav": -0.3 })
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.35)
			"knock":
				fx.burst(e.at, 4, { "colors": "smoke", "speed": 0.4, "up": 0.2, "size": [0.05, 0.1], "life": [0.4, 0.8], "grav": 0.5 })
			"smashed":
				hud.popup("THE PADLOCK GIVES", false, Hud.GOLD)
				fx.burst(e.at, 18, { "colors": "spark", "speed": 4.0, "up": 1.5, "size": [0.03, 0.07], "life": [0.2, 0.5], "grav": 9.0 })
	quests.events.clear()


## The mill this frame: its wheel, the news, and its power to the organ and the sealed door.
func _mill_frame(dt: float) -> void:
	mill.hunter = player.pos
	if slice.occlusion and not (mill.data.get("key", {}) as Dictionary).is_empty():
		mill.key_known = slice.occlusion.knows_at(mill.data.key.at)
	mill.update(dt)
	for e: Dictionary in mill.events:
		match String(e.kind):
			"key":
				hud.popup("AN IRON KEY", false, Hud.GOLD)
				var read := dialogue.heard.has("register_cells")
				barks.said["key_unread" if read else "key_read"] = true
				barks.once("key_read" if read else "key_unread", 0.8)
			"chained":
				hud.popup("CHAINED AND LOCKED", false, Color("#c96a4a"))
			"sluice":
				hud.popup("THE FLOODGATE OPENS", false, Hud.GOLD)
				if not mill.hatch_open:
					get_tree().create_timer(2.5).timeout.connect(func() -> void:
						if not mill.hatch_open:
							hud.popup("THE WATER RUNS PAST THE WHEEL  ·  ITS HATCH IS SHUT", false, Color("#c9b07a")))
			"drained":
				hud.popup("THE POND RUNS DRY", false, Hud.GOLD)
			"dry":
				hud.popup("NOTHING COMES  ·  THE RACE IS DRY", false, Color("#c96a4a"))
			"hatch":
				hud.popup("THE RACE TURNS ONTO THE WHEEL", false, Hud.GOLD)
			"strain":
				if player.pos.distance_to(mill.data.wheel) < 20.0:
					cam.shake = minf(MAX_SHAKE, cam.shake + 0.05)
			"wedged":
				hud.popup("IT WON'T BUDGE BY HAND", false, Color("#c96a4a"))
				barks.once("stone_no_shovel", 0.3)
			"stone":
				hud.popup("THE STONE COMES FREE", false, Hud.GOLD)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.1)
			"log":
				hud.popup("THE LOG BREAKS FREE", false, Hud.GOLD)
			"belt":
				hud.popup("THE BELT IS ON", false, Hud.GOLD)
			"turning":
				hud.popup("THE WHEEL TURNS", false, Hud.GOLD)
			"powered":
				hud.popup("THE ENGINE WAKES", false, Color("#6ae8ff"))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.2)
	mill.events.clear()
	if odditron:
		odditron.powered = mill.powered()
	if lift:
		lift.powered = mill.powered()


## The Odditron this frame: the crank turned while E is held at it, where the bow is, the dark rooms, the news.
func _odditron_frame(dt: float) -> void:
	var lk := odditron.look
	lk.hunter = player.pos
	lk.hand = rig.bow_tip() if not rig.bow_away else player.pos + Vector3(0, 1.3, 0)
	if slice.occlusion:
		lk.known = slice.occlusion.knows_at(odditron.data.orb)
		lk.handle_known = slice.occlusion.knows_at(odditron.data.handle.at) and odditron.handle_reachable.call()
	var at_crank := player.alive and odditron.near(player.pos, player.weapon, player.bow).has("hold")
	var held := at_crank and (scripted_crank or (not scripted and Input.is_key_pressed(KEY_E)))
	odditron.crank(dt, held)
	if held:
		var sp: Vector3 = odditron.data.organ.spindle
		player.facing = atan2(sp.x - player.pos.x, sp.z - player.pos.z)
	if keys_open and (not player.alive or player.hp < _keys_hp - 0.01 or not odditron.at_keys(player.pos) or odditron.state != "ready"):
		keys_open = false
	if keys_open:
		_keys_hp = maxf(_keys_hp, player.hp)   # (healing doesn't count; only a hit does)
	hud.keys = { "lit": lk.key_lit, "notes": Odditron.NOTES.size() } if keys_open else {}
	for e: Dictionary in odditron.events:
		match String(e.kind):
			"handle":
				hud.popup("AN IRON HANDLE", false, Hud.GOLD)
			"fitted":
				hud.popup("IT FITS THE ORGAN", false, Hud.GOLD)
			"charged":
				keys_open = false
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.25)
			"organ_ready":
				hud.popup("THE ORGAN IS READY", false, Color("#6ae8ff"))
			"keys":
				keys_open = true
				_keys_hp = player.hp
			"ebbed":
				keys_open = false
				hud.popup("THE ORGAN FALLS SILENT", false, Color("#c96a4a"))
			"sour":
				keys_open = false
				hud.popup("THE ORGAN SOURS", false, Color("#c96a4a"))
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.2)
			"starved":
				hud.popup("IT NEEDS POWER", false, Color("#6ae8ff"))
			"awake":
				hud.popup("THE RELIC AWAKENS", false, Hud.HOLY)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.3)
				if slice.lake:
					slice.lake.surge()
			"take":
				lk.set_weapon(rig.bow)
				lk.hand = rig.bow_tip()
				lk.take()
				player.select(1)
				player.slots[0] = ""
				rig.bow_away = true
			"granted":
				# its name's over the altar already (Hud.roll): no popup on top of it
				Bow.grant_perk(player.bow, String(e.id))
				player.refill()
				_rename_bow()
				_bow_look()
				lk.dress_copy(player.bow.perks, hash(String(player.bow.title)), fx)
				cam.shake = minf(MAX_SHAKE, cam.shake + 0.3)
				debug.refresh()
			"returned":
				player.slots[0] = "bow"
				rig.bow_away = false
				if String(player.bow.get("title", "")) != "":
					hud.popup(String(player.bow.title).to_upper(), true, hud.bow_title_color)
				if player.alive:
					player.select(0)
	odditron.events.clear()


## Blood Tithe: each kill gives back some health.
func _tithe() -> void:
	var k: int = combat.stats.kills
	if k > _kills and player.alive and player.buffs.has("tithe"):
		player.hp = minf(player.max_hp, player.hp + Buffs.TITHE * (k - _kills))
	if k > _kills and player.alive and player.bow.get("reaper", false):
		_reap(k - _kills)
	combat.kill_spots.clear()
	_kills = k


## REAPER: an arrow back for each kill, or a cell with RIFT, its soul a few red motes flying from the body
## to his quiver.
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
	# three to a row where the labels are short: the panel has to fit an 800 px window, map section and all
	debug.heading("TOGGLES", "", 3)
	debug.toggle("God mode", func() -> bool: return player.god, func(on: bool) -> void: player.god = on)
	debug.toggle("Endless arrows", func() -> bool: return player.infinite_ammo, _set_unlimited)
	debug.toggle("Hold waves", func() -> bool: return horde.hold, func(on: bool) -> void: horde.hold = on)
	debug.toggle("Music", func() -> bool: return music.on, music.set_on)
	debug.toggle("4-layer blast", func() -> bool: return sfx.layered_blasts, func(on: bool) -> void: sfx.layered_blasts = on)
	# the hour, round day, dusk, night (in the toggles' spare slot: a section of its own didn't fit)
	debug.live_action(func() -> String: return "Time: " + daylight.phase().capitalize(), func() -> void:
		daylight.set_time(0.5 if daylight.t > 0.75 else 0.0 if daylight.t > 0.25 else 1.0))
	debug.action("Lake surge", func() -> void:
		if slice.lake:
			slice.lake.surge())
	debug.toggle("Sight", func() -> bool: return sight.on, func(on: bool) -> void: sight.on = on)
	debug.toggle("Sight fade", func() -> bool: return sight.fade, func(on: bool) -> void: sight.fade = on)
	# the Mixamo Pro Longbow Pack over his whole body, or the old procedural body (to compare)
	debug.toggle("Mixamo anims", func() -> bool: return rig.use_clips and rig.clips != null, func(on: bool) -> void: rig.use_clips = on)
	# until the Odditron and the tool bench are in the world, the bow is built here
	debug.heading("BOW PERKS", "one element; powder / rift: one; splinter / trinity: one; graviton: no rift, homing, powder", 3)
	for id: String in Bow.PERKS:
		debug.toggle(String(Bow.PERKS[id].name).capitalize(), func() -> bool: return Bow.has_perk(player.bow, id), _set_perk.bind(id))
		if Bow.PERKS[id].get("excl", "") == "element" or Bow.PERKS[id].has("plus"):   # its + (bought twice)
			debug.toggle(String(Bow.PERKS[id].name).capitalize() + " +",
				func() -> bool: return (player.bow.get("perks", []) as Array).count(id) >= 2, _set_perk_plus.bind(id))
	debug.heading("WORKBENCH", "free here")
	for key: String in Workbench.ORDER:
		debug.live_action(_bench_label.bind(key), _bench_buy.bind(key))
	debug.live_action(func() -> String: return "Reset bow", _bench_reset)
	debug.heading("BUFFS", "the shrine's gifts", 4)
	for id: String in Buffs.LIST:
		debug.toggle(id.capitalize(), func() -> bool: return player.buffs.has(id), _set_buff.bind(id))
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
				crafting.give_all())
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
		debug.action("Lab: go in", func() -> void:   # the lock, the power, the door, and him stood before the cage
			_dbg_lab_in(false))
		debug.action("Lab: free Edmund", func() -> void:   # in, the ale, the switch, the key: the cage opens, he walks out, the pillars wake, he turns
			_dbg_lab_in(true)
			lab.unlock())
		debug.action("Lab: boss now", func() -> void:   # in, and he's turning already (no talk)
			_dbg_lab_in(true)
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
		debug.action("Study: go up", func() -> void:   # Anselm's keys taken, the grille open, him up in the study before the safe
			if study == null:
				return
			if lab:
				lab.items.ring = "given"
			study.grille_open = true
			study._grille_t = 0.0
			player.pos = (study.data.at as Vector3) + Vector3(0, 0, -1.4)
			player.vel = Vector3.ZERO
			cam.snap(player.pos))
		debug.action("Study: the combination", func() -> void:   # (said, for testing)
			if study:
				hud.popup("SAFE  %d · %d · %d" % study.combo, false, Hud.GOLD))
		debug.action("Lab: pylons down", func() -> void:
			for i in lab.pylons.size():
				lab.overload(i))
		debug.action("Lab: wound Edmund", func() -> void:
			if edmund and edmund.mode == "boss" and is_instance_valid(edmund.z) and edmund.z.alive:
				var keep := edmund.z.dmg_in
				edmund.z.dmg_in = 1.0
				combat.hurt(edmund.z, edmund.z.max_hp * 0.2, Vector3.FORWARD, 0.5, { "quiet": true })
				if is_instance_valid(edmund.z):
					edmund.z.dmg_in = keep)
	debug.action("Ragdolls", _dbg_ragdolls)
	debug.action("Sink bodies", func() -> void:
		for item: Variant in corpses.list:
			var rd: Ragdoll = item as Ragdoll if is_instance_valid(item) else null
			if rd and rd.sinking <= 0.0:
				rd.start_sink())
	debug.heading("PERF", "ms per frame")
	debug.readout()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


## Debug: into Anselm's laboratory: the four brothers set, the mill run, the door open, and him put in the room
## before Edmund's cage (south-east of it, facing it). `gifts`: his three things given too (he's told how).
func _dbg_lab_in(gifts: bool) -> void:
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
	if gifts and lab.state in ["open", "asking"]:   # the ale given, the switch thrown, the key in hand
		lab.met = true
		lab.state = "asking"
		lab.take("stout")
		lab.give("stout")
		lab.cut_power()
		lab.reveal("key")
		lab.take("key")
		lab.events.clear()   # (no lines: straight on)


## Debug: a buff on or off.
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


## Debug: a bow perk on or off (EMBER and RIME replace each other).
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


## Debug: a perk's + on (granting it first if need be) or off (back to the one).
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


func _bench_label(key: String) -> String:
	return "%s %d/%d" % [Bow.STATS[key].name, Bow.rank_of(player.bow, key), Bow.MAX_RANK]


## Debug: the next rank of a stat, free. A bigger quiver comes filled (web BenchUI.buy).
func _bench_buy(key: String) -> void:
	var desc := Bow.rank_desc(player.bow, key)
	var before := int(player.bow.quiver)
	if Bow.buy(player.bow, key).is_empty():
		hud.popup(String(Bow.STATS[key].name).to_upper() + " MAXED", false, Hud.GOLD)
		return
	player.ammo += maxi(0, int(player.bow.quiver) - before)
	hud.popup("%s %d · %s" % [String(Bow.STATS[key].name).to_upper(), Bow.rank_of(player.bow, key), desc.to_upper()], false, Hud.GOLD)
	_upgrade_strikes()
	debug.refresh()


## The workbench: a rank of `key` on the weapon in hand, for points. A bigger quiver comes filled.
func _bench_upgrade(key: String) -> void:
	if player.weapon != "bow":
		return   # only the bow upgrades so far (the panel says so)
	var desc := Bow.rank_desc(player.bow, key)
	var r := Workbench.upgrade(player.bow, key, combat.points)
	if r.error != "":
		hud.popup(String(r.error), false, Color("#c96a4a"))
		return
	combat.points -= int(r.spent)
	player.refill()
	hud.popup("%s %d · %s" % [String(Bow.STATS[key].name).to_upper(), Bow.rank_of(player.bow, key), desc.to_upper()], false, Hud.GOLD)
	_upgrade_strikes()


## A rank bought: the upgrade's strikes and its chime. Ranks bought in a row start the strikes over rather
## than pile them up (they run 2 s), and chime once each; the pool player is only stopped while it's still
## playing the strikes.
func _upgrade_strikes() -> void:
	var p := _upgrade_sound
	if p and is_instance_valid(p) and p.playing and p.stream in sfx.streams.get("upgrade", []):
		p.stop()
	_upgrade_sound = sfx.play("upgrade", player.pos)


## What the workbench's panel shows: the weapon, its level, the next price, each stat's rank and next step.
func _bench_panel() -> Dictionary:
	var rows: Array = []
	for key: String in Workbench.ORDER:
		rows.append({ "name": Bow.STATS[key].name, "rank": Bow.rank_of(player.bow, key), "desc": Bow.rank_desc(player.bow, key) })
	var titled := String(player.bow.get("title", ""))
	var name_ := (titled if titled != "" else Bow.NAME) if player.weapon == "bow" else String(Melee.WEAPONS.get(player.weapon, {}).get("name", player.weapon))
	return { "weapon": player.weapon, "name": name_, "level": Bow.level(player.bow), "max": Bow.MAX_LEVEL, "cost": Bow.cost(player.bow),
		"points": combat.points, "rows": rows }


## The bow's looks from its powers (BowAura: on it in his hands and slung on his back) and its name on the HUD.
## The slung bow's mesh lies with its limbs along Y and its belly to -Z (the held bow's: limbs along Z, belly
## to +Y), 0.63 m a limb to the held one's 0.67: the aura on it is turned and shrunk to match.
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


## A RIFT beam has ended against something: a hard flash of its light and a spray of sparks.
func _beam_end(point: Vector3, color: Color) -> void:
	if fx == null:
		return
	fx.flash(point + Vector3(0, 0.2, 0), color, 3.0, 0.18, 6.0)
	for k in 14:
		var d := Gore.rand_dir()
		fx.spawn(point, d * randf_range(2.0, 6.0) + Vector3(0, 1.0, 0), randf_range(0.03, 0.06), randf_range(0.12, 0.3),
			color.lightened(0.3) if k % 3 == 0 else color, 4.0, 3.0)


## A new name for the bow, from its powers (BowNames): each time it's given one.
func _rename_bow() -> void:
	var ps: Array = player.bow.get("perks", [])
	player.bow.title = BowNames.make(ps, randf, String(player.bow.get("title", ""))) if not ps.is_empty() else ""


## Debug: back to the plain bow (no ranks, no perks).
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


## A clear spot about `dist` m out toward where he's aiming (nothing solid within 0.7 m).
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


## Time since `from` (µs ticks) into perf[name] (smoothed); returns now.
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


## Line of sight (Sight): which zombies are drawn, the rooms he sees into (Occlusion), and the dim
## outside his cone (the shaders), all from where he faces.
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


## Where the cursor aims: the zombie part under it, else a torso within 38 px (aim assist), else the
## aim plane.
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
		# a lit capacitor under the cursor: aim up at it
		var o := cam.project_ray_origin(mouse)
		var on := lab.cap_under(o, o + cam.project_ray_normal(mouse) * 200.0)
		if on != Vector3.INF:
			return on
	if mill and not mill.log_out:
		# the log jammed up on the mill wheel: the cursor on it aims up at it, not along the ground
		var o := cam.project_ray_origin(mouse)
		var on := mill.log_under(o, o + cam.project_ray_normal(mouse) * 200.0)
		if on != Vector3.INF:
			return on
	return cam.cursor_on_plane(mouse, AIM_HEIGHT)


## HOMING (Arrows.seek): the torso of the nearest seen, living zombie within Bow.HOMING_R ahead of an arrow at
## `pos` flying `dir`, in its cone (Bow.HOMING_CONE) and not behind a wall; null if none.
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


## RICOCHET (Arrows.next_target): the torso of the nearest seen, living zombie within Bow.RICOCHET_R of `point`,
## not one it's been in, not through a wall; null if none.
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


## Where one arrow of a release goes (Arrows.volley): at the zombie its line passes close by (LINE_TOL),
## unless it's the middle one and the cursor picked a zombie itself; then thrown off by the spread. So
## aiming past a zombie, or a SPLINTERSHOT side arrow brushing one, takes it like aiming at it would.
func _aim_arrow(d: Vector3, middle: bool, origin: Vector3, shot: Dictionary) -> Vector3:
	if not (middle and aim_on_zombie):
		# HOMING beams can't bend, so they're drawn to one further off the line at the release
		var tol := LINE_TOL * (4.0 if shot.get("homing", false) and shot.get("beam", false) else 1.0)
		var z := Combat.on_line(seen_zombies, origin, d, minf(float(shot.range), 40.0), tol, slice.grid)
		var torso := z.mesh_of("torso") if z else null
		if torso:
			d = Player.lead(origin, torso.global_position, player.aim_yaw(), float(shot.speed), float(shot.range))
	return Player.scatter(d, float(shot.spread))


## Spray off the water at `at`, `power` 0..1 (a body falling in, a lake alien out); `glow`: lit cyan bits in it.
## Into the water (or a lake thing out of it, `glow`): spray, and a splash by its size (`small`: a part, a gib).
var _small_splash_t := 0
func _splash(at: Vector3, power: float, glow := false, small := false) -> void:
	if fx == null:
		return
	if small:   # (a burst of gibs is one splash, not a dozen)
		var now := Time.get_ticks_msec()
		if now - _small_splash_t < 150:
			return
		_small_splash_t = now
		for k in 6:
			fx.spawn(at + Vector3(randf_range(-0.15, 0.15), 0.05, randf_range(-0.15, 0.15)), Vector3(randf_range(-0.8, 0.8), randf_range(1.0, 2.5), randf_range(-0.8, 0.8)),
				randf_range(0.03, 0.06), randf_range(0.4, 0.7), Color("#cfe8ec"), 9.0, 0.5)
		sfx.play("splash_small", at, -5.0 * (1.0 - power))
		return
	for k in int(8 + 18 * power):
		var v := Vector3(randf_range(-1.4, 1.4), randf_range(1.5, 4.5) * (0.5 + 0.5 * power), randf_range(-1.4, 1.4))
		fx.spawn(at + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)), v, randf_range(0.04, 0.09),
			randf_range(0.5, 0.9), Color("#8ffff0") if glow and k % 3 == 0 else Color("#cfe8ec"), 9.0, 0.5)
	sfx.play("lurker_splash" if glow else "splash_large", at, -6.0 * (1.0 - power))


## What the hunter sees and hears as one comes out of a lair (Horde "lair"): earth thrown up out of a grave, a pit
## or a hatch; mud and water out of the bog and the shallows; leaves and twigs shaken out of a trail's mouth.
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
			sfx.play("step_mud", at, -7.0)   # (a squelch: the water's splash sounded wrong out of the shallows)
		"trail":
			for k in 12:
				var v := Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 2.0), randf_range(-0.8, 0.8))
				fx.spawn(at + Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 1.8), randf_range(-0.8, 0.8)), v, randf_range(0.04, 0.08),
					randf_range(0.7, 1.2), [Color("#3a4a26"), Color("#5a4a2a"), Color("#2e3a20")][k % 3], 3.0, 0.5)
			sfx.play("step_dry_grass", at, 2.0)


func _update_zombies(dt: float) -> void:
	horde.update(dt, { "player": player, "grid": slice.grid, "hurt_player": hurt_player })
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
		elif e.kind == "lone_runs":   # the wave's last one, left too long: it comes running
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
			cam.shake = minf(MAX_SHAKE, cam.shake + float(e.amount))
		elif e.kind == "slowmo":
			slow_t = maxf(slow_t, float(e.t))
		elif e.kind == "sound":
			sfx.play(e.cue, e.at, float(e.get("db", 0.0)))
	combat.events.clear()


## The debug panel open over a spawned crowd and a ragdoll test.
func _debug_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.pos = Vector3(4, 0, 20)
	cam.snap(player.pos)
	script_target = Vector3(4, 0, 13)
	await _secs(0.5)
	_show_debug(true)
	player.god = true
	horde.hold = true
	_set_unlimited(true)
	_dbg_ragdolls()
	for v: String in ["walker", "jogger", "brute", "hulk"]:
		_dbg_spawn(v)
	_dbg_crawler()
	await _secs(2.5)
	await _shot(out, "1_panel")
	var n := _dbg_kill_all()
	print("killed %d" % n)
	await _secs(1.0)
	await _shot(out, "2_killed")
	get_tree().quit()


## Walls lowering and dark rooms (step 5): the hunter stood at spots around the Drowned Lantern,
## the cottages and the church, and under a tree, one shot each.
func _walls_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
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
		player.pos = sp[1]
		cam.snap(player.pos)
		script_target = player.pos + Vector3(-2, 0, -3)
		await _secs(0.7)
		await _frames(30)  # the first spot also waits out shader compiles
		var low: Array = []
		for id: String in slice.occlusion.occ:
			if slice.occlusion.occ[id].lowered > 0.0:
				low.append(id)
		print("%s at %s: lowered %s, trees faded %d" % [sp[0], player.pos, low, slice.occlusion.tree_fade.size()])
		await _shot(out, sp[0])
	get_tree().quit()


## `-- --tour <dir>`: the built map with its gates shut, then every gate open and a shot from each
## area in ring order, and quit.
## `-- --weather <dir>`: the rain on Hallowmere. The camp in drizzle, rain and a storm (one shot on a
## lightning flash), then inside the inn in the storm (the roof keeps it out).
func _weather_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	script_target = player.pos + Vector3(-2, 0, -3)
	await _frames(30)  # shader compiles
	for s: String in ["drizzle", "rain", "storm"]:
		weather.set_state(s)
		await _secs(Weather.EASE + 1.0)
		await _shot(out, "w_" + s)
	weather.strike("close")
	await _frames(3)
	await _shot(out, "w_storm_flash")
	if builder:
		var rm: Array = builder.occluders["I"].rooms[0]
		player.pos = Vector3((float(rm[0]) + float(rm[1])) / 2.0, 0, (float(rm[2]) + float(rm[3])) / 2.0)
		cam.snap(player.pos)
		script_target = player.pos + Vector3(-2, 0, -3)
		await _secs(1.5)
		await _shot(out, "w_storm_inn")
		for v: Array in [["w_storm_chapel", Vector3(28, 0, -40)], ["w_storm_lake", Vector3(-6, 0, -49)]]:
			player.pos = v[1]
			cam.snap(player.pos)
			script_target = player.pos + Vector3(-2, 0, -3)
			await _secs(1.5)
			await _shot(out, String(v[0]))
	dialogue.play("hallowmere_intro")
	await _secs(7.5)
	await _shot(out, "w_subtitle")
	print("weather: ", weather.state, " rain ", weather.level.rain, " mud ", slice.raining, " events ", weather.events.size())
	get_tree().quit()


## `-- --sight <dir>`: line of sight on Hallowmere. In the square facing north, zombies standing ahead, off
## to the sides, behind, and one close behind (sensed); turned round, mid-fade and after; the inn seen into
## through its south window from outside, first never been in (nothing), then with its doors bought (one
## in line with the window shows, one behind its walls doesn't); popping;
## and at night.
func _sight_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	horde.hold = true
	player.god = true
	var stand := func(at: Vector3) -> Zombie:
		var z := horde.spawn_at("walker", at, 1e6, false, player.pos - at)
		z.speed = 0.0
		return z
	var c: Vector2 = builder.homes["V"]
	player.pos = Vector3(c.x, 0, c.y)
	cam.snap(player.pos)
	script_target = player.pos + Vector3(0, 0, -6)
	var p := player.pos
	for at: Vector3 in [p + Vector3(0, 0, -8), p + Vector3(-5, 0, -6), p + Vector3(7, 0, -1), p + Vector3(-7, 0, 1),
			p + Vector3(1, 0, 7), p + Vector3(0.4, 0, 1.6)]:
		stand.call(at)
	await _frames(30)  # shader compiles
	await _secs(1.0)
	await _shot(out, "v_square_north")
	script_target = player.pos + Vector3(0, 0, 6)
	await _secs(0.25)
	await _shot(out, "v_turning")
	await _secs(1.0)
	await _shot(out, "v_square_south")
	for z: Zombie in horde.zombies:
		z.queue_free()
	horde.zombies.clear()
	await _frames(2)
	player.pos = Vector3(43.5, 0, 31.5)
	cam.snap(player.pos)
	script_target = player.pos + Vector3(0, 0, -6)
	stand.call(Vector3(43.5, 0, 21.0))
	stand.call(Vector3(35.5, 0, 12.0))
	await _secs(1.5)
	await _shot(out, "v_inn_unknown")
	gates.open(gates.list.filter(func(g: Dictionary) -> bool: return int(g.id) == 3)[0])
	await _secs(1.5)
	await _shot(out, "v_inn_window")
	script_target = player.pos + Vector3(6, 0, 2)
	await _secs(1.5)
	await _shot(out, "v_inn_away")
	sight.fade = false
	script_target = player.pos + Vector3(0, 0, -6)
	await _secs(0.6)
	await _shot(out, "v_inn_pop")
	daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "v_inn_night")
	print("sight: %s" % [horde.zombies.map(func(z: Zombie) -> String: return "%.0f,%.0f %.2f" % [z.pos.x, z.pos.z, z.seen])])
	get_tree().quit()


## `-- --smithy <dir>`: the smithy quest on Hallowmere. The smithy's doors from the square, trying them
## (locked), the cart and the skeleton, the key, the doors unlocked, inside by day and at night.
func _smithy_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	var door: Dictionary = quests.door
	var at: Vector2 = door.at
	var kr: Array = builder.quest.smith_key.rect
	var cart := Vector2((float(kr[0]) + float(kr[2])) / 2.0, (float(kr[1]) + float(kr[3])) / 2.0)
	var cr := kr
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	go.call(Vector3(at.x + 7.0, 0, at.y + 3.0), Vector3(-3, 0, -1))
	await _frames(30)  # shader compiles
	await _secs(1.0)
	await _shot(out, "s_front")
	go.call(Vector3(at.x + 1.2, 0, at.y), Vector3(-3, 0, 0))
	await _secs(0.6)
	await _shot(out, "s_door_prompt")
	quests.near(player.pos).use.call()
	print("the locked line in %.2f s" % quests._say_t)
	await _secs(quests._say_t + 2.0)   # the line waits for the rattle; "Locked." comes 1.8 s into it
	await _shot(out, "s_door_locked")
	go.call(Vector3(float(cr[0]) - 0.6, 0, float(cr[3]) + 0.4), Vector3(3, 0, -1))
	await _secs(1.0)
	await _shot(out, "s_cart")
	quests.near(player.pos).use.call()
	print("the key line in %.2f s" % quests._say_t)
	await _secs(quests._say_t + 1.8)
	await _shot(out, "s_cart_key")
	go.call(Vector3(at.x + 1.2, 0, at.y), Vector3(-3, 0, 0))
	await _secs(0.5)
	quests.near(player.pos).use.call()
	while not quests.door.open:
		await get_tree().process_frame
	print("the opened line in %.2f s" % quests._say_t)
	await _secs(1.0)
	await _shot(out, "s_unlocked")
	go.call(Vector3(at.x - 3.0, 0, at.y + 1.5), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot(out, "s_inside_day")
	var front: Vector2 = builder.quest.smithy.bench_front
	var facing: Vector2 = builder.quest.smithy.bench_out
	go.call(Vector3(front.x, 0, front.y), Vector3(-facing.x, 0, -facing.y) * 3.0)
	combat.points = 3000
	await _secs(0.8)
	await _shot(out, "s_bench_prompt")
	_press_e()
	_bench_upgrade("damage")
	_bench_upgrade("quiver")
	for i in 4:
		Bow.buy(player.bow, "velocity")   # free, to show a long line (its rank 5 note)
	await _secs(0.5)
	await _shot(out, "s_bench_panel")
	print("bench: level %d, points %d, dmg %.0f quiver %d" % [Bow.level(player.bow), combat.points, float(player.bow.dmg), int(player.bow.quiver)])
	workbench.open = false
	daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "s_inside_night")
	go.call(Vector3(at.x + 7.0, 0, at.y + 3.0), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot(out, "s_front_night")
	print("smithy: key %s, open %s, events %s" % [quests.has_key, quests.door.open, quests.events])
	get_tree().quit()


## `-- --odditron <dir>`: the chapel and its altar on Hallowmere, played through: the nave, the altar asleep,
## the organ, the dead monk and the handle, the handle fitted and the crank turned, the light running to the
## altar, the altar awake (by day and at night), the bow offered, the machine at work, its power, the bow back.
## The lift played through: the parts found and fitted, the ride down (shots through the slice and the
## switch), the Undercroft (the priest, the sealed door), and back up.
## `-- --mill <dir>`: the mill's quest played through: shots of the wheel jammed, the stone, the sluice, the log
## shot free, the belt, and the power running.
## The gaoler: up close by day, then at night (his lantern the one light), killed, the cog where he fell.
## Screenshots of the map wherever asked, to compare/look: each argument "name:x:z" (the hunter stood there,
## the gates all open, by day), "night" after it for one more round of the same by night.
func _look_demo(spots: Array) -> void:
	var out := ProjectSettings.globalize_path("res://compare/look")
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	sight.on = false
	if quests:
		quests.tool_known = true
	if spots.has("pack"):   # a few things carried, for the HUD's panel
		for id: String in crafting.parts.keys().slice(0, 2):
			crafting.parts[id] = "carried"
		mill.has_key = true
		quests.has_tool = true
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	var nights := [false, true] if spots.has("night") else [false]
	for night: bool in nights:
		daylight.set_time(0.0 if night else 1.0)
		for s: String in spots:
			var f := s.split(":")
			if f.size() < 3:
				continue
			player.pos = Vector3(float(f[1]), 0, float(f[2]))
			cam.snap(player.pos)
			script_target = player.pos + Vector3(0, 0, 3)
			await _frames(10)
			await _secs(0.6)
			if spots.has("surge") and slice.lake:   # (a surge under way: its pulses out on the water)
				slice.lake.surge()
				await _secs(1.4)
			await _shot(out, f[0] + ("_night" if night else ""))
	get_tree().quit()


## The Drowned Lantern and its cellar: the taproom, the bar's back shelf, the wake room, the kitchen and its stair,
## the yard and the sign, the graveyard's fence, round the back to the cellar doors, opened, down, the cellar and
## its brewhouse, back up. Headless it plays through.
func _cellar_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	sight.on = false
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	daylight.set_time(1.0)
	var o := builder.layout.to_world("I", Vector2.ZERO)
	var at := func(x: float, z: float) -> Vector3: return Vector3(o.x + x, 0, o.y + z)
	for v: Array in [["i_taproom", at.call(9.0, 12.0)], ["i_bar", at.call(13.5, 2.2)], ["i_hearth", at.call(4.5, 11.0)],
			["i_wake", at.call(21.0, 5.0)], ["i_kitchen", at.call(21.5, 12.5)], ["i_yard", at.call(12.0, 25.0)],
			["i_front", at.call(4.0, 23.5)], ["i_fence", Vector3(20, 0, 11)], ["i_back", at.call(-3.5, 2.0)]]:
		player.pos = v[1]
		cam.snap(player.pos)
		script_target = player.pos + Vector3(0, 0, 3)
		await _frames(10)
		await _secs(0.6)
		await _shot(out, String(v[0]))
	player.pos = cellar.data.top
	cam.snap(player.pos)
	await _frames(5)
	print("at the doors: '%s'" % hud.prompt)
	_press_e()
	await _secs(0.5)
	await _shot(out, "c_opened")
	print("opened: '%s'" % hud.prompt)
	cellar.go("down", player.pos)   # (as walking into the doors does)
	await _secs(0.25)
	await _shot(out, "c_going_down")
	await _secs(0.12)
	await _shot(out, "c_dip")
	await _secs(0.45)
	await _shot(out, "c_on_the_stair")
	await _secs(1.2)
	print("below %s at %s (%s), under %.1f, prompt '%s'" % [cellar.below, player.pos, builder.layout.area_at(player.pos.x, player.pos.z), weather.under, hud.prompt])
	await _shot(out, "c_foot")
	var d := builder.layout.to_world("D", Vector2.ZERO)
	for v: Array in [["c_casks", Vector3(d.x + 6.0, 0, d.y + 8.0)], ["c_brew", Vector3(d.x + 13.0, 0, d.y + 5.5)]]:
		player.pos = v[1]
		cam.snap(player.pos)
		await _frames(10)
		await _secs(0.6)
		await _shot(out, String(v[0]))
	player.lantern = true
	await _secs(0.3)
	await _shot(out, "c_brew_lantern")
	player.lantern = false
	mill.run()
	await _secs(2.5)
	print("mill powered %s: pipe glow %.2f" % [mill.powered(), cellar.glow])
	await _shot(out, "c_brew_powered")
	# the old passage: the bricked end in the brewhouse, a knock, the hammer, through it, the far end, the Undercroft
	var bw: Dictionary = quests.bricks.filter(func(x: Dictionary) -> bool: return x.building == "D")[0]
	var uw: Dictionary = quests.bricks.filter(func(x: Dictionary) -> bool: return x.building == "U")[0]
	var ba: Vector2 = bw.at
	var ua: Vector2 = uw.at
	player.pos = Vector3(ba.x, 0, ba.y + 0.8)
	player.lantern = true
	cam.snap(player.pos + Vector3(-1.0, 0, -1.0))
	await _secs(0.6)
	print("at the bricks: prompt '%s'" % hud.prompt)
	await _shot(out, "p_bricked")
	_press_e()
	await _secs(0.3)
	print("knock: open %s" % bw.open)
	quests.has_tool = true
	_press_e()
	for v: Array in [["h1_out", 0.22], ["h2_up", 0.36], ["h3_down", 0.14], ["h4_after", 0.25]]:
		await _secs(v[1])
		await _shot(out, String(v[0]))
	await _secs(0.2)
	await _shot(out, "p_breaking")
	await _secs(1.8)
	await _shot(out, "p_broken")
	player.lantern = true
	player.pos = Vector3(ba.x, 0, ba.y - 9.0)
	cam.snap(player.pos)
	await _secs(0.6)
	print("in the passage: %s, under %.1f" % [builder.layout.area_at(player.pos.x, player.pos.z), weather.under])
	await _shot(out, "p_passage")
	player.pos = Vector3(ua.x, 0, ua.y + 0.8)
	cam.snap(player.pos)
	await _secs(0.3)
	_press_e()
	await _secs(2.0)
	await _shot(out, "p_through")
	player.pos = Vector3(ua.x, 0, ua.y - 2.5)
	cam.snap(player.pos)
	await _secs(0.6)
	await _shot(out, "p_undercroft_side")
	player.lantern = false
	player.pos = Vector3(ua.x - 6.0, 0, ua.y - 5.0)
	cam.snap(player.pos)
	await _secs(0.6)
	await _shot(out, "p_undercroft_far")
	player.pos = cellar.data.foot
	cam.snap(player.pos)
	await _frames(3)
	cellar.go("up", player.pos)
	await _secs(0.5)
	await _shot(out, "c_going_up")
	await _secs(1.4)
	print("back up: below %s at %s, under %.1f" % [cellar.below, player.pos, weather.under])
	await _shot(out, "c_back_up")
	get_tree().quit()


func _gaoler_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	sight.on = false
	var beat: Vector2 = lift.data.gaoler.beat
	player.pos = Vector3(beat.x, 0, beat.y)
	cam.snap(player.pos)
	script_target = player.pos + Vector3(0, 0, 3)
	var z := horde.spawn_at("gaoler", player.pos + Vector3(1.5, 0, 2.0), 100.0, false, player.pos)
	Gaoler.dress(z)
	horde.gaoler = z
	z.speed = 0.0
	await _frames(20)
	await _secs(1.0)
	await _shot(out, "g_day")
	daylight.set_time(0.0)
	await _secs(1.0)
	await _shot(out, "g_night")
	combat.kill(z, "torso", z.pos + Vector3(0, 1.2, 0), Vector3(0, 0, 1), 0.5)
	await _secs(1.5)
	print("gaoler dead: cog %s at %s" % [lift.parts.get("cog", "?"), lift.data.parts.cog.at])
	await _shot(out, "g_cog_dropped")
	get_tree().quit()


## `-- --lab [dir]`: Anselm's laboratory and Edmund, played through (runs headless too, for its errors): the door
## sealed, opened, Edmund met, his things given, the pylons shot, the cage down, his turning, the fight (the
## pylons broken, his pain, wounds), his end, the last page.
func _lab_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	sight.on = false
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	var say := func(what: String) -> void:
		print("  %s: lab %s, edmund %s/%s, hp %s, fed %d, hold %s, line '%s', prompt '%s'" % [what, lab.state,
			edmund.mode if edmund else "-", edmund.st if edmund else "-",
			("%.0f/%.0f" % [edmund.z.hp, edmund.z.max_hp]) if edmund and is_instance_valid(edmund.z) else "-",
			lab.fed(), horde.hold, dialogue.line, hud.prompt])
	var door: Vector3 = lab.data.door_at
	go.call(door + Vector3(1.4, 0, 0.3), Vector3(-3, 0, 0))
	await _secs(1.0)
	say.call("before the door")
	await _shot(out, "lab_door_sealed")
	if monk_lock:
		monk_lock.solved = true
	if mill:
		mill.run()
	await _secs(0.5)
	say.call("lock and power")
	var n := lab.near(player.pos)
	if n.has("use"):
		(n.use as Callable).call()
	await _secs(1.6)
	await _shot(out, "lab_door_opening")
	await _secs(2.0)
	await _shot(out, "lab_door_open")
	var c: Vector3 = lab.data.cage
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(1.5)
	say.call("in the lab")
	await _shot(out, "lab_edmund")
	go.call(c + Vector3(3.0, 0, 5.5), Vector3(-1, 0, -2))
	await _secs(1.5)
	await _shot(out, "lab_pacing")
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.3)
	lab.take("stout")
	var q := lab.near(player.pos)
	print("    stout: %s" % q.get("prompt", "(nothing)"))
	if q.has("use"):
		(q.use as Callable).call()
	go.call(c + Vector3(3.0, 0, 5.5), Vector3(-1, 0, -2))
	await _secs(2.5)
	say.call("given")
	await _shot(out, "lab_drink")   # (the ale going down, the bottle in his hand)
	var kq := lab.near(c + Vector3(2.2, 0, 1.8))
	print("    at the cage, no key: %s" % kq.get("prompt", "(nothing)"))
	if study:   # up in his rooms: the chart, the safe opened on its figures, the Bible in it
		go.call((study.data.chart.at as Vector3) + Vector3(0, 0, 1.4), Vector3(0, 0, -2))
		await _secs(0.6)
		chart_open = true
		await _secs(0.3)
		await _shot(out, "lab_chart")
		chart_open = false
		go.call((study.data.at as Vector3) + Vector3(0, 0, -1.2), Vector3(0, 0, 2))
		await _secs(0.4)
		dials_open = true
		for i in 3:
			study.dial(i, int(study.combo[i]))
		study.sel = 1
		await _secs(0.3)
		await _shot(out, "lab_dials")
		dials_open = false
		study.try_open()
	lab.reveal("key")
	var kat: Vector3 = lab.data.items.key.at
	go.call(Vector3(kat.x, 0, kat.z - 1.2), Vector3(0, 0, 2))
	await _secs(1.6)
	await _shot(out, "lab_safe")
	var bq := lab.near(player.pos)
	print("    at his safe: %s" % bq.get("prompt", "(nothing)"))
	if bq.has("use"):
		(bq.use as Callable).call()
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.4)
	print("    at the cage, the key, the bars live: %s" % lab.near(player.pos).get("prompt", "(nothing)"))
	var sw: Vector3 = lab.data.breakers[lab.wiring.find("cage")]
	go.call(sw + Vector3(-1.0, 0, 0), Vector3(1, 0, 0))
	await _secs(0.4)
	var swq := lab.near(player.pos)
	print("    at the cage's breaker: %s" % swq.get("prompt", "(nothing)"))
	if swq.has("use"):
		(swq.use as Callable).call()
	go.call(c + Vector3(2.2, 0, 1.8), Vector3(-2, 0, -2))
	await _secs(0.6)
	var uq := lab.near(player.pos)
	print("    at the cage: %s" % uq.get("prompt", "(nothing)"))
	if uq.has("use"):
		(uq.use as Callable).call()
	go.call((lab.data.font as Vector3) + Vector3(5.5, 0, 4.5), Vector3(-3, 0, -3))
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
	for i in lab.pylons.size():
		lab.overload(i)
	await _secs(0.5)
	say.call("all down")
	await _shot(out, "lab_pain")
	while is_instance_valid(edmund.z) and edmund.z.alive:
		combat.hurt(edmund.z, edmund.z.max_hp * 0.12, Vector3.FORWARD, 0.4, { "quiet": true })
		await _secs(0.4)
		say.call("wounded")
	await _secs(2.0)
	say.call("dead")
	await _shot(out, "lab_dead")
	go.call(edmund.last_pos + Vector3(0.8, 0, 0.4), Vector3(-1, 0, 0))
	await _secs(0.5)
	say.call("by him")
	var tk := lab.near(player.pos)
	if tk.has("use"):
		(tk.use as Callable).call()
	await _secs(0.5)
	player.select(1)
	await _secs(1.0)
	print("  slots %s, melee %s, censer at %s" % [player.slots, player.melee.id, rig.penitent_head()])
	await _shot(out, "lab_penitent")
	go.call((lab.data.desk as Vector3) + Vector3(0, 0, 1.4), Vector3(0, 0, -2))
	await _secs(0.5)
	say.call("at the desk")
	get_tree().quit()


func _mill_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	sight.on = false
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	var q: Dictionary = mill.data
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	var use := func() -> void:
		var n := mill.near(player.pos)
		print("  E at %s: %s" % [player.pos, n.get("prompt", "(nothing)")])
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
	var hd: Vector3 = odditron.data.handle.at if odditron else q.sluice.at
	go.call(Vector3(hd.x - 0.9, 0, hd.z - 0.3), Vector3(2, 0, -1))
	await _secs(0.6)
	await _shot(out, "m_pond_drained")
	print("  drained %s, handle: %s" % [mill.drained(), odditron.near(player.pos, "bow", player.bow).get("prompt", "(nothing)") if odditron else "-"])
	var hb: Vector2 = MapLayout._v2(builder.layout.buildings[String(q.sluice.house)].at)
	go.call(Vector3(hb.x + 2.0, 0, hb.y + 15.0), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "m_house_outside")
	go.call(Vector3(hb.x + 2.0, 0, hb.y + 2.5), Vector3(-1, 0, -2))
	await _secs(0.8)
	await _shot(out, "m_house_crane_things")
	var mo: Vector2 = MapLayout._v2(builder.layout.buildings.M.at)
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
	crafting.parts["shovel"] = "carried"
	use.call()
	go.call(Vector3(q.engine.x + 1.2, 0, q.engine.z + 1.0), Vector3(-1, 0, 2))
	await _secs(0.6)
	await _shot(out, "m_engine_belt_off")
	use.call()
	go.call(Vector3(w.x - 3.0, 0, w.z + 6.0), Vector3(0, 0, -3))
	await _secs(0.8)
	await _shot(out, "m_log")
	var mid: Vector3 = ((q.log.a as Vector3) + (q.log.b as Vector3)) / 2.0
	var from := player.pos + Vector3(0, 1.4, 0)
	arrows.fire(from, (mid - from).normalized(), { "dmg": 10.0, "speed": 40.0, "power": 0.5 })
	await _secs(0.25)
	await _shot(out, "m_log_hit")
	await _secs(1.2)
	print("  log out %s turning %s powered %s" % [mill.log_out, mill.turning(), mill.powered()])
	if not mill.log_out:
		mill.shot(mid + Vector3(1, 0, 1), mid - Vector3(1, 0, 1))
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
	print("mill: powered %s" % mill.powered())
	get_tree().quit()


func _lift_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	var q: Dictionary = lift.data
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	var use := func() -> void:
		var n := lift.near(player.pos)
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
	print("  fixed: %s" % lift.fixed())
	go.call(top + Vector3(-0.5, 0, 0.5), Vector3(0, 0, 3))
	await _secs(0.6)
	await _shot(out, "l_on_platform")
	use.call()
	var marks := [0.12, 0.25, 0.33, 0.4, 0.47, 0.53, 0.6, 0.72, 0.85, 0.97]
	for k in marks.size():
		while lift.riding() and lift.t < Lift.RIDE_T * float(marks[k]):
			await get_tree().process_frame
		await _shot(out, "l_down_%02d" % int(float(marks[k]) * 100.0))
		print("  t %.2f frame %s y %.2f cut %.2f floor %.2f under %.2f" % [lift.t, lift.frame(), lift.y(), lift.cut(), lift.floor_cut(), lift.under()])
	while lift.riding():
		await get_tree().process_frame
	await _secs(1.2)
	await _shot(out, "l_landed")
	print("  level %s at %s" % [lift.level, player.pos])
	var o: Vector2 = builder.layout.to_world(String(q.down), Vector2.ZERO)
	for p: Vector2 in [Vector2(30.0, 10.0), Vector2(20.0, 10.0), Vector2(20.0, 6.5), Vector2(20.0, 15.0), Vector2(6.0, 10.0)]:
		go.call(Vector3(o.x + p.x, 0, o.y + p.y), Vector3(0, 0, -3))
		await _frames(15)
	go.call(Vector3(o.x + 20.0, 0, o.y + 6.2), Vector3(0, 0, -4))
	await _secs(1.0)
	await _shot(out, "l_priest")
	if odditron:
		var hr: Array = odditron.data.handle.rect
		go.call(Vector3((float(hr[0]) + float(hr[2])) / 2.0, 0, float(hr[3]) + 0.5), Vector3(0, 0, -3))
		await _secs(0.4)
		print("  priest: %s" % odditron.near(player.pos, player.weapon, player.bow).get("prompt", "(nothing)"))
	go.call(Vector3(o.x + 3.0, 0, o.y + 10.0), Vector3(-3, 0, 0))
	await _secs(1.0)
	await _shot(out, "l_door")
	go.call(Vector3(o.x + 1.4, 0, o.y + 10.0), Vector3(-3, 0, 0))
	await _secs(0.3)
	use.call()
	go.call(Vector3(o.x + 14.0, 0, o.y + 16.0), Vector3(3, 0, -2))
	await _secs(1.0)
	await _shot(out, "l_charnel")
	go.call(lift.spot("down"), Vector3(0, 0, 3))
	await _secs(0.6)
	use.call()
	for k in 3:
		while lift.riding() and lift.t < Lift.RIDE_T * (0.3 + 0.3 * k):
			await get_tree().process_frame
		await _shot(out, "l_up_%d" % k)
	while lift.riding():
		await get_tree().process_frame
	await _secs(1.0)
	await _shot(out, "l_back_up")
	print("  level %s at %s" % [lift.level, player.pos])
	get_tree().quit()


func _odditron_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	var q: Dictionary = odditron.data
	if mill:
		mill.run()
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	var use := func() -> void:
		var n := odditron.near(player.pos, player.weapon, player.bow)
		print("  E: %s" % n.get("prompt", "(nothing)"))
		if n.has("cost"):
			combat.points -= int(n.cost)
		if n.has("use"):
			(n.use as Callable).call()
	var f: Vector2 = q.front
	var front := Vector3(f.x, 0, f.y + 0.3)
	# walk him through the rooms first so they're known (Occlusion)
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
	print("  hymn %s" % [odditron.order])
	go.call(at_crank, Vector3(0, 0, -3))
	scripted_crank = true
	while odditron.state != "ready":
		await get_tree().process_frame
	scripted_crank = false
	await _secs(0.4)
	await _shot(out, "o_organ_ready")
	var kr: Array = og.keys_use
	go.call(Vector3((float(kr[0]) + float(kr[2])) / 2.0, 0, float(kr[1]) + 0.35), Vector3(0, 0, -2))
	await _secs(0.3)
	use.call()
	await _secs(0.3)
	for i: int in [int(odditron.order[0]), (int(odditron.order[1]) + 1) % Odditron.NOTES.size()]:
		odditron.play(i)
		await _secs(0.5)
	await _shot(out, "o_keys")
	odditron.play(int(odditron.order[2]) if (int(odditron.order[1]) + 1) % Odditron.NOTES.size() != int(odditron.order[1]) else 0)
	await _secs(0.3)
	await _shot(out, "o_sour")
	go.call(at_crank, Vector3(0, 0, -3))
	scripted_crank = true
	while odditron.state != "ready":
		await get_tree().process_frame
	scripted_crank = false
	go.call(Vector3((float(kr[0]) + float(kr[2])) / 2.0, 0, float(kr[1]) + 0.35), Vector3(0, 0, -2))
	await _secs(0.3)
	use.call()
	await _secs(0.3)
	for i: int in odditron.order:
		odditron.play(i)
		await _secs(0.5)
	go.call(front + Vector3(2.5, 0, 1.5), Vector3(-2, 0, -3))
	await _secs(1.1)
	await _shot(out, "o_flowing")
	while odditron.state != "awake":
		await get_tree().process_frame
	await _secs(3.0)
	await _shot(out, "o_awake")
	go.call(front, Vector3(0, 0, -3))
	player.select(0)
	combat.points = 9000
	await _secs(0.6)
	await _shot(out, "o_offer_prompt")
	use.call()
	await _secs(Odditron.TAKE_T * 0.5)
	await _shot(out, "o_taking")
	await _secs(Odditron.TAKE_T * 0.5 + 1.4)
	await _shot(out, "o_working")
	while odditron.use != "ready":
		await get_tree().process_frame
	await _secs(0.4)
	await _shot(out, "o_organ_ready")
	use.call()
	await _secs(0.8)
	await _shot(out, "o_returned")
	print("  bow: %s %s" % [player.bow.title, player.bow.perks])
	for n in 2:
		go.call(front, Vector3(0, 0, -3))
		player.select(0)
		await _secs(0.3)
		use.call()
		while odditron.use != "ready":
			await get_tree().process_frame
		await _secs(0.5)
		await _shot(out, "o_ready_%d" % (n + 2))
		use.call()
		await _secs(0.7)
		print("  bow: %s %s" % [player.bow.title, player.bow.perks])
		go.call(front + Vector3(1.5, 0, 3.0), Vector3(0, 0, 3))
		await _secs(1.2)
		await _shot(out, "o_bow_%d" % (n + 2))
	go.call(front, Vector3(0, 0, -3))
	await _secs(0.4)
	await _shot(out, "o_full")
	var spot := Vector3(f.x - 3.0, 0, f.y + 7.0)
	cam.zoom = 0.45
	for k in 4:
		var look: Vector3 = [Vector3(3, 0, -3), Vector3(-3, 0, 3), Vector3(3, 0, 1), Vector3(-1, 0, -3)][k]
		go.call(spot, look)
		script_input = { "aim_down": k >= 2 }
		await _secs(1.2)
		await _shot(out, "o_arm_%d" % k)
	script_input = {}
	daylight.set_time(0.0)
	go.call(spot, Vector3(3, 0, -3))
	script_input = { "aim_down": true }
	await _secs(1.5)
	await _shot(out, "o_arm_night")
	for k in 2:
		script_input = { "aim_down": true, "fire_pressed": true }
		await _secs(0.07 + 0.05 * k)
		await _shot(out, "o_arrow_%d" % k)
		script_input = { "aim_down": true }
		await _secs(1.2)
	daylight.set_time(0.5)
	script_input = { "aim_down": true, "fire_pressed": true }
	await _secs(0.09)
	await _shot(out, "o_arrow_day")
	script_input = {}
	player.bow.perks = ["rift"]
	Bow.rebuild(player.bow)
	_rename_bow()
	_bow_look()
	player.bow.cooldown = 0.25
	go.call(spot, Vector3(3, 0, -3))
	script_input = { "aim_down": true }
	await _secs(1.2)
	for k in 7:
		script_input = { "aim_down": true, "fire_pressed": true }
		await _secs(0.03 if k % 3 == 0 else 0.26)
		if k % 3 == 0:
			await _shot(out, "o_rift_%d" % k)
	script_input = { "aim_down": true }
	await _secs(0.2)
	await _shot(out, "o_rift_battery")
	for k in 4:
		go.call(spot, [Vector3(3, 0, -3), Vector3(-3, 0, 3), Vector3(3, 0, 1), Vector3(-1, 0, -3)][k])
		script_input = { "aim_down": k != 1 }
		await _secs(1.0)
		await _shot(out, "o_riftbow_%d" % k)
	daylight.set_time(0.0)
	go.call(spot, Vector3(3, 0, -3))
	script_input = { "aim_down": true }
	await _secs(1.2)
	await _shot(out, "o_riftbow_night")
	script_input = { "aim_down": true, "fire_pressed": true }
	await _secs(0.03)
	await _shot(out, "o_rift_night")
	print("  rift: %s, cells %.1f" % [player.bow.title, player.cells])
	script_input = {}
	cam.zoom = 1.0
	daylight.set_time(0.0)
	go.call(Vector3(f.x - 1.0, 0, f.y + 7.0), Vector3(0, 0, -4))
	await _secs(1.5)
	await _shot(out, "o_night")
	print("odditron: %s, perks %s, points %d" % [odditron.state, player.bow.perks, combat.points])
	get_tree().quit()


## `-- --shrine <dir>`: the shrine's quest on Hallowmere, played through: the shrine dormant and its journal,
## the vines cut, the cell in the shed, the shrine powered (by day and at night), the bells (one wrong, then
## its order), the energy arcing over, the shrine awake, a gift chosen and the light taking him.
func _shrine_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	for g: Dictionary in gates.list:
		if String(g.get("lock", "")) == "":
			gates.open(g)
	var q: Dictionary = builder.quest
	var go := func(p: Vector3, look: Vector3) -> void:
		player.pos = p
		cam.snap(player.pos)
		script_target = p + look
	var use := func() -> void:
		var n := shrine.near(player.pos, player.buffs)
		print("  E: %s" % n.get("prompt", "(nothing)"))
		if n.has("cost"):
			combat.points -= int(n.cost)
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
	var v: Array = q.shed.vines
	var vm := Vector3((float(v[0]) + float(v[2])) / 2.0, 0, float(v[3]) + 0.9)
	player.select(1)
	go.call(vm + Vector3(1.5, 0, 2.5), Vector3(-1, 0, -2))
	await _secs(1.0)
	await _shot(out, "sh_shed")
	go.call(vm, Vector3(0, 0, -2))
	for k in 3:
		await _secs(0.5)
		print("  blow %d: %s" % [k + 1, shrine.strike(player.pos, PI)])
	await _secs(1.0)
	await _shot(out, "sh_vines_cut")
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
	daylight.set_time(0.0)
	await _secs(1.0)
	await _shot_at(out, "sh_powered_night", q.shrine.dial)
	daylight.set_time(1.0)
	print("  order: %s" % [shrine.order])
	var wrong: String = shrine.order[1]
	var seq: Array = [wrong] + shrine.order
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
		print("  rang %s: got %d, %s" % [sym, shrine.got, shrine.state])
	await _secs(0.9)
	await _shot(out, "sh_arc_up")
	await _secs(1.2)
	await _shot(out, "sh_arc_high")
	while shrine.state != "awake":
		await get_tree().process_frame
	go.call(front + Vector3(3.5, 0, 2.5), Vector3(-3, 0, -1))
	await _secs(1.5)
	await _shot_at(out, "sh_awake", q.shrine.dial)
	combat.points = 5000
	go.call(front, Vector3(-3, 0, 0))
	await _secs(0.6)
	await _shot(out, "sh_awake_prompt")
	use.call()
	await _secs(0.7)
	await _shot(out, "sh_cards_rolling")
	await _secs(1.9)
	await _shot(out, "sh_cards_landed")
	print("  offered %s" % [shrine.offer])
	shrine.choose(0)
	await _secs(0.45)
	await _shot(out, "sh_engulf")
	await _secs(1.5)
	await _shot(out, "sh_after")
	print("shrine: %s, buffs %s, points %d, locked %s" % [shrine.state, player.buffs, combat.points, player.locked])
	Buffs.grant(player, "wrath")
	go.call(Vector3(-30, 0, 18), Vector3(0, 0, -3))
	await _secs(0.5)
	var ring: Array = []
	for k in 7:
		var a := TAU * k / 7.0
		ring.append(spawn_zombie("walker", player.pos + Vector3(sin(a), 0, cos(a)) * 2.6, 90.0, false))
	await _secs(1.0)
	await _shot(out, "sh_wrath_before")
	player.god = false
	hurt_player(1.0, ring[0])
	player.god = true
	await _secs(0.22)
	await _shot(out, "sh_wrath_wave")
	await _secs(0.4)
	await _shot(out, "sh_wrath_air")
	await _secs(3.0)
	await _shot(out, "sh_wrath_landed")
	print("wrath: %d thrown, %d up again, cooldown %.1f s" % [ring.size(), ring.filter(func(z: Zombie) -> bool:
		return is_instance_valid(z) and z.alive and z.air == null).size(), _wrath_t])
	get_tree().quit()


## `-- --anim <dir>`: the hunter's Mixamo body (HunterAnim) in the camp, each state shot whole and close up:
## standing, aiming, jogging every way round (facing up the screen), aim-walking, sprinting, a shot and the
## reload after it.
func _anim_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	player.infinite_ammo = true
	var home := player.pos
	var ahead := Vector3(-1, 0, -1).normalized()   # up the screen
	var shot_close := func(name: String) -> void:
		if DisplayServer.get_name() == "headless":
			return
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var c := cam.unproject_position(player.pos + Vector3(0, 1.0, 0))
		var r := Rect2i(int(c.x) - 100, int(c.y) - 70, 200, 140)
		r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
		var crop := img.get_region(r)
		crop.resize(800, 560, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%s.png" % [out, name])
	var hold := func(move: Vector3, aim: bool, sprint: bool, secs: float) -> void:
		player.pos = home
		cam.snap(player.pos)
		script_input = { "move": Vector2(move.x, move.z), "aim_down": aim, "sprint": sprint }
		var t := 0.0
		while t < secs:
			script_target = player.pos + ahead * 6.0 + Vector3(0, AIM_HEIGHT, 0)
			cam.snap(player.pos)
			await get_tree().process_frame
			t += get_process_delta_time()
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
	script_input = { "move": Vector2.ZERO, "aim_down": true }
	player.pos = home
	await _secs(1.0)
	script_input.fire_pressed = true
	for k in [0.1, 0.3, 0.5, 0.7, 0.9]:
		await _secs(0.2)
		await shot_close.call("an_reload_%d" % int(k * 10))
	print("anim demo: %d shots in %s" % [17 + 5, out])
	get_tree().quit()


func _tour(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.god = true
	script_target = player.pos + Vector3(-2, 0, -3)
	await _secs(0.8)
	await _frames(30)  # shader compiles
	await _shot(out, "0_start_gates_shut")
	if not builder:
		get_tree().quit()
		return
	player.pos = Vector3(2, 0, 38.6)
	cam.snap(player.pos)
	_press_e()
	var g: Dictionary = gates.list[0]
	print("barricade with 0 points: open %s" % g.open)
	combat.points = 1000
	await _frames(2)
	print("prompt: '%s' (affordable %s)" % [hud.prompt, hud.prompt_ok])
	_press_e()
	print("barricade with 1000 points: open %s, %d points left" % [g.open, combat.points])
	await _secs(1.0)
	await _shot(out, "0_barricade_bought")
	gates.open_all()
	var n := 1
	for key: String in ["S", "V", "I", "G", "C", "L", "M", "O"]:
		var p: Vector2 = builder.homes[key]
		player.pos = Vector3(p.x, 0, p.y)
		cam.snap(player.pos)
		script_target = player.pos + Vector3(-2, 0, -3)
		await _secs(0.8)
		await _frames(20)
		print("%s at %s" % [key, player.pos])
		await _shot(out, "%d_%s" % [n, String(builder.layout.areas[key].short).to_lower()])
		n += 1
	for spot: Array in [["9_inn_yard", Vector3(36, 0, 31.5)], ["10_behind_inn", Vector3(47, 0, 4)],
			["11_chapel_west_doors", Vector3(8, 0, -39.5)]]:
		player.pos = spot[1]
		cam.snap(player.pos)
		script_target = player.pos + Vector3(-2, 0, -3)
		await _secs(0.8)
		await _frames(20)
		await _shot(out, spot[0])
	get_tree().quit()


## Soak: a shot with the bow as it is at the nearest living zombie within 18 m.
func _soak_shot() -> void:
	var best: Zombie = null
	var bd := 18.0
	for item: Variant in zombies:
		if not is_instance_valid(item) or not (item as Zombie).alive or (item as Zombie).rise > 0.0:
			continue
		var d := (item as Zombie).pos.distance_to(player.pos)
		if d < bd:
			bd = d
			best = item as Zombie
	if best == null:
		return
	var shot := player.bow.duplicate()
	shot.range = 40.0
	var cols := Bow.perk_colors(player.bow)
	if not cols.is_empty():
		shot.color = cols[-1]
	var origin := rig.bow_tip()
	arrows.volley(origin, (_part_pos(best, "torso") - origin).normalized(), shot)


## `-- --soak [secs] [area]`: every gate open, god mode, the hunter standing in an area (the camp by
## default) while waves come back to back. Each zombie that reaches him is cut down at once so more
## rise. At the end: where they rose, how long they took to reach him, and any that stopped getting
## closer. Runs headless: godot --headless --fixed-fps 60 --path. -- --soak 90 V With `shoot` after the
## area, he also fires at the nearest one every 0.35 s, the bow's perks changing every 15 s through
## SOAK_PERKS (every effect under load, explosive with each element).
const SOAK_PERKS := [["splinter", "lance", "livewire", "ember"], ["powder", "rime", "splinter"],
	["livewire", "rime", "lance"], ["powder", "ember", "livewire"]]

func _soak(secs: float, spot: String, shoot := false) -> void:
	scripted = true
	player.god = true
	player.infinite_ammo = true
	var fire_t := 0.0
	var set_i := -1
	if gates:
		gates.open_all()
	var home: Vector2 = builder.homes.get(spot, builder.layout.start) if builder else Vector2(START.x, START.z)
	player.pos = Vector3(home.x, 0, home.y)
	cam.snap(player.pos)
	script_target = player.pos + Vector3(-2, 0, -3)
	horde.start_wave(4)
	var info := {}                  # instance id -> { z, from, area, t0, best, best_t, reached } (never key on a node that gets freed)
	var took: Array = []
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += 1.0 / 60.0
		if horde.state == "break":
			horde.call_next()
		if shoot:
			var k := int(t / 15.0) % SOAK_PERKS.size()
			if k != set_i:
				set_i = k
				player.bow.perks = []
				for id: String in SOAK_PERKS[k]:
					Bow.grant_perk(player.bow, id)
			fire_t -= 1.0 / 60.0
			if fire_t <= 0.0:
				fire_t = 0.35
				_soak_shot()
		for item: Variant in zombies.duplicate():
			if not is_instance_valid(item) or not (item as Zombie).alive:
				continue
			var z := item as Zombie
			var zid := z.get_instance_id()
			if not info.has(zid):
				info[zid] = { "z": z, "from": z.pos, "area": builder.layout.area_at(z.pos.x, z.pos.z) if builder else "",
					"t0": t, "best": INF, "best_t": t, "reached": false }
			var rec: Dictionary = info[zid]
			var d := Vector2(z.pos.x - player.pos.x, z.pos.z - player.pos.z).length()
			if d < rec.best - 0.5:
				rec.best = d
				rec.best_t = t
			if d < 1.8:
				rec.reached = true
				took.append(t - rec.t0)
				var away := Vector3(z.pos.x - player.pos.x, 0, z.pos.z - player.pos.z).normalized()
				combat.kill(z, "torso", _part_pos(z, "torso"), away, 0.4, { "quiet": true, "points": 0 })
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
		elif t - float(rec.best_t) > 12.0 and float(rec.best) > 4.0:  # queuing in the crowd round him isn't stuck
			var zz := instance_from_id(zid) as Zombie
			stuck.append("%s from %s (%.0f, %.0f), now (%.1f, %.1f), %.0f m off, path %d" % [zz.variant, rec.area,
				rec.from.x, rec.from.z, zz.pos.x, zz.pos.z, rec.best, horde.nav.dist_at(zz.pos.x, zz.pos.z)])
		else:
			coming += 1
	took.sort()
	var med: float = took[took.size() / 2] if not took.is_empty() else 0.0
	var slow: float = took.back() if not took.is_empty() else 0.0
	print("soak at %s for %.0f s: %d rose %s, %d reached him (median %.1f s, slowest %.1f s), %d recycled, %d still coming, %d stuck" % [
		spot, secs, info.size(), by_area, took.size(), med, slow, recycled, coming, stuck.size()])
	for line: String in stuck:
		print("  stuck: ", line)
	print("  ended in wave %d (%s), %s, weather %s" % [horde.round, horde.state, daylight.phase().to_lower(), weather.state])
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(out: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("shot (headless, none) ", name)   # a demo run headless still plays through, for its errors
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _secs(t: float) -> void:
	var end := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _ready_to_fire() -> void:
	while player.cool > 0.0:
		await get_tree().process_frame


## One click (keeping `held` inputs down), waiting until the arrow is away.
func _release(held: Dictionary) -> void:
	await _ready_to_fire()
	var before := player.ammo
	script_input = held.duplicate()
	script_input.fire_pressed = true
	while player.ammo == before:
		await get_tree().process_frame
	script_input = held.duplicate()


## Mouse position over a world point (aim plane height).
func _over(w: Vector3) -> Vector2:
	return cam.unproject_position(Vector3(w.x, AIM_HEIGHT, w.z))


func _demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.pos = Vector3(-3.5, 0, 18)
	cam.snap(player.pos)
	var wall := Vector3(-8.9, 0, 18)
	script_target = wall
	await _secs(0.5)
	await _release({})
	await _frames(3)
	await _shot(out, "1_hip_in_flight")
	await _ready_to_fire()
	script_input = { "aim_down": true }
	script_target = wall + Vector3(0, 0, 1.5)
	await _secs(1.2)
	await _shot(out, "2_aimed")
	await _release({ "aim_down": true })
	var far := Vector3(-3.5, 0, 4)
	for target in [wall + Vector3(0, 0, -1.4), far, wall + Vector3(0, 0, 1.0)]:
		script_target = target
		await _ready_to_fire()
		await _secs(0.2)
		await _release({})
	script_input = {}
	await _frames(40)
	await _shot(out, "3_stuck")
	print("ammo after volley ", player.ammo, " stuck ", arrows.stuck.size())
	for r in arrows.stuck:
		print("  stuck at ", (r.node as Node3D).position)
	var spots: Array = []
	for r in arrows.stuck:
		spots.append((r.at as Vector3) + Vector3(0.7, 0, 0.3))
	for target in spots:
		for f in 400:
			var d := Vector2(target.x - player.pos.x, target.z - player.pos.z)
			if d.length() < 0.3:
				break
			script_input = { "move": d.normalized() }
			script_target = target + Vector3(-2, 0, 0)
			await get_tree().process_frame
	script_input = {}
	await _frames(30)
	await _shot(out, "4_picked_up")
	for r in arrows.stuck:
		print("  left at ", (r.node as Node3D).position)
	print("ammo after pickup ", player.ammo, " stuck ", arrows.stuck.size())
	get_tree().quit()


func _nearest_alive() -> Zombie:
	var best: Zombie = null
	for z: Zombie in zombies:
		if z.alive and z.rise <= 0.0 and (best == null or z.pos.distance_to(player.pos) < best.pos.distance_to(player.pos)):
			best = z
	return best


func _part_pos(z: Zombie, part: String) -> Vector3:
	return z.meshes[z.parts.find(part)].global_transform.origin


func _combat_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.pos = Vector3(4, 0, 20)
	cam.snap(player.pos)
	var a := spawn_zombie("walker", Vector3(4, 0, 11), 90.0, false)
	spawn_zombie("walker", Vector3(7.5, 0, 12), 90.0, false)
	spawn_zombie("walker", Vector3(0.5, 0, 12.5), 90.0, false)
	spawn_zombie("walker", Vector3(9, 0, 14), 90.0, true)
	script_target = Vector3(4, 0, 14)
	await _secs(1.6)
	await _shot(out, "c1_walkers")
	script_input = { "aim_down": true }
	var t_end := Time.get_ticks_msec() + 1100
	while Time.get_ticks_msec() < t_end:
		script_target = _part_pos(a, "head")
		await get_tree().process_frame
	await _release({ "aim_down": true })
	script_input = {}
	await _frames(8)
	await _shot(out, "c2_headshot")
	print("after headshot: lead alive ", is_instance_valid(a) and a.alive, " points ", combat.points)
	player.select(1)
	var swings := 0
	var shot3 := false
	t_end = Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < t_end:
		var z := _nearest_alive()
		if z == null:
			break
		script_target = _part_pos(z, "torso")
		var close := Vector2(z.pos.x - player.pos.x, z.pos.z - player.pos.z).length() < 1.9
		script_input = { "fire_down": close }
		if player.swing_t >= 0.0 and player.swing_t < 0.05 and close:
			swings += 1
		if not shot3 and player.swing_t > 0.38 and player.swing_t < 0.5:
			shot3 = true
			await _shot(out, "c3_machete")
		await get_tree().process_frame
	script_input = {}
	await _frames(20)
	await _shot(out, "c4_cleared")
	print("after machete: kills ", combat.stats.kills, " points ", combat.points, " hp ", player.hp, " zombies ", zombies.size())
	for k in 5:
		var ang := TAU * k / 5.0
		spawn_zombie("walker", player.pos + Vector3(sin(ang), 0, cos(ang)) * 2.4, 90.0, false)
	t_end = Time.get_ticks_msec() + 20000
	while player.alive and Time.get_ticks_msec() < t_end:
		script_target = player.pos + Vector3(0, 0, -3)
		await get_tree().process_frame
	await _secs(0.4)
	await _shot(out, "c5_down")
	await _secs(2.6)
	await _shot(out, "c6_you_died")
	print("dead: ", not player.alive, " stats ", combat.stats, " stuck ", arrows.stuck.size(), " ammo ", player.ammo)
	get_tree().quit()


func _waves_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	player.pos = Vector3(4, 0, 20)
	cam.snap(player.pos)
	script_target = Vector3(4, 0, 14)
	await _secs(1.0)
	await _shot(out, "w1_break")
	horde.call_next()
	await _secs(0.5)
	await _shot(out, "w2_wave_1")
	while horde.alive_count() < 3:
		await get_tree().process_frame
	await _secs(0.5)
	var z: Zombie = horde.zombies[-1]
	script_target = Vector3(z.pos.x, 0, z.pos.z)
	await _secs(0.4)
	await _shot(out, "w3_rising")
	print("rising at ", z.pos, " dist ", z.pos.distance_to(player.pos))
	var t_end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < t_end:
		var n := _nearest_alive()
		if n and n.pos.distance_to(player.pos) < 7.0:
			break
		if n:
			script_target = Vector3(n.pos.x, 0, n.pos.z)
		await get_tree().process_frame
	await _shot(out, "w4_closing_in")
	var near := _nearest_alive()
	print("closing: alive ", horde.alive_count(), " left ", horde.left(), " nearest ", near.pos.distance_to(player.pos) if near else -1.0)
	get_tree().quit()


## 30 zombies on the hunter (he can't die): average and worst frame over 6 s.
## A full screenshot plus a 2x close-up around `at`.
func _shot_at(out: String, name: String, at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		print("shot (headless, none) ", name)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	var c := cam.unproject_position(at)
	var r := Rect2i(int(c.x) - 240, int(c.y) - 170, 480, 300)
	r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
	var crop := img.get_region(r)
	crop.resize(960, 600, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_close.png" % [out, name])
	print("shot ", name)


## A straight shot from the hunter's bow at `part` of `z` with the given power and damage (dice loaded);
## `outward` m out from the body's middle (an arm's outer edge, clear of the torso).
func _demo_fire(z: Zombie, part: String, power: float, dmg: float, dice: float, outward := 0.0, explosive := false,
		extra := {}) -> void:
	combat.roll = func() -> float: return dice
	var aim := func() -> Vector3:
		var p := _part_pos(z, part)
		var o := p - _part_pos(z, "torso")
		o.y = 0.0
		return p + (o.normalized() * outward if o.length() > 1e-4 else Vector3.ZERO)
	var t_end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < t_end:
		script_target = aim.call()
		await get_tree().process_frame
	var at: Vector3 = aim.call()
	var shot := Bow.create()
	shot.power = power
	shot.dmg = dmg
	shot.range = 40.0
	shot.explosive = explosive
	shot.merge(extra, true)
	var origin := rig.bow_tip()
	sfx.shoot(origin, arrows.fire(origin, (at - origin).normalized(), shot))
	rig.release()


## `-- --perks <dir>`: the bow perks. EMBER into one of a pair (it burns, it spreads), RIME three times
## into one (frozen solid) and once more to kill it (it shatters), LIVEWIRE into the first of a line
## (the arcs, then the ones it locked up), and SPLINTERSHOT's fan with EMBER into the ground (no fire left).
## `-- --armor <dir>`: armour. A lineup (a lone helmet, a few pieces of scrap, a lot of it, a knight), then
## arrows glancing off the knight's helm till it falls, one punching through, and ACID on his plate.
func _armor_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var at := _open_spot(Vector3(-1, 0, -0.3).normalized(), 5.0, [])
	var row: Array = []
	var dress := [["scrap", ["head"]], ["scrap", ["head", "torso", "legLL"]], ["scrap", ["head", "torso", "armUL", "armLL", "legUL", "legUR", "armUR"]],
		["plate", Armor.PARTS]]
	for k in 4:
		var z := spawn_zombie("knight" if k == 3 else "walker", at + Vector3(-2.4 + 1.6 * k, 0, 0), 1e5 if k == 3 else 400.0, false)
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
	get_tree().quit()


## `-- --acid <dir>`: ACID. A tough one corroding (fumes), then a second melting down where it stands.
## The Odditron's newer powers on a few walkers each: VOID's marks bursting into one another and a black hole,
## TRAILBLAZER (ember) along the ground, SPLINTER through a line of them, SPLINTERSHOT + and TRINITY + in flight,
## BARRAGE + and OVERLOAD.
func _new_powers_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.infinite_ammo = true
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var fire := func(shot: Dictionary, at: Vector3) -> void:
		shot.spread = 0.0
		var origin := rig.bow_tip()
		sfx.shoot(origin, arrows.volley(origin, (at - origin).normalized(), shot, Callable(), at, null))
		rig.release()
	var aim := func(at: Vector3) -> void:
		var t_end := Time.get_ticks_msec() + 400
		while Time.get_ticks_msec() < t_end:
			script_target = at
			await get_tree().process_frame
	var pack := func(c: Vector3, n: int, hp: float) -> Array:
		var zs: Array = []
		for k in n:
			var z := spawn_zombie("walker", c + Vector3(cos(k * 2.4) * (0.9 + 0.4 * k), 0, sin(k * 2.4) * (0.9 + 0.4 * k)), hp, false)
			z.speed = 0.0
			zs.append(z)
		return zs
	var clear_all := func() -> void:
		for z: Variant in zombies.duplicate():
			if is_instance_valid(z) and (z as Zombie).alive:
				combat.hurt(z, 1e6, Vector3.UP, 0.1, { "quiet": true })
	# VOID: five marked, one to collapse; kill the middle one
	player.bow.perks = []
	Bow.grant_perk(player.bow, "void")
	_bow_look()
	var c1 := _open_spot(Vector3(0, 0, -1), 9.0, [])
	var zs: Array = await pack.call(c1, 6, 300.0)
	for k in zs.size():
		effects.mark(zs[k], 260.0, k == 2)
	await _secs(0.5)
	await _shot_at(out, "v1_marked", c1 + Vector3(0, 1, 0))
	await aim.call(_part_pos(zs[0], "torso"))
	player.bow.dmg = 2000.0
	await fire.call(player._shot(), _part_pos(zs[0], "torso"))
	await _secs(0.35)
	await _shot_at(out, "v2_bursts", c1 + Vector3(0, 1, 0))
	await _secs(0.5)
	await _shot_at(out, "v3_hole", c1 + Vector3(0, 1, 0))
	await _secs(1.0)
	await _shot_at(out, "v4_hole_late", c1 + Vector3(0, 1, 0))
	print("void: alive %d of %d" % [zs.filter(func(z: Variant) -> bool: return is_instance_valid(z) and (z as Zombie).alive).size(), zs.size()])
	clear_all.call()
	await _secs(2.0)
	# TRAILBLAZER with EMBER, across a pack
	player.bow.perks = []
	Bow.grant_perk(player.bow, "ember")
	Bow.grant_perk(player.bow, "trailblazer")
	_bow_look()
	var c2 := _open_spot(Vector3(1, 0, -1).normalized(), 12.0, [])
	zs = await pack.call(c2, 4, 400.0)
	await aim.call(c2 + Vector3(0, 0.6, 0))
	var sh: Dictionary = player._shot()
	sh.trail = "ember"
	await fire.call(sh, c2 + Vector3(0, 0.4, 0))
	await _secs(0.5)
	await _shot_at(out, "t1_trail", (player.pos + c2) * 0.5 + Vector3(0, 1, 0))
	await _secs(1.2)
	await _shot_at(out, "t2_trail_burning", (player.pos + c2) * 0.5 + Vector3(0, 1, 0))
	clear_all.call()
	await _secs(1.0)
	# SPLINTER: a line of them, the first in the way
	player.bow.perks = []
	Bow.grant_perk(player.bow, "shrapnel")
	_bow_look()
	var dirv := Vector3(-1, 0, -1).normalized()
	var c3 := _open_spot(dirv, 7.0, [])
	var line: Array = []
	for k in 4:
		var z := spawn_zombie("walker", c3 + dirv * (k * 1.4), 400.0, false)
		z.speed = 0.0
		line.append(z)
	await aim.call(_part_pos(line[0], "torso"))
	await fire.call(player._shot(), _part_pos(line[0], "torso"))
	await _secs(0.12)
	await _shot_at(out, "s1_splinter", c3 + dirv * 2.0 + Vector3(0, 1, 0))
	print("splinter: hp %s" % [line.map(func(z: Zombie) -> int: return roundi(z.hp))])
	clear_all.call()
	await _secs(1.0)
	# SPLINTERSHOT + and TRINITY + in flight
	for pk: String in ["splinter", "trinity"]:
		player.bow.perks = []
		Bow.grant_perk(player.bow, pk)
		Bow.grant_perk(player.bow, pk)
		_bow_look()
		var at := player.pos + Vector3(0, 1.0, -14.0)
		await aim.call(at)
		await fire.call(player._shot(), at)
		await _secs(0.09)
		await _shot_at(out, "p_%s_plus" % pk, player.pos + Vector3(0, 1, -5))
		await _secs(1.0)
	# BARRAGE + and an OVERLOADED shot
	player.bow.perks = []
	Bow.grant_perk(player.bow, "barrage")
	Bow.grant_perk(player.bow, "barrage")
	Bow.grant_perk(player.bow, "overload")
	_bow_look()
	var at2 := player.pos + Vector3(6.0, 1.0, -12.0)
	await aim.call(at2)
	for k in 5:
		player.cool = 0.0
		var s: Dictionary = player._fire()
		player.volley_left = 0
		await fire.call(s, at2)
		if s.get("overload", false):
			print("overloaded: arrow %d, speed %.0f dmg %.0f" % [k + 1, float(s.speed), float(s.dmg)])
		await _secs(player._volley_gap())
	await _shot_at(out, "b_barrage", player.pos + Vector3(2, 1, -5))
	await _secs(1.0)
	get_tree().quit()


func _powers_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var frames := func(nm: String, n: int, at: Vector3) -> void:
		for k in n:
			await _shot_at(out, "%s_%02d" % [nm, k], at)
	var release := func(z: Zombie, off: Vector3, to: Variant) -> void:
		var t_end := Time.get_ticks_msec() + 500
		while Time.get_ticks_msec() < t_end:
			script_target = _part_pos(z, "torso") + off
			await get_tree().process_frame
		player.cool = 0.0
		var shot := player._fire()
		shot.spread = 0.0
		var origin := rig.bow_tip()
		var at := _part_pos(z, "torso") + off
		sfx.shoot(origin, arrows.volley(origin, (at - origin).normalized(), shot, Callable(), to, z.mesh_of("torso") if to != null else null))
		rig.release()
	player.bow.perks = []
	Bow.grant_perk(player.bow, "ember")
	Bow.grant_perk(player.bow, "trinity")
	_bow_look()
	var s1 := _open_spot(Vector3(0, 0, -1), 10.0, [])
	var a := spawn_zombie("walker", s1, 400.0, false)
	a.speed = 0.0
	await _secs(0.6)
	await release.call(a, Vector3.ZERO, _part_pos(a, "torso"))
	await frames.call("t1_trinity", 8, (player.pos + s1) * 0.5 + Vector3(0, 1, 0))
	await _secs(0.4)
	await _shot_at(out, "t2_trinity_hit", s1 + Vector3(0, 1, 0))
	print("trinity: hp ", roundi(a.hp))
	player.bow.perks = []
	Bow.grant_perk(player.bow, "rime")
	Bow.grant_perk(player.bow, "homing")
	_bow_look()
	var s2 := _open_spot(Vector3(1, 0, -1).normalized(), 10.0, [s1])
	var b := spawn_zombie("walker", s2, 400.0, false)
	b.speed = 0.0
	await _secs(0.6)
	var side := (s2 - player.pos).cross(Vector3.UP).normalized()
	await release.call(b, -side * 2.2, null)
	await frames.call("h1_homing", 8, (player.pos + s2) * 0.5 + Vector3(0, 1, 0))
	await _secs(0.3)
	print("homing: chilled ", b.chill > 0.0)
	player.bow.perks = []
	Bow.grant_perk(player.bow, "acid")
	Bow.grant_perk(player.bow, "ricochet")
	_bow_look()
	var s3 := _open_spot(Vector3(-1, 0, -1).normalized(), 8.0, [s1, s2])
	var trio: Array = []
	for off: Vector3 in [Vector3.ZERO, Vector3(-3.0, 0, -1.5), Vector3(-0.5, 0, -4.0)]:
		var z := spawn_zombie("walker", s3 + off, 400.0, false)
		z.speed = 0.0
		trio.append(z)
	await _secs(0.6)
	await release.call(trio[0], Vector3.ZERO, null)
	await frames.call("r1_ricochet", 12, s3 + Vector3(-1.2, 1, -1.5))
	print("ricochet: acid on ", trio.filter(func(z: Variant) -> bool: return not is_instance_valid(z) or (z as Zombie).acid > 0.0 or not (z as Zombie).alive).size(), " of 3")
	player.bow.perks = []
	Bow.grant_perk(player.bow, "reaper")
	_bow_look()
	player.ammo = 20
	var s4 := _open_spot(Vector3(0.3, 0, -1).normalized(), 6.0, [s1, s2, s3])
	var d := spawn_zombie("walker", s4, 10.0, false)
	d.speed = 0.0
	await _secs(0.6)
	await release.call(d, Vector3.ZERO, null)
	for k in 6:
		await _secs(0.06)
		await _shot_at(out, "k1_reaper_%02d" % k, (player.pos + s4) * 0.5 + Vector3(0, 1, 0))
	print("reaper: ammo ", player.ammo, " (fired one from 20)")
	player.bow.perks = []
	Bow.grant_perk(player.bow, "livewire")
	Bow.grant_perk(player.bow, "graviton")
	_bow_look()
	var s5 := _open_spot(Vector3(-0.3, 0, -1).normalized(), 4.0, [s1, s2, s3, s4])
	var away := (s5 - player.pos).normalized()
	var row: Array = []
	for k in 4:
		var z := spawn_zombie("walker", s5 + away * 2.2 * k + away.cross(Vector3.UP) * (0.4 if k % 2 == 1 else -0.3), 120.0, false)
		z.speed = 0.0
		row.append(z)
	await _secs(0.6)
	var t_end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < t_end:
		script_target = s5 + away * 3.0 + Vector3(0, 1, 0)
		await get_tree().process_frame
	player.cool = 0.0
	var gshot := player._fire()
	var gorigin := rig.bow_tip()
	waves.volley(gorigin, s5 + away * 3.0 - gorigin, gshot)
	sfx.play("graviton", gorigin)
	rig.release()
	for k in 8:
		await _secs(0.05)
		await _shot_at(out, "g1_graviton_%02d" % k, s5 + away * 3.0 + Vector3(0, 1, 0))
	print("graviton: hit ", row.filter(func(z: Variant) -> bool: return not is_instance_valid(z) or (z as Zombie).hp < 120.0).size(), " of 4, cells ", snappedf(player.cells, 0.1))
	var o := odditron if odditron else Odditron.new()
	o.shown = "acid"
	o.upgrade = true
	o.use = "ready"
	if o != odditron:
		hud.roll = o.showing()
	await _secs(0.3)
	await _shot_at(out, "s1_swap", player.pos)
	o.use = ""
	o.shown = ""
	o.upgrade = false
	hud.roll = {}
	if o != odditron:
		o.free()
	get_tree().quit()


func _acid_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var acid := { "color": Bow.PERKS.acid.color, "acid": true }
	var s5 := _open_spot(Vector3(0, 0, -1), 5.0, [])
	var e := spawn_zombie("walker", s5, 2000.0, false)
	var f := spawn_zombie("walker", s5 + Vector3(1.6, 0, 0.3), 400.0, false)
	e.speed = 0.0
	f.speed = 0.0
	await _secs(0.8)
	effects.roll = func() -> float: return 0.5   # corroding, not melted
	await _demo_fire(e, "torso", 0.4, 10.0, 0.9, 0.0, false, acid)
	await _secs(0.8)
	await _shot_at(out, "a1_corroding", s5 + Vector3(0.8, 1, 0))
	effects.roll = func() -> float: return 0.01
	await _demo_fire(f, "torso", 0.4, 10.0, 0.9, 0.0, false, acid)
	for k in 4:
		await _secs(0.3)
		effects.roll = randf
		await _shot_at(out, "a2_melt_%d" % k, s5 + Vector3(0.8, 0.8, 0))
	print("acid: corroding ", e.acid > 0.0, " melted ", not is_instance_valid(f) or not f.alive)
	get_tree().quit()


## Headless check of the lake round on the real map: wave 7 from the square, what spawns and where.
func _lake_probe() -> void:
	scripted = true
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 20)
	print("lake spots ", horde.lake_spots.size(), " lake_round(7) ", Horde.lake_round(7), " count ", Horde.round_count(7))
	await _secs(0.5)
	_dbg_kill_all()
	horde.to_spawn = 0
	horde.start_wave(7)
	horde.nav.update(player.pos.x, player.pos.z)
	var reach := 0
	for sp: Array in horde.lake_spots:
		if horde.nav.dist_at((sp[1] as Vector3).x, (sp[1] as Vector3).z) < Nav.FAR:
			reach += 1
	for sp: Array in horde.lake_spots.slice(0, 6):
		var l: Vector3 = sp[1]
		var c := horde.nav.cell_of(l.x, l.z)
		print("spot ", l, " cell ", c, " blocked ", horde.nav.blocked[c] if c >= 0 else -1, " dist ", horde.nav.dist[c] if c >= 0 else -1, " area ", slice.built.layout.area_at(l.x, l.z))
	print("player cell ", horde.nav.cell_of(player.pos.x, player.pos.z), " d ", horde.nav.dist_at(player.pos.x, player.pos.z), " bounds ", horde.grid.bounds)
	print("hold ", horde.hold, " reachable spots ", reach, " direct spawn ", horde.spawn("lurker", 50.0, player.pos))
	for k in 12:
		await _secs(1.0)
		var near := INF
		var kinds := {}
		for z: Zombie in horde.zombies:
			if z.alive:
				near = minf(near, z.pos.distance_to(player.pos))
				kinds[z.variant] = int(kinds.get(z.variant, 0)) + 1
		print("t ", k + 1, " state ", horde.state, " round ", horde.round, " to_spawn ", horde.to_spawn, " alive ", kinds, " nearest %.1f" % near)
	get_tree().quit()


## The lake aliens (frames for a look at them): one standing, one trotting, one bounding out of the water.
func _lurker_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	daylight.set_time(1.0)
	var spot: Array = horde.lake_spots[0]
	var best := INF
	for s: Array in horde.lake_spots:
		var d := (s[1] as Vector3).distance_to(Vector3(-8, 0, -40))
		if d < best:
			best = d
			spot = s
	var shore: Vector3 = spot[1]
	var away := (shore - Vector3((spot[0] as Vector3).x, 0, (spot[0] as Vector3).z)).normalized()
	player.pos = shore + away * 4.0
	cam.zoom = 0.3
	script_target = shore
	sight.on = false
	cam.snap(player.pos)
	await _secs(0.5)
	var a := spawn_zombie("lurker", shore + away * 3.0 + away.cross(Vector3.UP) * 1.5, 100.0, false)
	a.speed = 0.0
	await _secs(0.6)
	await _shot_at(out, "l1_standing", a.pos + Vector3(0, 0.5, 0))
	var vis := 0
	for m in a.meshes:
		if m and (m as MeshInstance3D).is_visible_in_tree():
			vis += 1
	var b := spawn_zombie("lurker", shore + away.cross(Vector3.UP) * -3.0, 100.0, false)
	for k in 4:
		await _secs(0.12)
		await _shot_at(out, "l2_trot_%d" % k, b.pos + Vector3(0, 0.5, 0))
	slice.lake.frenzy_to = 1.0
	var c: Zombie = horde._spawn_from_lake("lurker", 100.0, player.pos)
	for k in 5:
		await _secs(0.17)
		await _shot_at(out, "l3_emerge_%d" % k, c.pos + Vector3(0, 0.8, 0))
	daylight.set_time(0.0)
	await _secs(2.0)
	await _shot_at(out, "l4_night", player.pos)
	print("lurker demo done")
	get_tree().quit()


func _perks_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var perk := func(id: String) -> Dictionary:
		var p: Dictionary = { "color": Bow.PERKS[id].color }
		p.merge(Bow.PERKS[id].get("set", {}))
		return p
	var s1 := _open_spot(Vector3(0, 0, -1), 7.0, [])
	var a := spawn_zombie("walker", s1, 400.0, false)
	var b := spawn_zombie("walker", s1 + Vector3(0.8, 0, 0.3), 400.0, false)
	a.speed = 0.0
	b.speed = 0.0
	await _secs(0.6)
	await _demo_fire(a, "torso", 0.4, 10.0, 0.9, 0.0, false, perk.call("ember"))
	await _secs(1.5)
	await _shot_at(out, "p1_ember", s1 + Vector3(0, 1, 0))
	print("ember: burning ", a.burn > 0.0, " / spread ", b.burn > 0.0, " hp ", roundi(a.hp))
	var s2 := _open_spot(Vector3(1, 0, -1).normalized(), 7.0, [s1])
	var c := spawn_zombie("walker", s2, 300.0, false)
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
		var z := spawn_zombie("walker", s3 + Vector3(-2.2 * k, 0, -0.6 * k), 400.0, false)
		z.speed = 0.0
		line.append(z)
	await _secs(0.6)
	await _demo_fire(line[0], "torso", 0.4, 10.0, 0.9, 0.0, false, perk.call("livewire"))
	await _secs(0.05)
	await _shot_at(out, "p4_livewire", s3 + Vector3(-3.3, 1, -0.9))
	await _secs(0.35)
	await _shot_at(out, "p5_locked_up", s3 + Vector3(-3.3, 1, -0.9))
	print("livewire: hit ", line.filter(func(z: Zombie) -> bool: return z.hp < z.max_hp).size(), "/4")
	Bow.grant_perk(player.bow, "splinter")
	Bow.grant_perk(player.bow, "ember")
	var s4 := _open_spot(Vector3(0, 0, -1), 5.0, [s1, s2, s3])
	script_target = s4
	await _secs(0.6)
	var shot := player.bow.duplicate()
	shot.range = 40.0
	shot.color = Bow.PERKS.ember.color
	var origin := rig.bow_tip()
	sfx.shoot(origin, arrows.volley(origin, (s4 + Vector3(0, 0.05, 0) - origin).normalized(), shot))
	rig.release()
	await _secs(0.5)
	await _shot_at(out, "p6_splinter_fire", s4)
	print("splinter: fx ", fx.n, " kills ", combat.stats.kills)
	get_tree().quit()


## Waits until an explosive arrow has lodged (or `limit` s pass).
func _until_armed(limit := 2.0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while bombs.list.is_empty() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


## `-- --blast <dir>`: the explosive arrow. One lodged in a walker (the glow, the burst from the inside,
## what's left), then one in the ground among four (chips, the kills, a survivor down to a crawler).
func _blast_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	player.pos = Vector3(4, 0, 18)
	cam.snap(player.pos)
	var s1 := _open_spot(Vector3(0, 0, -1), 7.0, [])
	var z := spawn_zombie("walker", s1, 90.0, false)
	z.speed = 0.0
	await _secs(0.6)
	await _demo_fire(z, "torso", 0.6, 10.0, 0.3, 0.0, true)
	await _until_armed()
	var at := s1 + Vector3(0, 1.1, 0)
	await _secs(0.35)
	await _shot_at(out, "b1_fuse", at)
	while not bombs.list.is_empty():
		await get_tree().process_frame
	await _secs(0.05)
	await _shot_at(out, "b2_burst", at)
	await _secs(1.4)
	await _shot_at(out, "b3_after", at)
	var far := 0.0
	for c in corpses.list:
		for pp in (c as Ragdoll).parts:
			if pp.body:
				far = maxf(far, Vector2((pp.body as Node3D).global_position.x - s1.x, (pp.body as Node3D).global_position.z - s1.z).length())
	print("inside: furthest piece %.1f m" % far)
	print("inside: alive ", is_instance_valid(z) and z.alive, " kills ", combat.stats.kills, " limbs ", combat.stats.limbs)
	var away := -cam.global_transform.basis.z  # up the screen: nothing between it and the camera
	away.y = 0.0
	var s2 := _open_spot(away.normalized(), 7.0, [s1])
	var group: Array = []
	for k in 3:
		var a := TAU * k / 3.0
		var zz := spawn_zombie("walker", s2 + Vector3(sin(a), 0, cos(a)) * 1.1, 90.0, false)
		zz.speed = 0.0
		group.append(zz)
	var tough := spawn_zombie("brute", s2 + Vector3(0, 0, 1.6), 4000.0, false)
	tough.speed = 0.0
	await _secs(0.6)
	combat.roll = func() -> float: return 0.4
	script_target = s2
	await _secs(0.5)
	var shot := Bow.create()
	shot.power = 0.6
	shot.dmg = 45.0
	shot.range = 40.0
	shot.explosive = true
	var origin := rig.bow_tip()
	sfx.shoot(origin, arrows.fire(origin, (s2 + Vector3(0, 0.05, 0) - origin).normalized(), shot))
	rig.release()
	await _until_armed()
	await _secs(0.3)
	await _shot_at(out, "b4_ground_fuse", s2)
	while not bombs.list.is_empty():
		await get_tree().process_frame
	await _secs(0.05)
	await _shot_at(out, "b5_ground_burst", s2)
	await _secs(1.5)
	await _shot_at(out, "b6_ground_after", s2 + Vector3(0, 0, 1))
	tough.speed = 1.0
	await _secs(2.0)
	await _shot_at(out, "b7_crawler", tough.pos)
	print("ground: group dead ", group.filter(func(g) -> bool: return not is_instance_valid(g) or not (g as Zombie).alive).size(),
		"/3, tough alive ", tough.alive, " crawler ", tough.crawler, " kills ", combat.stats.kills, " fx ", fx.n)
	get_tree().quit()


## The first wall (not rock or stone) 4–8 m out from `from` in one of 16 directions: [wall point, dir].
func _find_wall(from: Vector3) -> Array:
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var p0 := from + Vector3(0, 1.2, 0)
		var th := slice.grid.ray_segment(p0 + d * 4.0, p0 + d * 8.0)
		if not th.is_empty() and th.collider.kind != "rock" and th.collider.kind != "stone" \
				and slice.grid.ray_segment(p0, p0 + d * 4.0).is_empty():
			return [th.point, d]
	return []


## A spot `dist` out from the hunter, in clear view (nothing in the way at chest height), trying the
## preferred direction first and then turning; never one of `taken`.
func _open_spot(pref: Vector3, dist: float, taken: Array) -> Vector3:
	var base := atan2(pref.x, pref.z)
	for k in 24:
		var a := base + (k / 2 + 1) * 0.26 * (1 if k % 2 == 0 else -1) if k > 0 else base
		var d := Vector3(sin(a), 0, cos(a))
		var at := player.pos + d * dist
		var p0 := player.pos + Vector3(0, 1.2, 0)
		if not slice.grid.ray_segment(p0, at + Vector3(0, 1.2, 0)).is_empty() or slice.grid.resolve(at, 0.6) != at:
			continue
		if taken.any(func(t: Vector3) -> bool: return t.distance_to(at) < 3.0):
			continue
		return at
	return player.pos + pref * dist


func _gore_demo(dir: String) -> void:
	var out := ProjectSettings.globalize_path(dir) if dir.begins_with("res://") else dir
	DirAccess.make_dir_recursive_absolute(out)
	scripted = true
	horde.timer = INF
	player.max_hp = 1e9
	player.hp = 1e9
	var found := []
	for c: Vector3 in [Vector3(4, 0, 18), Vector3(-6, 0, 10), Vector3(12, 0, 6), Vector3(0, 0, 0), Vector3(-10, 0, 24)]:
		found = _find_wall(c)
		if not found.is_empty():
			player.pos = c
			break
	if found.is_empty():
		print("gore demo: no wall found")
		get_tree().quit()
		return
	cam.snap(player.pos)
	var wall: Vector3 = found[0]
	var wd: Vector3 = found[1]
	var z := spawn_zombie("walker", Vector3(wall.x, 0, wall.z) - wd * 1.6, 90.0, false)
	z.speed = 0.0
	await _secs(0.6)
	await _demo_fire(z, "torso", 0.95, 400.0, 0.99)
	await _secs(0.25)
	await _shot_at(out, "g1_pinned", wall)
	await _secs(1.6)
	await _shot_at(out, "g1b_hanging", wall)
	print("pinned: ", combat.stats.pinned, " corpse pinned ", is_instance_valid(z) == false and corpses.list.back().pinned())
	var side := Vector3(-wd.z, 0, wd.x)
	var taken: Array = [Vector3(wall.x, 0, wall.z) - wd * 1.6]
	var s2 := _open_spot(side, 6.0, taken)
	taken.append(s2)
	var z2 := spawn_zombie("walker", s2, 90.0, false)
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
	var z3 := spawn_zombie("walker", s3, 90.0, false)
	await _secs(0.6)
	await _demo_fire(z3, "armUL", 0.8, 5.0, 0.0, 0.05)
	await _secs(0.15)
	await _shot_at(out, "g3_arm_off", z3.pos + Vector3(0, 1.0, 0))
	await _secs(1.0)
	await _shot_at(out, "g3b_still_coming", z3.pos + Vector3(0, 1.0, 0))
	print("arm: alive ", z3.alive, " arm off ", z3.mesh_of("armUL") == null or z3.mesh_of("armLL") == null, " limbs ", combat.stats.limbs)
	var s4 := _open_spot(-wd, 7.0, taken)
	var z4 := spawn_zombie("walker", s4, 90.0, false)
	await _secs(0.6)
	await _demo_fire(z4, "legUL", 0.8, 5.0, 0.0)
	await _secs(0.2)
	await _shot_at(out, "g4_leg_off", z4.pos + Vector3(0, 0.6, 0))
	await _secs(2.0)
	await _shot_at(out, "g4b_crawling", z4.pos + Vector3(0, 0.4, 0))
	while is_instance_valid(z4) and z4.alive and Vector2(z4.pos.x - player.pos.x, z4.pos.z - player.pos.z).length() > 1.4:
		script_target = z4.pos
		await get_tree().process_frame
	await _secs(0.5)
	await _shot_at(out, "g4c_biting", player.pos)
	print("crawler: ", z4.crawler, " speed ", z4.speed, " hp ", player.hp)
	z3.speed = 0.0
	await _secs(5.0)
	await _shot_at(out, "g5_pools", wall)
	print("gore: drops %d decals %d gibs %d pools %d corpses %d" % [gore.p_n, gore.d_count, gore.g_count, gore.pools.size(), corpses.list.size()])
	get_tree().quit()


func _horde_perf(n_zombies := 30, n_bodies := 20) -> void:
	scripted = true
	horde.timer = INF
	player.pos = Vector3(4, 0, 20)
	player.max_hp = 1e9
	player.hp = 1e9
	cam.snap(player.pos)
	script_target = Vector3(4, 0, 14)
	# 20 bodies on the ground first (spec: 60 fps with 30 zombies and 20 ragdolls)
	for k in n_bodies:
		var a := TAU * k / float(n_bodies) + 0.1
		var zd := spawn_zombie("walker", player.pos + Vector3(sin(a), 0, cos(a)) * (3.0 + float(k % 4)), 90.0, false)
		combat.kill(zd, "torso", _part_pos(zd, "torso"), Vector3(sin(a), 0, cos(a)), 0.6)
	await _secs(0.3)
	for k in n_zombies:
		var a := TAU * k / float(n_zombies)
		var r := 6.0 + 8.0 * float(k % 3) / 2.0
		spawn_zombie(["walker", "walker", "jogger", "runner", "brute"][k % 5], player.pos + Vector3(sin(a), 0, cos(a)) * r, 90.0, false)
	await _secs(1.0)
	var frames := 0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	# CPU work per frame (vsync hides the headroom): process, physics (FrameTimer: the engine's
	# monitors are per-second peaks), the renderer's CPU side; the rest of the frame is "other"
	var sums := { "process": 0.0, "physics": 0.0, "render": 0.0, "gpu": 0.0 }
	var peaks := { "process": 0.0, "physics": 0.0, "render": 0.0 }
	var spikes: Array = []
	var ticks0 := frame_timer.ticks
	while Time.get_ticks_usec() - t0 < 6000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ft := (now - last) / 1000.0
		worst = maxf(worst, ft)
		last = now
		frames += 1
		var w := { "process": float(frame_timer.last.process), "physics": float(frame_timer.last.physics),
			"render": RenderingServer.viewport_get_measured_render_time_cpu(vp),
			"gpu": RenderingServer.viewport_get_measured_render_time_gpu(vp) }
		for k: String in w:
			sums[k] += float(w[k])
			if peaks.has(k):
				peaks[k] = maxf(peaks[k], float(w[k]))
		if ft > 18.0:
			spikes.append("%.1f ms (process %.1f physics %.1f render %.1f; %s)" % [ft, w.process, w.physics, w.render,
				", ".join(perf.keys().map(func(k: String) -> String: return "%s %.1f" % [k, perf[k]]))])
	var avg := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("horde perf: %d zombies, %d ragdolls, %d frames, avg %.2f ms (%.0f fps), worst %.2f ms" % [horde.alive_count(),
		corpses.list.size(), frames, avg, 1000.0 / avg, worst])
	var ticks := maxi(1, frame_timer.ticks - ticks0)
	print("  cpu per frame avg: process %.2f physics %.2f render %.2f other %.2f (gpu %.2f) · peaks process %.2f physics %.2f render %.2f" % [
		sums.process / frames, sums.physics / frames, sums.render / frames,
		avg - (sums.process + sums.physics + sums.render) / frames, sums.gpu / frames, peaks.process, peaks.physics,
		peaks.render])
	print("  physics per tick avg %.2f (%d ticks)" % [sums.physics / ticks, ticks])
	print("  sections: %s" % ", ".join(perf.keys().map(func(k: String) -> String: return "%s %.2f" % [k, perf[k]])))
	print("  draw calls %d objects %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	for sp: String in spikes.slice(0, 6):
		print("  spike " + sp)
	get_tree().quit()
