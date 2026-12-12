extends RefCounted

const DT := 1.0 / 60.0
const PATH := "res://assets/maps/hallowmere.json"

var looks: Array = []
var defs: Array = []
var clips: ZombieClips
var made: Array = []


func setup() -> void:
	looks = Zombie.load_looks(null)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))
	defs = meta.zombie.parts
	clips = ZombieClips.load_file()


func teardown() -> void:
	for n: Variant in made + looks:
		if is_instance_valid(n):
			(n as Node).free()
	made.clear()
	looks.clear()


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _add(n: Node) -> Node:
	_root().add_child(n)
	made.append(n)
	return n


func _scene(dice := 0.0) -> Dictionary:
	var grid := WorldGrid.new([])
	grid.bounds = Rect2(-30, -30, 60, 60)
	var cb := Combat.new()
	cb.grid = grid
	cb.gore = _add(Gore.new())
	cb.fx = _add(Fx.new())
	var zs: Array = []
	var ef := Effects.new()
	ef.combat = cb
	ef.fx = cb.fx
	ef.gore = cb.gore
	ef.grid = grid
	ef.zombies = zs
	ef.roll = func() -> float: return dice
	_add(ef)
	cb.effects = ef
	cb.roll = func() -> float: return dice
	return { "combat": cb, "effects": ef, "grid": grid, "zombies": zs }


func _zombie(sc: Dictionary, at: Vector3, hp := 500.0) -> Zombie:
	var z := Zombie.new()
	_add(z)
	z.setup((looks[0] as Node3D).duplicate(), defs, clips, "walker", hp, at, false, Vector3.ZERO)
	z.update(1.0 / 30.0, _ctx(sc, z, Vector3.ZERO))
	(sc.zombies as Array).append(z)
	return z


func _ctx(sc: Dictionary, z: Zombie, target: Vector3) -> Dictionary:
	var pl := Player.new()
	pl.pos = target
	return { "player": pl, "grid": sc.grid, "nav": null, "others": [z], "hurt_player": func(_d: float, _s: Zombie) -> void: pass }


func _hunter(id: String, perks: Array) -> Player:
	var pl := Player.new()
	if id != "knife":
		pl.wield(Melee.create(id))
	for p: String in perks:
		Melee.grant(pl.melee, p)
	return pl


func _cut(sc: Dictionary, pl: Player) -> int:
	return (sc.combat as Combat).melee_strike(pl, sc.zombies, sc.grid)


func _effects(sc: Dictionary, secs: float) -> void:
	for i in roundi(secs / DT):
		(sc.effects as Effects).update(DT)


func test_each_blade_has_its_own_four_and_holds_two() -> String:
	var k := Melee.create("knife")
	if Melee.open_gifts(k) != ["leech", "quicksilver", "bloodletter", "cold_steel"]:
		return "the knife's: %s" % [Melee.open_gifts(k)]
	if Melee.open_gifts(Melee.create("machete")) != ["carver", "firebrand", "headsman", "verdigris"]:
		return "the machete's: %s" % [Melee.open_gifts(Melee.create("machete"))]
	Melee.grant(k, "leech")
	if Melee.open_gifts(k).has("leech") or Melee.open_gifts(k).size() != 3:
		return "after LEECH: %s" % [Melee.open_gifts(k)]
	Melee.grant(k, "cold_steel")
	if not Melee.open_gifts(k).is_empty():
		return "a third on offer: %s" % [Melee.open_gifts(k)]
	if not (bool(k.chill) and float(k.leech) == 10.0 and float(k.dmg) == float(Melee.WEAPONS.knife.dmg)):
		return "the knife after two: %s" % [k]
	if Melee.offer_price(k) != 3000:
		return "first price %d" % Melee.offer_price(k)
	k.offered = 1
	return "" if Melee.offer_price(k) == 5000 else "second price %d" % Melee.offer_price(k)


func test_leech_heals_on_a_kill() -> String:
	var sc := _scene(0.9)
	var pl := _hunter("knife", ["leech"])
	pl.hp = 50.0
	var z := _zombie(sc, Vector3(0, 0, 1.0), 40.0)
	_cut(sc, pl)
	if z.alive or pl.hp != 60.0:
		return "a kill: alive %s, hp %.0f" % [z.alive, pl.hp]
	var y := _zombie(sc, Vector3(0, 0, 1.0), 500.0)
	_cut(sc, pl)
	return "" if y.alive and pl.hp == 60.0 else "a cut that didn't kill healed: %.0f" % pl.hp


func test_quicksilver_hastens_the_cut_after_a_kill() -> String:
	var sc := _scene(0.9)
	var pl := _hunter("knife", ["quicksilver"])
	_zombie(sc, Vector3(0, 0, 1.0), 40.0)
	_cut(sc, pl)
	if not pl.hasted:
		return "not hastened by the kill"
	var t := [_swing_time(pl), _swing_time(pl)]
	var full := float(pl.melee.swing)
	if absf(t[0] - full / Melee.QUICK) > 0.05 or absf(t[1] - full) > 0.05:
		return "swings took %.2f then %.2f, want %.2f then %.2f" % [t[0], t[1], full / Melee.QUICK, full]
	return ""


func _swing_time(pl: Player) -> float:
	pl.select(Player.MELEE_SLOT)
	pl.switch_t = 0.0
	var t := 0.0
	pl.update(DT, { "fire_pressed": true }, null)
	while pl.swing_t >= 0.0 and t < 2.0:
		pl.update(DT, {}, null)
		t += DT
	return t + DT


func test_bloodletter_bleeds_as_much_again() -> String:
	var sc := _scene(0.9)
	var pl := _hunter("knife", ["bloodletter"])
	var z := _zombie(sc, Vector3(0, 0, 1.0), 500.0)
	_cut(sc, pl)
	var cut := 500.0 - z.hp
	_effects(sc, Melee.BLEED_T + 0.5)
	if absf((500.0 - z.hp) - 2.0 * cut) > 1.0:
		return "cut %.0f, then lost %.0f in all" % [cut, 500.0 - z.hp]
	var cb: Combat = sc.combat
	var y := _zombie(sc, Vector3(0, 0, 1.0), 90.0)
	(sc.zombies as Array).erase(z)
	var before := cb.points
	_cut(sc, pl)
	_effects(sc, Melee.BLEED_T + 0.5)
	if y.alive:
		return "a 90 hp walker cut for %.0f didn't bleed out" % cut
	return "" if cb.points - before == Combat.POINTS.hit + int(pl.melee.points) else "the bleed kill paid %d" % (cb.points - before - Combat.POINTS.hit)


func test_cold_steel_chills_by_the_knifes_own_odds() -> String:
	var sc := _scene(0.0)
	var pl := _hunter("knife", ["cold_steel"])
	var z := _zombie(sc, Vector3(0, 0, 1.0), 500.0)
	_cut(sc, pl)
	if z.frozen <= 0.0:
		return "a 0 roll didn't freeze"
	var ef: Effects = sc.effects
	ef.bow = { "element_plus": true }
	ef.roll = func() -> float: return (Effects.MAJOR + Effects.MAJOR_PLUS) / 2.0
	var y := _zombie(sc, Vector3(0, 0, 1.0), 500.0)
	(sc.zombies as Array).erase(z)
	_cut(sc, pl)
	return "" if y.chill > 0.0 and y.frozen <= 0.0 else "between plain and + odds: chill %.1f frozen %.1f (borrowed the bow's +)" % [y.chill, y.frozen]


func test_carver_takes_a_limb_and_armless_cant_strike() -> String:
	var sc := _scene(0.0)
	var pl := _hunter("machete", ["carver"])
	var z := _zombie(sc, Vector3(0, 0, 1.0), 900.0)
	_cut(sc, pl)
	if z.off.is_empty():
		return "no limb taken"
	var plain := _scene(0.0)
	var y := _zombie(plain, Vector3(0, 0, 1.0), 900.0)
	_cut(plain, _hunter("machete", []))
	if not y.off.is_empty():
		return "a plain machete took %s" % [y.off.keys()]
	var x := _zombie(sc, Vector3(0, 0, 1.0), 900.0)
	x.sever("armUL")
	if x.armless():
		return "one arm off is armless"
	x.sever("armUR")
	if not x.armless():
		return "both arms off still has arms"
	var whole := _zombie(sc, Vector3(6, 0, 1.0), 900.0)
	var strikes := [_strikes(sc, x), _strikes(sc, whole)]
	return "" if strikes[0] == 0 and strikes[1] > 0 else "strikes armless %d, whole %d" % strikes


func _strikes(sc: Dictionary, z: Zombie) -> int:
	var hurt := [0]
	var pl := Player.new()
	pl.pos = z.pos + Vector3(0, 0, 0.8)
	var ctx := { "player": pl, "grid": sc.grid, "nav": null, "others": [z],
		"hurt_player": func(_d: float, _s: Zombie) -> void: hurt[0] += 1 }
	for i in 300:
		z.update(DT, ctx)
	return hurt[0]


func test_firebrand_and_verdigris_burn_and_corrode() -> String:
	var sc := _scene((Effects.MAJOR + Effects.MAJOR + Effects.MINOR) / 2.0)
	var z := _zombie(sc, Vector3(0, 0, 1.0), 900.0)
	_cut(sc, _hunter("machete", ["firebrand"]))
	if z.burn <= 0.0:
		return "FIREBRAND didn't set it alight"
	var y := _zombie(sc, Vector3(0, 0, 1.0), 900.0)
	(sc.zombies as Array).erase(z)
	_cut(sc, _hunter("machete", ["verdigris"]))
	return "" if y.acid > 0.0 and y.burn <= 0.0 else "VERDIGRIS: acid %.1f burn %.1f" % [y.acid, y.burn]


func test_headsman_beheads_and_staggers_the_near() -> String:
	var sc := _scene(0.99)
	var pl := _hunter("machete", ["headsman"])
	var z := _zombie(sc, Vector3(0, 0, 1.0), 50.0)
	var near := _zombie(sc, Vector3(2.0, 0, 3.0), 900.0)
	var far := _zombie(sc, Vector3(-4.5, 0, 1.0), 900.0)
	pl.facing = 0.0
	if _cut(sc, pl) != 1:
		return "the machete reached more than the one"
	var rd: Ragdoll = z.corpse
	if z.alive or rd == null or rd.part("head").joint != null:
		return "not beheaded: alive %s" % z.alive
	return "" if near.stagger >= Melee.HEADSMAN_STAGGER and far.stagger <= 0.0 else "stagger near %.2f far %.2f" % [near.stagger, far.stagger]


func test_the_penitent_is_remade_not_perked() -> String:
	var p := Melee.create("penitent")
	if Melee.open_gifts(p) != ["zealot", "anchorite", "heretic"]:
		return "forms on offer: %s" % [Melee.open_gifts(p)]
	Melee.grant(p, "zealot")
	if String(p.name) != "THE ZEALOT" or not bool(p.shock) or not bool(p.element_plus) or not bool(p.burn) or not (p.perks as Array).is_empty():
		return "the Zealot: %s" % [p]
	if Melee.open_gifts(p) != ["anchorite", "heretic"] or Melee.the(p) != "THE ZEALOT":
		return "again: %s" % [Melee.open_gifts(p)]
	Melee.grant(p, "heretic")
	if String(p.name) != "THE HERETIC" or bool(p.get("burn", false)) or not bool(p.void):
		return "remade the Heretic: %s" % [p]
	return "" if Melee.glow(p) == Color("#a46aff") and Melee.glow(Melee.create("penitent")) == WeaponLooks.PENITENT_GLOW else "glow %s" % Melee.glow(p)


func test_each_form_carries_its_element_down_the_lightning() -> String:
	var want := { "zealot": "burn", "anchorite": "chill", "heretic": "void" }
	for form: String in want:
		var sc := _scene(0.0)
		var pl := _hunter("penitent", [form])
		var z := _zombie(sc, Vector3(0, 0, 1.0), 5000.0)
		var next := _zombie(sc, Vector3(4.0, 0, 4.0), 5000.0)
		_cut(sc, pl)
		var got := { "burn": next.burn > 0.0, "chill": next.chill > 0.0 or next.frozen > 0.0, "void": next.void_mark > 0.0 }
		if next.hp >= 5000.0:
			return "%s: the lightning didn't reach the next" % form
		for el: String in got:
			if bool(got[el]) != (el == want[form]):
				return "%s: the next one %s" % [form, got]
		if not (bool(got[want[form]]) and (z.burn > 0.0 or z.chill > 0.0 or z.void_mark > 0.0)):
			return "%s: the struck one untouched" % form
	return ""


func test_the_odditron_takes_a_blade_and_names_its_gift() -> String:
	var b := MapBuilder.build(MapLayout.load_file(PATH))
	var o := Odditron.new().setup(b.quest, null)
	o.roll = func() -> float: return 0.0
	o.wake()
	var altar := Vector3(o.data.front.x, 0, o.data.front.y)
	var k := Melee.create("knife")
	var n := o.near(altar, "knife", k, true)
	if String(n.get("prompt", "")) != "OFFER THE KNIFE" or int(n.get("cost", 0)) != Melee.OFFER_FIRST:
		return "with the knife: %s" % [n]
	if String(o.near(altar, "knife", k, false).get("prompt", "")) != "TOUCH THE RELIC":
		return "with the lantern in his other hand: %s" % [o.near(altar, "knife", k, false)]
	n.use.call()
	for i in roundi((Odditron.TAKE_T + Odditron.WORK_T + 0.2) / 0.05):
		o._process(0.05)
	var g: Array = o.events.filter(func(e: Dictionary) -> bool: return e.kind == "granted")
	if g.is_empty() or String(g[0].weapon) != "knife" or not Melee.fits(k, String(g[0].id)):
		o.free()
		return "granted %s" % [g]
	var s := o.showing()
	if String(s.get("text", "")) != String(Melee.gift(String(g[0].id)).name) or not bool(s.get("settled", false)):
		o.free()
		return "the reel shows %s" % [s]
	Melee.grant(k, String(g[0].id))
	var ready := o.near(altar, "bow", Bow.create(), true)
	if String(ready.get("prompt", "")) != "TAKE THE KNIFE":
		o.free()
		return "with the bow drawn, ready: %s" % [ready]
	ready.use.call()
	for i in 20:
		o._process(0.05)
	var back := o.use == "" and o.events.any(func(e: Dictionary) -> bool: return e.kind == "returned")
	var price := int(o.near(altar, "knife", k, true).get("cost", 0))
	var bow := int(o.near(altar, "bow", Bow.create(), true).get("cost", 0))
	o.free()
	if not back:
		return "the knife didn't come back"
	return "" if price == Melee.OFFER_FIRST + Melee.OFFER_STEP and bow == Odditron.PRICE else "next prices: knife %d, bow %d" % [price, bow]


func test_the_odditron_remakes_the_penitent() -> String:
	var b := MapBuilder.build(MapLayout.load_file(PATH))
	var o := Odditron.new().setup(b.quest, null)
	o.roll = func() -> float: return 0.5
	o.wake()
	var altar := Vector3(o.data.front.x, 0, o.data.front.y)
	var p := Melee.create("penitent")
	Melee.grant(p, "anchorite")
	var n := o.near(altar, "penitent", p, true)
	if String(n.get("prompt", "")) != "OFFER THE ANCHORITE":
		o.free()
		return "with the Anchorite: %s" % [n]
	n.use.call()
	for i in roundi((Odditron.TAKE_T + Odditron.WORK_T + 0.2) / 0.05):
		o._process(0.05)
	var g: Array = o.events.filter(func(e: Dictionary) -> bool: return e.kind == "granted")
	o.free()
	if g.is_empty() or not (String(g[0].id) in ["zealot", "heretic"]):
		return "remade into %s" % [g]
	return ""
