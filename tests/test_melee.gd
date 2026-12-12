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
