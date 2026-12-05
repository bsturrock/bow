extends RefCounted
## Bow perks and the tool bench (web perks.js, upgrades.js): bench tiers stack and max out, EMBER and
## RIME replace each other, SPLINTERSHOT fans three arrows for one, EMBER burns and spreads and keeps
## a body burning, RIME slows, freezes at three hits, thaws and shatters, LIVEWIRE arcs through four
## more but not through walls, POWDER KEG takes the other perks into its blast, and perked arrows in
## the ground leave fire and frost. Physics: run with --fixed-fps 60.

const DT := 1.0 / 60.0
const STUN_OVER := Effects.STUN_T + 0.3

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


## { combat, corpses, grid, arrows, bombs, fx, effects, zombies } around `cols`; the status dice always
## show `dice` (0: every roll takes).
func _scene(cols: Array = [], dice := 0.0) -> Dictionary:
	var root := _tree().root
	var w := PhysicsWorld.new()
	root.add_child(w)
	w.build(cols, {})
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
	var ef := Effects.new()
	ef.combat = cb
	ef.fx = fx
	ef.gore = gore
	ef.grid = grid
	ef.zombies = zs
	ef.arrows = ar
	ef.roll = func() -> float: return dice
	root.add_child(ef)
	cb.effects = ef
	ar.on_land = bm.arm
	return { "combat": cb, "corpses": c, "grid": grid, "arrows": ar, "bombs": bm, "fx": fx, "effects": ef, "zombies": zs }


func _zombie(sc: Dictionary, at: Vector3, hp := 90.0, face := Vector3(0, 0, -10)) -> Zombie:
	var z := Zombie.new()
	z.corpses = sc.corpses
	_tree().root.add_child(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, "walker", hp, at, false, face)
	z.update(1.0 / 30.0, _ctx(sc, z, face))
	(sc.zombies as Array).append(z)
	return z


func _ctx(sc: Dictionary, z: Zombie, target: Vector3) -> Dictionary:
	var pl := Player.new()
	pl.pos = target
	return { "player": pl, "grid": sc.grid, "nav": null, "others": [z], "hurt_player": func(_d: float, _s: Zombie) -> void: pass }


## Runs arrows, bombs, effects and particles for `secs`.
func _run(sc: Dictionary, secs: float) -> void:
	for i in roundi(secs / DT):
		(sc.arrows as Arrows).update(DT, sc.grid)
		(sc.bombs as Bombs).update(DT)
		(sc.effects as Effects).update(DT)
		(sc.fx as Fx).update(DT)


## How far a zombie walks toward `target` in `secs`, over what its own speed would cover.
func _walked(sc: Dictionary, z: Zombie, target: Vector3, secs: float) -> float:
	var ctx := _ctx(sc, z, target)
	var p0 := z.pos
	for i in roundi(secs / DT):
		z.update(DT, ctx)
		(sc.effects as Effects).update(DT)
	return Vector2(z.pos.x - p0.x, z.pos.z - p0.z).length() / (z.speed * secs)


func _popups(cb: Combat) -> Array:
	return cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "popup").map(func(e: Dictionary) -> String: return e.text)


func _loose(rd: Ragdoll) -> int:
	var n := 0
	for p in rd.parts:
		if p.parent != "" and (p.joint == null or p.destroyed):
			n += 1
	return n


func test_workbench_ranks_level_and_price() -> String:
	var b := Bow.create()
	if Bow.level(b) != 0 or Bow.cost(b) != 500:
		return "plain bow: level %d, first upgrade %d" % [Bow.level(b), Bow.cost(b)]
	if Bow.rank_desc(b, "damage") != "45 -> 70":
		return "desc '%s'" % Bow.rank_desc(b, "damage")
	Bow.buy(b, "damage")
	Bow.buy(b, "damage")
	if not is_equal_approx(float(b.dmg), 100.0) or Bow.rank_of(b, "damage") != 2 or Bow.cost(b) != 1000:
		return "dmg %.0f rank %d next %d" % [float(b.dmg), Bow.rank_of(b, "damage"), Bow.cost(b)]
	Bow.buy(b, "quiver")
	if int(b.quiver) != 65 or not is_equal_approx(float(b.pickup), 1.9):
		return "quiver %d pickup %.1f" % [int(b.quiver), float(b.pickup)]
	for i in Bow.MAX_RANK:
		Bow.buy(b, "speed")
	if not is_equal_approx(float(b.cooldown), 0.32) or not Bow.buy(b, "speed").is_empty():
		return "shoot speed past its last rank (cooldown %.2f)" % float(b.cooldown)
	if Bow.rank_desc(b, "speed") != "Maxed":
		return "maxed desc '%s'" % Bow.rank_desc(b, "speed")
	# velocity's last two ranks cross limb-severing and pinning
	for i in Bow.MAX_RANK:
		Bow.buy(b, "velocity")
	if not (float(b.power) > 0.85 and float(Bow.STATS.velocity.ranks[3].set.power) < 0.8):
		return "velocity's impact: %.2f, rank 4 %.2f" % [float(b.power), float(Bow.STATS.velocity.ranks[3].set.power)]
	# perks rebuild on top of the ranks, never instead of them
	Bow.grant_perk(b, "lance")
	# (LANCE's three: velocity doesn't pierce, it shreds armour and slips past it; every power x PERK_DMG damage)
	if not is_equal_approx(float(b.dmg), 100.0 * Bow.PERK_DMG) or int(b.quiver) != 65 or int(b.pierce) != 3:
		return "after a perk: dmg %.0f quiver %d pierce %d" % [float(b.dmg), int(b.quiver), int(b.pierce)]
	if not is_equal_approx(float(b.shred), 2.3) or not is_equal_approx(float(b.bypass), 0.36):
		return "velocity maxed: shred %.1f bypass %.2f" % [float(b.shred), float(b.bypass)]
	return ""


## A maxed bow kills a wave 3 zombie with one hit to the torso or a limb.
func test_maxed_damage_one_shots_wave_3() -> String:
	var b := Bow.create()
	for i in Bow.MAX_RANK:
		Bow.buy(b, "damage")
	var hp := Horde.wave_hp(3)
	for part: String in ["torso", "armUL", "legUR"]:
		if float(b.dmg) * Combat.mult(part) < hp:
			return "%s: %.0f against %.0f" % [part, float(b.dmg) * Combat.mult(part), hp]
	return ""


## Thirty upgrades, six a stat, take the bow to its last level; the price rises 250 each time.
func test_workbench_maxes_at_level_30() -> String:
	var b := Bow.create()
	var spent := 0
	for key: String in Bow.STATS:
		for i in Bow.MAX_RANK + 1:
			var c := Bow.cost(b)
			if not Bow.buy(b, key).is_empty():
				spent += c
	if Bow.level(b) != Bow.MAX_LEVEL or Bow.cost(b) != 0:
		return "level %d, next %d" % [Bow.level(b), Bow.cost(b)]
	var want := 30 * Bow.COST_FIRST + Bow.COST_STEP * (29 * 30 / 2)
	return "" if spent == want else "spent %d, want %d" % [spent, want]


func test_perks_replace_their_element_and_drop_cleanly() -> String:
	var b := Bow.create()
	Bow.grant_perk(b, "ember")
	if not b.burn:
		return "ember doesn't burn"
	var gone := Bow.grant_perk(b, "rime")
	if gone != "ember" or b.burn or not b.chill or b.perks != ["rime"]:
		return "rime: gone '%s' burn %s chill %s perks %s" % [gone, b.burn, b.chill, b.perks]
	Bow.grant_perk(b, "splinter")
	Bow.grant_perk(b, "livewire")
	if int(b.shots) != 3 or not b.shock:
		return "shots %d shock %s" % [int(b.shots), b.shock]
	Bow.drop_perk(b, "splinter")
	if int(b.shots) != 1 or Bow.has_perk(b, "splinter"):
		return "splinter stayed (shots %d)" % int(b.shots)
	# LIVEWIRE is an element too: it rules out RIME
	if Bow.perk_colors(b) != [Bow.PERKS.livewire.color] or b.chill:
		return "colours %s chill %s" % [Bow.perk_colors(b), b.chill]
	if Bow.grant_perk(b, "acid") != "livewire" or b.shock or not b.acid:
		return "acid didn't replace livewire: %s" % [b.perks]
	return ""


func test_splinter_fans_three_for_one_arrow() -> String:
	var sc := _scene()
	var ar: Arrows = sc.arrows
	var mid := ar.volley(Vector3(0, 1, 0), Vector3(0, 0, -1), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0, "shots": 3 })
	if ar.flying.size() != 3:
		return "%d arrows" % ar.flying.size()
	var back: Array = ar.flying.filter(func(a: Dictionary) -> bool: return a.recoverable)
	if back.size() != 1 or back[0] != mid:
		return "%d can be picked up" % back.size()
	var spread := (ar.flying[0].vel as Vector3).angle_to(ar.flying[2].vel as Vector3)
	if absf(spread - Arrows.FAN) > 0.02:
		return "fan %.2f rad wide" % spread
	ar.clear()
	return ""


func test_ember_burns_spreads_and_keeps_burning() -> String:
	seed(3)
	var sc := _scene()
	var cb: Combat = sc.combat
	var ef: Effects = sc.effects
	var a := _zombie(sc, Vector3.ZERO, 200.0)
	var b := _zombie(sc, Vector3(0.9, 0, 0), 5000.0)   # touching it
	var far := _zombie(sc, Vector3(6, 0, 0), 5000.0)
	ef.roll = func() -> float: return Effects.MAJOR + 0.05   # the minor: alight, no flare
	ef.pre_hit({ "burn": true, "dmg": 45.0 }, a)
	_run(sc, 2.0)
	# 10 + 0.28 * 45 = 22.6 a second
	if absf((a.max_hp - a.hp) - 45.2) > 6.0:
		return "burned %.1f in 2 s" % (a.max_hp - a.hp)
	if b.burn > 0.0:
		return "it spread to the one touching it (2026-12-04: no more)"
	# the major: flames out of it at the nearest, alight where they land
	ef.roll = func() -> float: return 0.05
	ef.pre_hit({ "burn": true, "dmg": 45.0 }, a)
	if ef.flames.size() != 2:
		return "%d flares at 2 near" % ef.flames.size()
	_run(sc, Effects.FLARE_T + 0.2)
	if b.burn <= 0.0 or far.burn <= 0.0:
		return "the flares didn't light them: %s %s" % [b.burn, far.burn]
	if (sc.fx as Fx).n == 0:
		return "no flames"
	# burning to death is quiet (no KILL popup) but pays; the body keeps burning
	cb.events.clear()
	var pts := cb.points
	a.hp = 3.0
	_run(sc, 0.3)
	if a.alive or cb.points - pts != Effects.POINTS_KILL or _popups(cb).has("KILL"):
		return "alive %s paid %d popups %s" % [a.alive, cb.points - pts, _popups(cb)]
	if ef.pyres.size() != 1 or ef.pyres[0].rd != a.corpse:
		return "%d pyres" % ef.pyres.size()
	_run(sc, Effects.PYRE_T + 0.1)
	return "" if ef.pyres.is_empty() else "the pyre never went out"


func test_rime_slows_freezes_thaws_and_shatters() -> String:
	seed(5)
	var sc := _scene()
	var cb: Combat = sc.combat
	var ef: Effects = sc.effects
	var target := Vector3(0, 0, -30)
	var warm := _zombie(sc, Vector3(-4, 0, 0), 5000.0, target)
	var z := _zombie(sc, Vector3.ZERO, 5000.0, target)
	var free_k := _walked(sc, warm, target, 1.0)
	ef.chill(z)
	if z.chill <= 0.0 or z.crust.size() != 7:
		return "chill %.1f crust %d" % [z.chill, z.crust.size()]
	var cold_k := _walked(sc, z, target, 1.0)
	if cold_k > free_k * 0.6:
		return "chilled walks %.2f of its pace, warm %.2f" % [cold_k, free_k]
	ef.freeze(z)
	if z.frozen <= 0.0 or z.crust.size() < 17:
		return "frozen %.1f crust %d" % [z.frozen, z.crust.size()]
	var p0 := z.pos
	_walked(sc, z, target, 1.0)
	if z.pos.distance_to(p0) > 0.001:
		return "frozen, it moved %.2f m" % z.pos.distance_to(p0)
	_run(sc, Effects.FREEZE_T)
	if z.frozen > 0.0 or z.chill <= 0.0 or z.crust.size() != 5:
		return "thaw: frozen %.1f chill %.1f crust %d" % [z.frozen, z.chill, z.crust.size()]
	# frozen solid when it dies: it breaks apart
	var ice := _zombie(sc, Vector3(4, 0, 0), 90.0)
	ef.freeze(ice)
	cb.events.clear()
	cb.hurt(ice, 1000.0, Vector3(1, 0, 0))
	if ice.alive or ice.corpse == null or not _popups(cb).has("SHATTERED") or _loose(ice.corpse) < 5:
		return "shatter: popups %s loose %d" % [_popups(cb), _loose(ice.corpse) if ice.corpse else 0]
	# fire thaws
	ef.ignite(z, 45.0)
	return "" if z.chill <= 0.0 and z.crust.is_empty() else "fire didn't thaw it"


func test_livewire_arcs_through_four_but_not_walls() -> String:
	var wall := [{ "type": "box", "min": [6.5, -10.0], "max": [6.8, 10.0], "h": 3.0, "kind": "building" }]
	var sc := _scene(wall)
	var ef: Effects = sc.effects
	var first := _zombie(sc, Vector3.ZERO, 5000.0)
	var chain: Array = []
	for p: Vector3 in [Vector3(2.5, 0, 0), Vector3(5.0, 0, 0), Vector3(5.0, 0, -2.5), Vector3(2.5, 0, -4.0), Vector3(0, 0, -6.0)]:
		chain.append(_zombie(sc, p, 5000.0))
	var walled := _zombie(sc, Vector3(8.0, 0, 0), 5000.0)
	ef.post_hit({ "shock": true, "dmg": 45.0 }, first, first.pos + Vector3(0, 1, 0))
	if first.shock <= 0.0 or first.stagger <= 0.0:
		return "the one hit isn't locked up"
	var hurt: Array = chain.filter(func(z: Zombie) -> bool: return z.hp < z.max_hp)
	if hurt.size() != 4:
		return "%d arcs" % hurt.size()
	for z: Zombie in hurt:
		if absf((z.max_hp - z.hp) - (0.6 * 45.0 + 15.0)) > 0.01 or z.shock <= 0.0:
			return "an arc did %.1f, shock %.1f" % [z.max_hp - z.hp, z.shock]
	if walled.hp < walled.max_hp:
		return "it arced through the wall"
	if ef.bolts.size() < 4:
		return "%d bolts" % ef.bolts.size()
	_run(sc, STUN_OVER)   # the locked-up ones throw little arcs of their own until it wears off
	return "" if ef.bolts.is_empty() and ef.bolt_mm.visible_instance_count == 0 else "the bolts hang on"


func test_powder_keg_takes_the_other_perks_along() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var ef: Effects = sc.effects
	var near := _zombie(sc, Vector3(1.5, 0, 0), 5000.0)
	var out := _zombie(sc, Vector3(0, 0, 4.5), 5000.0)   # past the blast, in the lightning's reach
	cb.blast(Vector3(0, 0.1, 0), 45.0, null, sc.zombies, sc.corpses, "earth", { "burn": true, "shock": true })
	if near.burn <= 0.0:
		return "the blast didn't set it alight"
	if out.shock <= 0.0 or out.hp >= out.max_hp:
		return "no lightning out of the blast"
	var cold := _zombie(sc, Vector3(-11.5, 0, 0), 5000.0)
	cb.blast(Vector3(-10, 0.1, 0), 45.0, null, sc.zombies, sc.corpses, "earth", { "chill": true })
	return "" if cold.frozen > 0.0 else "a chill blast didn't freeze it"


## A miss just lands: no element sound, nothing left behind; a hit in a body takes.
func test_a_miss_leaves_nothing_behind() -> String:
	var sc := _scene()
	var ar: Arrows = sc.arrows
	var z := _zombie(sc, Vector3.ZERO, 5000.0)
	var from := Vector3(2.4, 3.0, 0)
	ar.fire(from, (Vector3(1.2, 0, 0) - from).normalized(), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0,
		"burn": true, "shock": true })
	var ev: Array = []
	for i in roundi(1.0 / DT):
		ev.append_array(ar.update(DT, sc.grid))
		(sc.effects as Effects).update(DT)
	var heard: Array = (sc.combat as Combat).events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(
		func(e: Dictionary) -> String: return e.cue)
	if ev.is_empty() or ev[0].on != "ground" or heard.has("ignite") or heard.has("zap"):
		return "landing %s, heard %s" % [ev, heard]
	if z.burn > 0.0 or z.shock > 0.0 or z.hp < z.max_hp:
		return "a miss 1.2 m away: burn %.1f shock %.1f hurt %.0f" % [z.burn, z.shock, z.max_hp - z.hp]
	var z2 := _zombie(sc, Vector3(-4, 0, 8), 5000.0)
	var torso := z2.mesh_of("torso").global_position
	ar.fire(torso + Vector3(0, 0, -4), Vector3(0, 0, 1), { "speed": 50.0, "power": 0.3, "dmg": 10.0, "range": 40.0, "chill": true })
	_run(sc, 0.2)
	return "" if z2.chill > 0.0 and z2.crust.size() >= 7 else "the chill arrow: chill %.1f crust %d" % [z2.chill, z2.crust.size()]


## Aiming past a zombie, or a side arrow brushing one: the arrow goes for it (Combat.on_line), the first
## along the line, not past the shot's reach, not one off to the side or behind a wall.
func test_an_arrow_goes_for_the_zombie_it_passes() -> String:
	var wall := [{ "type": "box", "min": [-3.0, -9.3], "max": [3.0, -9.0], "h": 3.0, "kind": "building" }]
	var sc := _scene(wall)
	var o := Vector3(0, 1.3, 0)
	var dir := Vector3(0, 0, -1)
	var near := _zombie(sc, Vector3(0.4, 0, -5), 500.0)
	var far := _zombie(sc, Vector3(-0.3, 0, -7), 500.0)
	_zombie(sc, Vector3(1.4, 0, -3), 500.0)   # off to the side
	var walled := _zombie(sc, Vector3(0, 0, -11), 500.0)
	if Combat.on_line(sc.zombies, o, dir, 20.0, 0.6, sc.grid) != near:
		return "not the first along the line"
	near.alive = false
	if Combat.on_line(sc.zombies, o, dir, 20.0, 0.6, sc.grid) != far:
		return "skipped the next one"
	if Combat.on_line(sc.zombies, o, dir, 6.0, 0.6, sc.grid) != null:
		return "past the shot's reach"
	far.alive = false
	var z: Zombie = Combat.on_line(sc.zombies, o, dir, 20.0, 0.6, sc.grid)
	return "" if z == null else "%s through the wall" % ("the walled one" if z == walled else "one")


## Each status is a roll per hit: none of them every time. RIME slows more often than it freezes.
func test_statuses_are_rolls() -> String:
	var sc := _scene([], 0.9)
	var ef: Effects = sc.effects
	var z := _zombie(sc, Vector3.ZERO, 5000.0)
	ef.pre_hit({ "burn": true, "chill": true, "dmg": 45.0 }, z)
	ef.post_hit({ "shock": true, "dmg": 45.0 }, z, z.pos + Vector3(0, 1, 0))
	if z.burn > 0.0 or z.chill > 0.0 or z.frozen > 0.0 or z.shock > 0.0:
		return "a 0.9 roll: burn %.1f chill %.1f frozen %.1f shock %.1f" % [z.burn, z.chill, z.frozen, z.shock]
	var want := { 0.05: "frozen", Effects.FREEZE_CHANCE + 0.05: "slowed", Effects.FREEZE_CHANCE + Effects.SLOW_CHANCE + 0.05: "nothing" }
	var x := 0.0
	for r: float in want:
		x += 3.0
		var w := _zombie(sc, Vector3(x, 0, 0), 5000.0)
		ef.roll = func() -> float: return r
		ef.rime(w)
		var got := "frozen" if w.frozen > 0.0 else ("slowed" if w.chill > 0.0 else "nothing")
		if got != want[r]:
			return "RIME rolling %.2f: %s, want %s" % [r, got, want[r]]
	if Effects.SLOW_CHANCE <= Effects.FREEZE_CHANCE or Effects.ARC_CHANCE <= Effects.STUN_CHANCE:
		return "freezing likelier than slowing, or locking up likelier than arcing"
	# a roll between the two: it arcs on, but nobody is locked up
	var hit := _zombie(sc, Vector3(0, 0, -6), 5000.0)
	var next := _zombie(sc, Vector3(2, 0, -6), 5000.0)
	ef.roll = func() -> float: return (Effects.STUN_CHANCE + Effects.ARC_CHANCE) / 2.0
	ef.post_hit({ "shock": true, "dmg": 45.0 }, hit, hit.pos + Vector3(0, 1, 0))
	if hit.shock > 0.0 or next.shock > 0.0 or next.hp >= next.max_hp:
		return "between the rolls: hit locked %s, next locked %s, next hurt %s" % [hit.shock > 0.0, next.shock > 0.0,
			next.hp < next.max_hp]
	var f := _zombie(sc, Vector3(-3, 0, 0), 5000.0)
	ef.roll = func() -> float: return Effects.IGNITE_CHANCE + 0.01
	ef.pre_hit({ "burn": true, "dmg": 45.0 }, f)
	if f.burn > 0.0:
		return "caught fire over its chance"
	ef.roll = func() -> float: return Effects.IGNITE_CHANCE - 0.01
	ef.pre_hit({ "burn": true, "dmg": 45.0 }, f)
	return "" if f.burn > 0.0 else "didn't catch under its chance"


## A perked arrow's element is heard only when a status takes (at the zombie), not on every hit. An
## explosive arrow's elements go off with its blast, not where it lodges.
func test_a_status_is_heard_when_it_takes() -> String:
	for dice: float in [1.0, 0.0]:
		var sc := _scene([], dice)
		var cb: Combat = sc.combat
		var ar: Arrows = sc.arrows
		var z := _zombie(sc, Vector3.ZERO, 5000.0)
		var torso := z.mesh_of("torso").global_position
		ar.fire(torso + Vector3(0, 0, -4), Vector3(0, 0, 1), { "speed": 50.0, "power": 0.3, "dmg": 10.0, "range": 40.0,
			"burn": true, "shock": true })
		var ev: Array = []
		for i in 12:
			ev.append_array(ar.update(DT, sc.grid))
		if ev.is_empty():
			return "no hit"
		var snd: Array = cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(func(e: Dictionary) -> String: return e.cue)
		var took := dice < 0.5
		if snd.has("ignite") != took or snd.has("zap") != took or (z.burn > 0.0) != took or (z.shock > 0.0) != took:
			return "dice %.0f: sounds %s burn %.1f shock %.1f" % [dice, snd, z.burn, z.shock]
		cb.events.clear()
		ar.fire(Vector3(6, 3, 0), Vector3(0, -1, 0), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0, "burn": true,
			"explosive": true })
		ev.clear()
		for i in 12:
			ev.append_array(ar.update(DT, sc.grid))
		var lodged: Array = cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(
			func(e: Dictionary) -> String: return e.cue)
		if ev.is_empty() or lodged.has("ignite"):
			return "an explosive arrow lodging: %s, heard %s" % [ev, lodged]
	return ""


## POWDER KEG: an arrow is explosive on a roll as it's loosed (about EXPLODE_CHANCE of them), not every one.
func test_powder_keg_goes_off_on_a_roll() -> String:
	seed(11)
	var pl := Player.new()
	Bow.grant_perk(pl.bow, "powder")
	pl.infinite_ammo = true
	var n := 0
	for i in 400:
		if pl._fire().get("explosive", false):
			n += 1
	var k := n / 400.0
	return "" if absf(k - Effects.EXPLODE_CHANCE) < 0.08 else "%.0f%% explosive, want about %.0f%%" % [k * 100.0, Effects.EXPLODE_CHANCE * 100.0]
