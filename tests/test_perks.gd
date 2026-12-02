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


## { combat, corpses, grid, arrows, bombs, fx, effects, zombies } around `cols`.
func _scene(cols: Array = []) -> Dictionary:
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
	root.add_child(ef)
	cb.effects = ef
	ar.on_land = func(rec: Dictionary, a: Dictionary, s: String) -> void:
		bm.arm(rec, a, s)
		ef.on_land(rec, a, s)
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


func test_bench_tiers_stack_and_max_out() -> String:
	var b := Bow.create()
	if Bow.tier_desc(b, "broadheads") != "Damage 45 -> 60":
		return "desc '%s'" % Bow.tier_desc(b, "broadheads")
	Bow.buy(b, "broadheads")
	Bow.buy(b, "broadheads")
	if not is_equal_approx(float(b.dmg), 80.0) or Bow.tier_of(b, "broadheads") != 2:
		return "dmg %.0f tier %d" % [float(b.dmg), Bow.tier_of(b, "broadheads")]
	Bow.buy(b, "quiver")
	if int(b.quiver) != 45 or not is_equal_approx(float(b.pickup), 2.4):
		return "quiver %d pickup %.1f" % [int(b.quiver), float(b.pickup)]
	for i in 3:
		Bow.buy(b, "quickdraw")
	if not is_equal_approx(float(b.cooldown), 0.44) or not Bow.buy(b, "quickdraw").is_empty():
		return "quick draw past its last tier (cooldown %.2f)" % float(b.cooldown)
	if Bow.tier_desc(b, "quickdraw") != "Maxed out":
		return "maxed desc '%s'" % Bow.tier_desc(b, "quickdraw")
	# perks rebuild on top of the tiers, never instead of them
	Bow.grant_perk(b, "lance")
	if not is_equal_approx(float(b.dmg), 80.0) or int(b.quiver) != 45 or int(b.pierce) != 3:
		return "after a perk: dmg %.0f quiver %d pierce %d" % [float(b.dmg), int(b.quiver), int(b.pierce)]
	return ""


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
	if Bow.perk_colors(b) != [Bow.PERKS.rime.color, Bow.PERKS.livewire.color]:
		return "colours %s" % [Bow.perk_colors(b)]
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
	if absf(spread - 0.34) > 0.02:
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
	ef.pre_hit({ "burn": true, "dmg": 45.0 }, a)
	_run(sc, 2.0)
	# 10 + 0.28 * 45 = 22.6 a second
	if absf((a.max_hp - a.hp) - 45.2) > 6.0:
		return "burned %.1f in 2 s" % (a.max_hp - a.hp)
	if b.burn <= 0.0:
		return "it didn't spread to the one touching it"
	if far.burn > 0.0:
		return "it spread 6 m"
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
	ef.chill_hit(z, 1)
	if z.chill <= 0.0 or z.crust.size() != 7:
		return "chill %.1f crust %d" % [z.chill, z.crust.size()]
	var cold_k := _walked(sc, z, target, 1.0)
	if cold_k > free_k * 0.6:
		return "chilled walks %.2f of its pace, warm %.2f" % [cold_k, free_k]
	ef.chill_hit(z, 1)
	ef.chill_hit(z, 1)
	if z.frozen <= 0.0 or z.crust.size() < 17:
		return "three hits: frozen %.1f crust %d" % [z.frozen, z.crust.size()]
	var p0 := z.pos
	_walked(sc, z, target, 1.0)
	if z.pos.distance_to(p0) > 0.001:
		return "frozen, it moved %.2f m" % z.pos.distance_to(p0)
	_run(sc, Effects.FREEZE_T)
	if z.frozen > 0.0 or z.chill <= 0.0 or z.crust.size() != 5:
		return "thaw: frozen %.1f chill %.1f crust %d" % [z.frozen, z.chill, z.crust.size()]
	# frozen solid when it dies: it breaks apart
	var ice := _zombie(sc, Vector3(4, 0, 0), 90.0)
	ef.chill_hit(ice, 3)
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
	if ef.patches.size() != 1 or ef.patches[0].kind != "fire":
		return "patches %s" % [ef.patches]
	var cold := _zombie(sc, Vector3(-11.5, 0, 0), 5000.0)
	cb.blast(Vector3(-10, 0.1, 0), 45.0, null, sc.zombies, sc.corpses, "earth", { "chill": true })
	return "" if cold.frozen > 0.0 else "a chill blast didn't freeze it"


func test_arrows_in_the_ground_leave_fire_and_frost() -> String:
	var sc := _scene()
	var ar: Arrows = sc.arrows
	var ef: Effects = sc.effects
	var z := _zombie(sc, Vector3.ZERO, 5000.0)
	var from := Vector3(2.4, 3.0, 0)
	ar.fire(from, (Vector3(1.2, 0, 0) - from).normalized(), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0, "burn": true })
	_run(sc, 0.3)
	if ef.patches.size() != 1 or ef.patches[0].kind != "fire":
		return "patches %s" % [ef.patches]
	if z.burn <= 0.0:
		return "standing in it, it didn't catch"
	# an explosive one leaves it to the blast
	ar.fire(Vector3(-8, 3, 0), Vector3(0, -1, 0), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0, "chill": true,
		"explosive": true })
	_run(sc, 0.1)
	if ef.patches.size() != 1:
		return "the bomb left frost before it went off"
	# and one into a body (well clear of the fire): the status, no patch
	var z2 := _zombie(sc, Vector3(-4, 0, 8), 5000.0)
	var torso := z2.mesh_of("torso").global_position
	ar.fire(torso + Vector3(0, 0, -4), Vector3(0, 0, 1), { "speed": 50.0, "power": 0.3, "dmg": 10.0, "range": 40.0, "chill": true })
	_run(sc, 0.2)
	if z2.chill <= 0.0 or z2.crust.size() != 7:
		return "the chill arrow: chill %.1f crust %d" % [z2.chill, z2.crust.size()]
	return "" if ef.patches.size() == 1 else "a hit in a body left a patch"


func test_a_perked_hit_is_heard_once() -> String:
	var sc := _scene()
	var cb: Combat = sc.combat
	var ar: Arrows = sc.arrows
	var z := _zombie(sc, Vector3.ZERO, 5000.0)
	var torso := z.mesh_of("torso").global_position
	ar.fire(torso + Vector3(0, 0, -4), Vector3(0, 0, 1), { "speed": 50.0, "power": 0.3, "dmg": 10.0, "range": 40.0,
		"burn": true, "shock": true })
	var ev: Array = []
	for i in 12:
		ev.append_array(ar.update(DT, sc.grid))
	if ev.is_empty() or ev[0].get("layers", []) != ["burn", "shock"]:
		return "the hit's layers: %s" % [ev[0].get("layers") if not ev.is_empty() else "no hit"]
	# the arrow's hit carries the fire and the zap: Effects adds neither on top
	var snd: Array = cb.events.filter(func(e: Dictionary) -> bool: return e.kind == "sound").map(func(e: Dictionary) -> String: return e.cue)
	if snd.has("ignite") or snd.has("zap"):
		return "heard twice: %s" % [snd]
	if z.burn <= 0.0 or z.shock <= 0.0:
		return "burn %.1f shock %.1f" % [z.burn, z.shock]
	# an explosive one's go off with its blast, not where it lodges
	ar.fire(Vector3(6, 3, 0), Vector3(0, -1, 0), { "speed": 50.0, "power": 0.5, "dmg": 45.0, "range": 40.0, "burn": true,
		"explosive": true })
	ev.clear()
	for i in 12:
		ev.append_array(ar.update(DT, sc.grid))
	return "" if not ev.is_empty() and ev[0].get("layers", []).is_empty() else "explosive layers %s" % [ev]
