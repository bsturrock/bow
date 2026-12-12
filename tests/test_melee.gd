extends RefCounted


func test_he_starts_with_the_knife() -> String:
	var pl := Player.new()
	return "" if pl.slots == ["bow", "knife"] and pl.melee.id == "knife" else "slots %s, melee %s" % [pl.slots, pl.melee.id]


func test_knife_ranks_at_the_workbench() -> String:
	var k := Melee.create("knife")
	if Workbench.keys("knife") != ["damage", "speed"]:
		return "the knife's rows: %s" % [Workbench.keys("knife")]
	if Workbench.upgrade(k, "knife", "damage", 299).error != "NOT ENOUGH POINTS":
		return "a rank for less than 300"
	var r := Workbench.upgrade(k, "knife", "damage", 300)
	if r.error != "" or int(r.spent) != 300 or not is_equal_approx(float(k.dmg), 70.0):
		return "first rank: %s, dmg %.0f" % [r, float(k.dmg)]
	r = Workbench.upgrade(k, "knife", "speed", 9999)
	if int(r.spent) != 450 or not is_equal_approx(float(k.swing), 0.38) or not is_equal_approx(float(k.dmg), 70.0):
		return "second rank: %s, swing %.2f dmg %.0f" % [r, float(k.swing), float(k.dmg)]
	for i in 3:
		Workbench.upgrade(k, "knife", "speed", 9999)
	r = Workbench.upgrade(k, "knife", "speed", 9999)
	if r.error != "SWING SPEED MAXED" or not is_equal_approx(float(k.swing), 0.27):
		return "past the last speed rank: %s, swing %.2f" % [r, float(k.swing)]
	return "" if float(k.range) == float(Melee.WEAPONS.knife.range) and int(k.cleave) == 1 else "the knife reached further"


func test_machete_edge_cuts_through_armour() -> String:
	var m := Melee.create("machete")
	for i in 4:
		Melee.buy(m, "edge")
	if not (is_equal_approx(float(m.through), 0.9) and is_equal_approx(float(m.wear), 2.4) and float(m.sever) > float(Melee.WEAPONS.machete.sever)):
		return "edge 4: %s" % [m]
	return "" if Melee.rank_desc(m, "edge") == "Maxed" else "desc %s" % Melee.rank_desc(m, "edge")


func test_the_bench_cannot_work_the_penitent() -> String:
	return "" if Workbench.keys("penitent").is_empty() and Workbench.ladder_of("penitent").is_empty() else "rows %s" % [Workbench.keys("penitent")]


func test_wield_swaps_and_keeps_ranks() -> String:
	var pl := Player.new()
	Melee.buy(pl.melee, "damage")
	pl.select(1)
	var old := pl.wield(Melee.create("penitent"))
	if pl.slots[1] != "penitent" or pl.weapon != "penitent" or pl.melee.id != "penitent":
		return "after taking the Penitent: slots %s, weapon %s" % [pl.slots, pl.weapon]
	if old.id != "knife" or Ranks.rank_of(old, "damage") != 1 or not is_equal_approx(float(old.dmg), 70.0):
		return "the knife came back as %s" % [old]
	return ""


func test_a_replaced_weapon_is_laid_down_and_taken_back() -> String:
	var pl := Player.new()
	Melee.buy(pl.melee, "speed")
	var laid := LaidWeapons.new().setup(pl, null, null)
	var at := Vector3(4, 0, 4)
	laid.lay(pl.wield(Melee.create("penitent")), at, 0.6)
	var err := ""
	if not laid.near(at + Vector3(3, 0, 0)).is_empty():
		err = "offered from 3 m"
	var o := laid.near(at + Vector3(0.9, 0, 0))
	if err == "" and String(o.get("prompt", "")) != "TAKE THE KNIFE":
		err = "by it: %s" % [o]
	if err == "":
		(o.use as Callable).call()
		if pl.melee.id != "knife" or Ranks.rank_of(pl.melee, "speed") != 1:
			err = "took back %s" % [pl.melee]
		elif String(laid.near(at).get("prompt", "")) != "TAKE THE PENITENT":
			err = "the Penitent wasn't left in its place: %s" % [laid.near(at)]
	laid.free()
	return err


func test_a_blade_away_with_the_relic_is_never_laid_down() -> String:
	var pl := Player.new()
	var knife := pl.melee
	var laid := LaidWeapons.new().setup(pl, null, null)
	laid.lay(pl.wield(Melee.create("machete")), Vector3(4, 0, 4), 0.0)
	pl.slots[Player.MELEE_SLOT] = ""
	var at := Vector3(8, 0, 8)
	laid.lay(pl.wield(Melee.create("penitent")), at, 0.0)
	var err := ""
	if laid.laid.size() != 1 or pl.slots[1] != "penitent":
		err = "with the machete away, taking the Penitent laid %s" % [laid.laid.map(func(s: Dictionary) -> String: return s.weapon.id)]
	pl.slots[Player.MELEE_SLOT] = ""
	var o := laid.near(Vector3(4, 0, 4))
	if err == "":
		(o.use as Callable).call()
		if pl.melee.id != "knife" or laid.laid.size() != 0 or knife != pl.melee:
			err = "with the Penitent away, taking the knife left %s laid" % [laid.laid.map(func(s: Dictionary) -> String: return s.weapon.id)]
	laid.free()
	return err


func test_two_blades_the_relic_hands_back_lie_apart_and_each_is_offered() -> String:
	var pl := Player.new()
	var laid := LaidWeapons.new().setup(pl, null, null)
	var relic := Vector3(17, 0, 4)
	pl.wield(Melee.create("machete"))
	var machete := pl.melee
	pl.slots[Player.MELEE_SLOT] = ""
	pl.wield(Melee.create("knife"))
	laid.lay(pl.wield(machete), relic, 0.0)
	pl.slots[Player.MELEE_SLOT] = ""
	pl.wield(Melee.create("penitent"))
	laid.lay(pl.wield(machete), relic, 0.0)
	var err := ""
	if laid.laid.size() != 2 or LaidWeapons._rect2(laid.laid[0].rect).intersects(LaidWeapons._rect2(laid.laid[1].rect)):
		err = "the knife and the Penitent lie on each other: %s" % [laid.laid.map(func(s: Dictionary) -> Array: return s.rect)]
	var offered := {}
	for spot: Dictionary in laid.laid:
		var at: Vector3 = spot.at
		offered[String(laid.near(at).get("prompt", ""))] = true
	if err == "" and offered.keys() != ["TAKE THE KNIFE", "TAKE THE PENITENT"] and offered.keys() != ["TAKE THE PENITENT", "TAKE THE KNIFE"]:
		err = "standing on each, the prompts were %s" % [offered.keys()]
	laid.free()
	return err


func test_a_laid_knife_is_offered_only_right_up_against_it() -> String:
	var pl := Player.new()
	var laid := LaidWeapons.new().setup(pl, null, null)
	var at := Vector3(4, 0, 4)
	laid.lay(pl.wield(Melee.create("machete")), at, 0.7)
	var err := ""
	for d: Vector3 in [Vector3(1.4, 0, 0), Vector3(0, 0, 1.4), Vector3(-1.4, 0, 0), Vector3(0, 0, -1.4), Vector3(1.1, 0, 1.1)]:
		if not laid.near(at + d).is_empty():
			err = "the knife offered from %.1f m away" % d.length()
	if err == "" and String(laid.near(at + Vector3(0.9, 0, 0)).get("prompt", "")) != "TAKE THE KNIFE":
		err = "not offered at 0.9 m"
	laid.free()
	return err


func test_a_quick_swing_is_not_carried_to_the_next_blade() -> String:
	var pl := Player.new()
	pl.select(Player.MELEE_SLOT)
	pl.hasted = true
	pl.wield(Melee.create("penitent"))
	for i in 30:
		pl.update(1.0 / 60.0, { "fire_down": true, "fire_pressed": true }, null)
		if pl.swing_t >= 0.0:
			break
	return "" if pl.swing_t >= 0.0 and pl.swing_rate == 1.0 else "the Penitent's first swing ran at %.1f" % pl.swing_rate
