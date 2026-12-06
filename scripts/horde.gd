class_name Horde
extends Node3D
## The zombies and the waves that bring them (web main.js waves & spawning). Waves grow in size and
## health and blend in faster and bigger types; each zombie rises at a spawn point 11–48 m from the
## hunter that the flow field can reach, picked from the ten nearest so pressure follows him. Between
## waves there's a 30 s break (N calls the next one early). Stragglers lost far from him are recycled
## so a wave can always end. Owns the zombie nodes and the flow field toward the hunter.

const FIRST_DELAY := 8.0
const BREAK := 30.0             # time between waves to bench, roll, quest
const SPAWN_MIN := 11.0
const SPAWN_MAX := 48.0
const LOST_PATH := 64.0         # m of path from the hunter
const LOST_T := 8.0             # seconds that far before a zombie is recycled
## The last of a wave can't be left to drag it out (user, 2026-12-05): alone LONE_RUN s, it starts to run, faster and
## faster to LONE_MAX x its pace; alone LONE_END s, it sinks away and the wave's over.
const LONE_RUN := 20.0
const LONE_RAMP := 0.05         # x its pace gained a second once it runs
const LONE_MAX := 2.6
const LONE_END := 120.0
const NAV_EVERY := 0.25
## The first waves are easy: more zombies each wave, but they stay soft, slow and few at a time; the climb
## starts after.
const EASY := 10

var zombies: Array = []         # Zombie, alive and dead (bodies stay until they've sunk)
var spawns: Array[Vector2] = []
var spawn_kinds: Array[String] = []   # each spawn's lair (MapBuilder.lairs: "trail", "grave", "mire", "strand", "pit", "hatch"), "" for the walls'
## Lairs a zombie walks out of standing, rather than clawing up out of the ground.
const WALK_OUT := ["trail"]
var grid: WorldGrid
var nav: Nav
var looks: Array = []          # zombie look templates (hidden children of `templates`, duplicated per zombie)
var templates: Node3D
var defs: Array = []
var clips: ZombieClips
var corpses: Corpses            # where the dead go (null: next to the horde, uncounted)
var round := 0
var state := "break"            # "break" | "active"
var timer := FIRST_DELAY
var hold := false               # debug: no new spawns, the break clock stops
var to_spawn := 0
var spawn_t := 0.0
var nav_t := 0.0
var events: Array = []          # { kind: "wave_start", round } | { kind: "wave_end", round }
var gaoler_wanted := false      # the lift's cog is still on him (Game sets it from Lift.held)
var gaoler_beat := {}           # { beat: Vector2, r } where he rises (the map's lift.gaoler)
var gaoler: Zombie = null
var patrol_nav: Nav            # the gaoler's field to his next point (rebuilt with `nav`: its mirror)
var _gaoler_t := 0.0            # s till he's tried for again
var gaoler_walks := false       # he walks this round (only if his hand bell was rung the round before)
var gaoler_called := false      # his hand bell's been rung (HandBell): he walks the next round for certain
var roll: Callable = randf      # the dice (tests load them)
var lone_t := 0.0               # s the wave's been down to its last one (to come or up)


## A wave's zombies, the classic round-based solo curve: 6, 8, 13, 18, then 24 x r/5 to wave 9, 24 x 0.15r
## after (wave 10: 36, 15: 54, 18: 65, 20: 72).
static func wave_count(r: int) -> int:
	return mini(roundi(raw_count(r) * trim(r)), CAP)


## Fewer and tougher later on (user, 2026-12-06: "its a bit tedious killing 60+ zombies"): from wave 8 the count
## tapers to TRIM_TO of the old curve by wave 15, never past CAP; each zombie's health makes up what the wave lost
## (`toughen`), so a wave's whole is as hard as it was.
const TRIM_FROM := 7
const TRIM_OVER := 8
const TRIM_TO := 0.65
const CAP := 45


## The old curve: 6, 8, 13, 18, then 24 x r/5 to wave 9, 24 x 0.15r after.
static func raw_count(r: int) -> int:
	if r <= 4:
		return [6, 8, 13, 18][maxi(r, 1) - 1]
	return roundi(24.0 * (r / 5.0 if r < 10 else 0.15 * r))


static func trim(r: int) -> float:
	return 1.0 - (1.0 - TRIM_TO) * clampf(float(r - TRIM_FROM) / TRIM_OVER, 0.0, 1.0)


## x each zombie's health for the ones the wave no longer brings.
static func toughen(r: int) -> float:
	return float(raw_count(r)) / float(maxi(1, wave_count(r)))


## A wave's zombie health (x a type's `hp`; then x `toughen` from wave 8): 60, +6 a wave to 114 at wave 10 (EASY), then x1.13 a wave (wave
## 15: 210, 20: 387). The plain bow takes two torso shots to wave 6, three after; a damage rank two to wave
## 10, three ranks one. Past wave 20, x1.195 a wave: 387 at 20, ~2300 at 30, so a body shot from the best bow
## doesn't kill one outright.
const LATE := 20
const LATE_GROWTH := 1.195


static func wave_hp(r: int) -> float:
	return base_hp(r) * toughen(r)


static func base_hp(r: int) -> float:
	if r <= EASY:
		return 60.0 + 6.0 * (r - 1)
	return 114.0 * pow(1.13, mini(r, LATE) - EASY) * pow(LATE_GROWTH, maxi(0, r - LATE))


## How many may be up at once: 7 to 16 through the easy waves, then +2 a wave to 24.
static func max_alive(r: int) -> int:
	return 6 + r if r <= EASY else mini(24, 16 + 2 * (r - EASY))


## Seconds between rising zombies: 2.1 to 1.6 through the easy waves, then quicker to 0.5.
static func spawn_gap(r: int) -> float:
	return 2.2 - 0.06 * r if r <= EASY else maxf(0.5, 1.6 - 0.1 * (r - EASY))


## Slow walkers only at first; faster, tougher and bigger types blend in as rounds climb: through the easy
## waves walkers and a few joggers (from wave 5, about 1 in 4 by wave 10); sprinters (runners) and brutes
## from wave 11, hulks 15.
static func wave_mix(r: int) -> Dictionary:
	var hard := r - EASY
	return {
		"walker": 1.0 if hard <= 0 else maxf(0.3, 1.0 - 0.07 * hard),
		"jogger": minf(0.5, 0.06 * (r - 4)) if r >= 5 else 0.0,
		"runner": minf(0.35, 0.05 * hard) if hard > 0 else 0.0,
		"brute": minf(0.2, 0.04 * hard) if hard > 0 else 0.0,
		"hulk": minf(0.1, 0.02 * (hard - 4)) if hard > 4 else 0.0,
		# knights: rare, from wave 12
		"knight": minf(0.08, 0.015 * (hard - 1)) if hard > 1 else 0.0,
	}


## Past the easy waves the shamblers quicken: +2.5% a wave from wave 11 to +50% at wave 30. Not runners: they
## already sprint near the hunter's own pace.
const PACE_STEP := 0.025
const PACE_CAP := 1.5
const PACED := ["walker", "jogger", "brute", "knight", "hulk", "gaoler"]


static func pace(r: int) -> float:
	return minf(PACE_CAP, 1.0 + PACE_STEP * maxi(0, r - EASY))


## Scrap on ordinary zombies: none through wave 5, then more of them wear some each wave, to half.
static func scrap_chance(r: int) -> float:
	return clampf(0.06 * (r - 5), 0.0, 0.5)


## The lake round: the night wave of each cycle (Daylight.is_night) is all lake aliens (Zombie "lurker"), fewer
## than a wave's zombies (LAKE_COUNT), each bounding out of the lake onto its shore (lake_spots) with its eyes
## alight in the lake's colour; the lake itself (LakeGlow.frenzy) roaring all through it (Game).
const LAKE_COUNT := 1.0 / 3.0   # a third of a wave
## The lake round's dead are the round's zombies, up out of the ground, their eyes
## lit. (The lurker itself is kept, unspawned.)
const LAKE_ALIENS := 0.0
const LAKE_STRONG := 2.0          # the lake round's zombies: twice the health and the bite
const LAKE_FAST := 1.3            # and a bit quicker
const LAKE_EYES := Color("#8ffff0")   # LakeGlow.COLOR
var lake_spots: Array = []      # [water: Vector3 (under the surface), shore: Vector3] where they come out (set_lake)


static func lake_round(r: int) -> bool:
	return Daylight.is_night(r)


## How many come in wave `r`: wave_count, fewer in the lake round.
static func round_count(r: int) -> int:
	return maxi(1, roundi(wave_count(r) * LAKE_COUNT)) if lake_round(r) else wave_count(r)


static func pick_variant(r: int) -> String:
	if lake_round(r) and LAKE_ALIENS > 0.0 and randf() < LAKE_ALIENS:
		return "lurker"
	var mix := wave_mix(r)
	var total := 0.0
	for k in mix:
		total += float(mix[k])
	var x := randf() * total
	for k in mix:
		x -= float(mix[k])
		if x <= 0.0:
			return k
	return "walker"


## spawn_points: [[x, z, zone]...] (meta.spawns) or Vector2s. Takes ownership of `looks_` (detached
## nodes from Zombie.load_looks): they're kept hidden under this node so they're freed with it.
func setup(grid_: WorldGrid, spawn_points: Array, looks_: Array, defs_: Array, clips_: ZombieClips) -> Horde:
	grid = grid_
	nav = Nav.new(grid, grid.bounds)
	for s in spawn_points:
		spawns.append(s if s is Vector2 else Vector2(float(s[0]), float(s[1])))
		spawn_kinds.append(String(s[3]) if s is Array and s.size() > 3 else "")
	templates = Node3D.new()
	templates.name = "templates"
	templates.visible = false
	add_child(templates)
	for l: Node3D in looks_:
		templates.add_child(l)
	looks = looks_
	defs = defs_
	clips = clips_
	return self


## The dead up and walking this wave (not the gaoler on his beat, nor a resident: they're no part of it).
func alive_count() -> int:
	var n := 0
	for z: Zombie in zombies:
		if z.alive and z.patrol.is_empty() and z.resident == "":
			n += 1
	return n


## Still to come this wave plus those up and walking.
func left() -> int:
	return to_spawn + alive_count()


## N: cut the break short.
func call_next() -> bool:
	if state != "break" or timer <= 1.0:
		return false
	timer = 0.01
	return true


func start_wave(r: int) -> void:
	round = r
	state = "active"
	to_spawn = round_count(r)
	spawn_t = 1.5
	gaoler_walks = gaoler_called
	gaoler_called = false
	events.append({ "kind": "wave_start", "round": r })


func _end_wave() -> void:
	if is_instance_valid(gaoler) and gaoler.alive:
		gaoler.fade_out()
	state = "break"
	timer = BREAK
	events.append({ "kind": "wave_end", "round": round })


## A zombie at `at` (rising out of the ground facing `face`, or standing).
func spawn_at(variant: String, at: Vector3, base_hp: float, rising := true, face := Vector3.ZERO) -> Zombie:
	var z := Zombie.new()
	z.corpses = corpses
	add_child(z)
	z.setup((looks[randi() % looks.size()] as Node3D).duplicate(), defs, clips, variant, base_hp, at, rising, face)
	zombies.append(z)
	return z


## A zombie rising at a spawn point the hunter can be reached from, 11–48 m away, one of the ten
## nearest; null if none fits right now (or another is already standing on it).
func spawn(variant: String, base_hp: float, hunter: Vector3) -> Zombie:
	if variant == "lurker" and not lake_spots.is_empty():
		return _spawn_from_lake(variant, base_hp, hunter)
	return _spawn_on_land(variant, base_hp, hunter)


func _spawn_on_land(variant: String, base_hp: float, hunter: Vector3) -> Zombie:
	var cands: Array = []
	for i in spawns.size():
		var s := spawns[i]
		var d := Vector2(s.x - hunter.x, s.y - hunter.z).length()
		if d < SPAWN_MIN or d > SPAWN_MAX or nav.dist_at(s.x, s.y) >= Nav.FAR:
			continue
		cands.append([d, i])
	if cands.is_empty():
		return null
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var si: int = cands[randi() % mini(10, cands.size())][1]
	var s := spawns[si]
	var lair: String = spawn_kinds[si] if si < spawn_kinds.size() else ""
	for z: Zombie in zombies:
		if z.alive and absf(z.pos.x - s.x) < 1.0 and absf(z.pos.z - s.y) < 1.0:
			return null
	var at := Vector3(s.x + randf_range(-0.4, 0.4), 0, s.y + randf_range(-0.4, 0.4))
	var z := spawn_at(variant, at, base_hp, not lair in WALK_OUT, hunter)
	if lair != "":
		events.append({ "kind": "lair", "lair": lair, "at": at })
	if variant in PACED:   # (over the walk clip's own cap: the walk just plays faster)
		z.speed *= pace(round)
	if lake_round(round) and not z.quad:   # (an alien lights its own, and stays as it is)
		z.light_eyes(LAKE_EYES)
		z.hp *= LAKE_STRONG
		z.max_hp *= LAKE_STRONG
		z.dmg *= LAKE_STRONG
		z.speed *= LAKE_FAST
	if variant == "knight":
		Armor.dress(z, "plate", Armor.PARTS, base_hp)
	elif variant in ["walker", "jogger", "brute"] and randf() < scrap_chance(round):
		Armor.dress(z, "scrap", Armor.scrap_parts(randf()), base_hp)
	return z


## The wave's last one, left alone: after LONE_RUN s it runs, quicker every second; after LONE_END s it sinks away
## (Zombie.fade_out) and, gone, the wave ends. Timed by the wave, not the zombie, so a straggler recycled near him
## doesn't start the clock again.
func _lone(dt: float) -> void:
	if to_spawn + alive_count() != 1:
		lone_t = 0.0
		return
	var was := lone_t
	lone_t += dt
	for z: Zombie in zombies:
		if not z.alive or not z.patrol.is_empty() or z.resident != "" or z.rise > 0.0 or z.fade_t >= 0.0:
			continue
		if not z.has_meta("pace"):
			z.set_meta("pace", z.speed)
		if lone_t >= LONE_END:
			z.fade_out()
			events.append({ "kind": "lone_gone", "at": z.pos })
		elif lone_t >= LONE_RUN:
			z.speed = float(z.get_meta("pace")) * minf(LONE_MAX, 1.4 + (lone_t - LONE_RUN) * LONE_RAMP)
			if was < LONE_RUN:
				events.append({ "kind": "lone_runs", "at": z.pos })


## Whether the gaoler should rise next: a dark round, the cog still on him, and he isn't up already.
func gaoler_due() -> bool:
	# not while he lies dead and not yet cleared away either: a second would rise over the first
	return gaoler_wanted and not gaoler_beat.is_empty() and gaoler_walks and not is_instance_valid(gaoler)


## The gaoler, at a spawn point on his beat the hunter can be reached from (not too near him; any distance
## off: he walks the beat, not to the hunter); false if none fits now.
func _spawn_gaoler(hunter: Vector3) -> bool:
	var beat: Vector2 = gaoler_beat.beat
	var cands: Array = []
	for s in spawns:
		if s.distance_to(beat) > float(gaoler_beat.r):
			continue
		if Vector2(s.x - hunter.x, s.y - hunter.z).length() < SPAWN_MIN or nav.dist_at(s.x, s.y) >= Nav.FAR:
			continue
		cands.append(s)
	if cands.is_empty():
		return false
	var s: Vector2 = cands[randi() % cands.size()]
	var z := spawn_at("gaoler", Vector3(s.x + randf_range(-0.4, 0.4), 0, s.y + randf_range(-0.4, 0.4)), wave_hp(round), true, hunter)
	z.speed *= pace(round)
	Gaoler.dress(z)
	var beat_pts: Array = gaoler_beat.get("patrol", [])
	if not beat_pts.is_empty():
		if patrol_nav == null:
			patrol_nav = Nav.new(nav.grid, nav.grid.bounds, nav.cell)
			nav.mirror = patrol_nav
		z.patrol = beat_pts
		z.patrol_nav = patrol_nav
		var near_i := 0
		for i in beat_pts.size():
			if (beat_pts[i] as Vector2).distance_to(s) < (beat_pts[near_i] as Vector2).distance_to(s):
				near_i = i
		z.patrol_to(near_i)
	gaoler = z
	events.append({ "kind": "gaoler", "at": z.pos })
	return true


## Where the lake's water meets land it can be walked from: along each water rect's edges every 2 m, a point
## 1.4 m out in the water and one 1.6 m in on dry, clear ground.
func set_lake(rects: Array) -> void:
	lake_spots = []
	var inside := func(x: float, z: float) -> bool:
		for r: Array in rects:
			if x > float(r[0]) and x < float(r[2]) and z > float(r[1]) and z < float(r[3]):
				return true
		return false
	for r: Array in rects:
		var x0 := float(r[0])
		var z0 := float(r[1])
		var x1 := float(r[2])
		var z1 := float(r[3])
		var edges := [[Vector2(x0, z0), Vector2(x1, z0), Vector2(0, -1)], [Vector2(x0, z1), Vector2(x1, z1), Vector2(0, 1)],
			[Vector2(x0, z0), Vector2(x0, z1), Vector2(-1, 0)], [Vector2(x1, z0), Vector2(x1, z1), Vector2(1, 0)]]
		for e: Array in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var n: Vector2 = e[2]
			var steps := maxi(1, int(a.distance_to(b) / 2.0))
			for k in steps:
				var p := a.lerp(b, (k + 0.5) / steps)
				var land := p + n * 1.6
				var water := p - n * 1.4
				if inside.call(land.x, land.y) or not inside.call(water.x, water.y):
					continue
				if grid and not grid.is_clear(land.x, land.y, 0.5):
					continue
				lake_spots.append([Vector3(water.x, -0.7, water.y), Vector3(land.x, 0, land.y)])


## A lake alien out of the water, at one of the shore spots nearest him that the dead can walk from.
func _spawn_from_lake(variant: String, base_hp: float, hunter: Vector3) -> Zombie:
	var cands: Array = []
	for s: Array in lake_spots:
		var l: Vector3 = s[1]
		if nav and nav.dist_at(l.x, l.z) >= Nav.FAR:
			continue
		cands.append([Vector2(l.x - hunter.x, l.z - hunter.z).length(), s])
	if cands.is_empty():
		return _spawn_on_land(variant, base_hp, hunter)   # no water he can be reached from: out of the ground instead
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var s: Array = cands[randi() % mini(8, cands.size())][1]
	var z := spawn_at(variant, s[1], base_hp, false, hunter)
	z.emerge_from(s[0], s[1])
	events.append({ "kind": "splash", "at": Vector3((s[0] as Vector3).x, 0.0, (s[0] as Vector3).z) })
	return z


## ctx as Zombie.update wants it, minus nav and others (Horde fills those in).
func update(dt: float, ctx: Dictionary) -> void:
	var pl: Player = ctx.player
	nav_t -= dt
	if nav_t <= 0.0:
		nav_t = NAV_EVERY
		nav.update(pl.pos.x, pl.pos.z)
	if pl.alive:
		_update_waves(dt, pl)
	ctx.nav = nav
	ctx.others = zombies
	for i in range(zombies.size() - 1, -1, -1):
		var z: Zombie = zombies[i]
		z.update(dt, ctx)
		if z.gone():
			if z == gaoler:
				# killed (even as he sank away) he says so here, where he fell, and Game drops the cog there;
				# sunk, he keeps it
				if not z.alive:
					events.append({ "kind": "gaoler_killed", "at": z.pos })
					gaoler_walks = false
				gaoler = null
			zombies.remove_at(i)
			z.queue_free()


func _update_waves(dt: float, pl: Player) -> void:
	if hold:
		return
	if state == "break":
		timer -= dt
		if timer <= 0.0:
			start_wave(round + 1)
		return
	spawn_t -= dt
	_gaoler_t -= dt
	if gaoler_due() and _gaoler_t <= 0.0 and not _spawn_gaoler(pl.pos):
		_gaoler_t = 1.0
	if to_spawn > 0 and spawn_t <= 0.0 and alive_count() < max_alive(round):
		if spawn(pick_variant(round), wave_hp(round), pl.pos):
			to_spawn -= 1
			spawn_t = spawn_gap(round) * randf_range(0.6, 1.3)
		else:
			spawn_t = 0.3
	_lone(dt)
	# stragglers lost, stuck or left far behind go back in the pot so a wave can always end
	for i in range(zombies.size() - 1, -1, -1):
		var z: Zombie = zombies[i]
		if not z.alive or z.rise > 0.0 or not z.patrol.is_empty() or z.resident != "":
			continue   # (the gaoler walks his beat wherever the hunter is; a resident keeps to its room)
		var far := float(nav.dist_at(z.pos.x, z.pos.z)) * nav.cell > LOST_PATH
		z.lost = z.lost + dt if far else 0.0
		if z.lost > LOST_T:
			zombies.remove_at(i)
			z.queue_free()
			to_spawn += 1
	if to_spawn == 0 and alive_count() == 0:
		_end_wave()
