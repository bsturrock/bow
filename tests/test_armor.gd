extends RefCounted
## Armour on zombies (Armor): how much scrap one wears, glancing and punching through, ACID and RIFT on it,
## pieces falling off, and knights in the full harness.


func _zombie(parts: Array) -> Zombie:
	var z := Zombie.new()
	z.parts = PackedStringArray(parts)
	for p: String in parts:
		var m := MeshInstance3D.new()
		z.add_child(m)
		z.meshes.append(m)
		z.half.append(Vector3(0.15, 0.2, 0.15))
	return z


func test_scrap_is_a_random_amount() -> String:
	var counts := {}
	for k in 200:
		var n := Armor.scrap_parts((k + 0.5) / 200.0).size()
		counts[n] = int(counts.get(n, 0)) + 1
	if not counts.has(1) or counts.keys().max() < 4:
		return "amounts: %s" % counts
	var heads := 0
	for k in 100:
		if "head" in Armor.scrap_parts(0.1):
			heads += 1
	return "" if heads > 40 else "a lone piece is a helmet %d/100" % heads


func test_glance_punch_through_and_fall() -> String:
	var z := _zombie(Armor.PARTS)
	Armor.dress(z, "scrap", ["head"], 100.0)   # 80 hp
	var weak := { "dmg": 40.0, "power": 0.55 }
	if Armor.arrow(z, "head", weak, Vector3.ZERO, Vector3.FORWARD) != "deflect":
		return "a weak arrow didn't glance off"
	if absf(float(z.armor.head.hp) - 60.0) > 0.01:
		return "glance chip: %.1f" % z.armor.head.hp
	var hard := { "dmg": 40.0, "power": 0.9 }
	if Armor.arrow(z, "head", hard, Vector3.ZERO, Vector3.FORWARD) != "through":
		return "a hard one didn't punch through"
	Armor.arrow(z, "head", hard, Vector3.ZERO, Vector3.FORWARD)
	var gone := not Armor.covers(z, "head")
	z.free()
	return "" if gone else "the helmet never fell"


func test_plate_is_harder() -> String:
	var z := _zombie(Armor.PARTS)
	Armor.dress(z, "plate", Armor.PARTS, 100.0)
	var ok := z.armor.size() == Armor.PARTS.size()
	ok = ok and Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.8 }, Vector3.ZERO, Vector3.FORWARD) == "deflect"
	ok = ok and Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.9 }, Vector3.ZERO, Vector3.FORWARD) == "through"
	z.free()
	return "" if ok else "plate: a knight not fully armoured, or punched by a middling arrow"


func test_acid_eats_and_rift_barely_marks() -> String:
	var z := _zombie(Armor.PARTS)
	Armor.dress(z, "plate", ["torso", "head"], 100.0)   # 200 hp each
	Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.55, "acid": true }, Vector3.ZERO, Vector3.FORWARD)
	var acid_left := float(z.armor.torso.hp)
	var r := Armor.arrow(z, "head", { "dmg": 40.0, "power": 0.9, "beam": true }, Vector3.ZERO, Vector3.FORWARD)
	var beam_left := float(z.armor.head.hp)
	z.free()
	if acid_left > 200.0 - 40.0 * Armor.ACID_WEAR:
		return "acid only took %.0f" % (200.0 - acid_left)
	return "" if r == "through" and beam_left > 190.0 else "beam: %s, left %.0f" % [r, beam_left]


func test_knights_from_wave_twelve() -> String:
	if float(Horde.wave_mix(11).get("knight", 0.0)) > 0.0 or float(Horde.wave_mix(14).get("knight", 0.0)) <= 0.0:
		return "knights: wave 11 %s, 14 %s" % [Horde.wave_mix(11).knight, Horde.wave_mix(14).knight]
	return "" if Horde.scrap_chance(5) == 0.0 and Horde.scrap_chance(10) > 0.2 else "scrap odds"


## Velocity (the anti-armour stat): `shred` multiplies what an arrow takes off a piece; `bypass` is the chance it
## finds a gap and goes in as if the armour weren't there (the piece hardly marked).
func test_velocity_shreds_and_slips_past() -> String:
	var z := _zombie(Armor.PARTS)
	Armor.dress(z, "plate", ["torso", "head"], 100.0)   # 200 hp each
	var never := func() -> float: return 0.99
	var always := func() -> float: return 0.0
	Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.55 }, Vector3.ZERO, Vector3.FORWARD, never)
	var plain := 200.0 - float(z.armor.torso.hp)
	Armor.arrow(z, "head", { "dmg": 40.0, "power": 0.55, "shred": 2.0 }, Vector3.ZERO, Vector3.FORWARD, never)
	var shredded := 200.0 - float(z.armor.head.hp)
	var r := Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.55, "bypass": 0.3 }, Vector3.ZERO, Vector3.FORWARD, always)
	var r2 := Armor.arrow(z, "torso", { "dmg": 40.0, "power": 0.55, "bypass": 0.3 }, Vector3.ZERO, Vector3.FORWARD, never)
	z.free()
	if not is_equal_approx(shredded, plain * 2.0):
		return "shred x2 took %.1f, plain %.1f" % [shredded, plain]
	return "" if r == "bypass" and r2 == "deflect" else "bypass: %s, missed: %s" % [r, r2]
