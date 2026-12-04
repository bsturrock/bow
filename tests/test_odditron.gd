extends RefCounted
## The Odditron on the chapel's altar (2026-12-02): where its things are, the handle, the organ's crank, waking,
## and giving the bow a power it doesn't have, the bow only.

const PATH := "res://assets/maps/hallowmere.json"

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _odd() -> Odditron:
	var o := Odditron.new().setup(b.quest, null)
	var n := [0]
	o.roll = func() -> float:
		n[0] += 1
		return 0.0 if n[0] % 3 == 1 else fmod(n[0] * 0.37, 1.0)
	return o


static func _run(o: Odditron, secs: float, held := false) -> void:
	var t := 0.0
	while t < secs:
		o.crank(0.05, held)
		o._process(0.05)
		t += 0.05


func _at_rect(r: Array) -> Vector3:
	return Vector3((float(r[0]) + float(r[2])) / 2.0, 0, float(r[3]) + 0.5)


func test_its_things_are_in_the_chapel() -> String:
	var q: Dictionary = b.quest.get("odditron", {})
	if q.is_empty() or not q.has("organ") or not q.has("handle") or (q.get("candles", []) as Array).is_empty():
		return "quest data: %s" % [q.keys()]
	var l := b.layout
	for p: Vector3 in [q.cradle, q.organ.spindle]:
		if l.area_at(p.x, p.z) != "C":
			return "%s isn't in the chapel" % p
	# the handle's in the floodgate house's pond, "where the wheel drinks" (user, 2026-12-03)
	if l.area_at(q.handle.at.x, q.handle.at.z) != "W":
		return "the handle's at %s, not in the floodgate house" % q.handle.at
	# the altar at the nave's back, against the north wall (user)
	var c: Vector3 = q.cradle
	if c.z > -48.0:
		return "the altar's at z %.1f, not the north wall" % c.z
	# the way up to it is clear: a walker can stand in front of it
	var grid := b.full_grid()
	var f: Vector2 = q.front
	return "" if grid.is_clear(f.x, f.y + 0.4, 0.4) else "no room in front of the altar"


func test_the_nave_is_easy_to_walk() -> String:
	# what's left of the pews leaves a clear aisle from the south arcade to the altar
	var grid := b.full_grid()
	var f: Vector2 = b.quest.odditron.front
	var z := f.y + 0.4
	while z < f.y + 13.0:
		if not grid.is_clear(f.x, z, 0.4):
			return "the aisle's blocked at z %.1f" % z
		z += 0.5
	return ""


func test_handle_crank_wake() -> String:
	var o := _odd()
	var cu: Array = o.data.organ.crank_use
	var crank := _at_rect(cu)
	var bow := Bow.create()
	if o.near(crank, "bow", bow).get("prompt", "") != "TRY THE ORGAN":
		return "no handle: %s" % o.near(crank, "bow", bow)
	var altar := Vector3(o.data.front.x, 0, o.data.front.y)
	if o.near(altar, "bow", bow).get("prompt", "") != "TOUCH THE RELIC":
		return "asleep: %s" % o.near(altar, "bow", bow)
	o.near(_at_rect(o.data.handle.rect), "bow", bow).use.call()
	if not o.has_handle:
		return "no handle taken"
	o.near(crank, "bow", bow).use.call()
	if o.state != "charging" or not o.near(crank, "bow", bow).get("hold", false):
		return "fitting: %s %s" % [o.state, o.near(crank, "bow", bow)]
	_run(o, 3.0, true)
	var mid := o.charge
	_run(o, 2.0, false)
	if o.charge >= mid or o.charge <= 0.0:
		return "let go it should ebb: %.2f -> %.2f" % [mid, o.charge]
	_run(o, 5.0, true)
	if o.state != "ready":
		return "full: %s %.2f" % [o.state, o.charge]
	o.play_hymn()
	if o.state != "flowing":
		return "hymn played: %s" % o.state
	_run(o, Odditron.FLOW_T + 0.7)
	return "" if o.state == "awake" else "not awake: %s" % o.state


func test_it_gives_the_bow_a_power_it_lacks() -> String:
	var o := _odd()
	o.wake()
	var altar := Vector3(o.data.front.x, 0, o.data.front.y)
	var bow := Bow.create()
	if o.near(altar, "machete", bow).has("cost"):
		return "it took the machete"   # only the bow for now (user)
	var n := o.near(altar, "bow", bow)
	if int(n.get("cost", 0)) != Odditron.PRICE:
		return "first price %s" % n
	Bow.grant_perk(bow, "ember")
	n.use.call()
	_run(o, Odditron.TAKE_T + Odditron.WORK_T + 0.2)
	if o.use != "ready" or o.perk == "" or o.perk in ["ember", "rime"]:
		return "landed on %s (%s)" % [o.perk, o.use]
	if not o.events.any(func(e: Dictionary) -> bool: return e.kind == "granted"):
		return "nothing granted"
	o.near(altar, "bow", bow).use.call()
	_run(o, 1.0)
	if o.use != "" or not o.events.any(func(e: Dictionary) -> bool: return e.kind == "returned"):
		return "the bow didn't come back"
	return "" if int(o.near(altar, "bow", bow).get("cost", 0)) == Odditron.PRICE + Odditron.STEP else "second price"


func test_nothing_left_to_give() -> String:
	var bow := Bow.create()
	for id: String in ["splinter", "lance", "powder", "livewire", "rime"]:
		Bow.grant_perk(bow, id)
	return "" if Odditron.open_perks(bow).is_empty() else "still open: %s" % [Odditron.open_perks(bow)]


func test_three_powers_at_most() -> String:
	var bow := Bow.create()
	for id: String in ["splinter", "lance", "powder"]:
		Bow.grant_perk(bow, id)
	return "" if Odditron.open_perks(bow).is_empty() else "a fourth on offer: %s" % [Odditron.open_perks(bow)]


func test_names_change_each_time() -> String:
	var seen := {}
	var last := ""
	for perks: Array in [["ember"], ["ember", "rime"], ["rime", "livewire", "lance"], ["powder", "splinter"]]:
		for k in 20:
			var n := BowNames.make(perks, randf, last)
			if n == "" or n == last:
				return "%s gave '%s' after '%s'" % [perks, n, last]
			seen[n] = true
			last = n
	return "" if seen.size() > 40 else "only %d names in 80" % seen.size()


func test_the_aura_shows_each_power() -> String:
	var bow := Node3D.new()
	var limb := MeshInstance3D.new()
	limb.mesh = BoxMesh.new()
	bow.add_child(limb)
	var a := BowAura.new()
	bow.add_child(a)
	a.set_perks(["ember", "livewire"], 7)
	# just the bow aglow and its light (user, 2026-12-03: "no motes, same bow model just glowing bright")
	var ok := not a._shell.is_empty() and a._light != null and a._motes.is_empty() and a._rings.is_empty() and a._veins.is_empty() and a.visible
	a.set_perks([], 7)
	ok = ok and not a.visible
	bow.free()
	return "" if ok else "aura parts wrong"


func test_rift_beams_fly_straight_and_free() -> String:
	var p := Player.new()
	Bow.grant_perk(p.bow, "rift")
	var plain := Bow.create()
	var ammo := p.ammo
	var shot := p._fire()
	if not shot.get("beam", false) or p.ammo != ammo or absf(p.cells - (Bow.CELLS - 1)) > 0.01:
		return "not a battery beam: %s, ammo %d -> %d, cells %.1f" % [shot.get("beam"), ammo, p.ammo, p.cells]
	if float(shot.speed) < float(plain.speed) * 3.0 or float(shot.power) < 0.84 or absf(float(shot.dmg) - float(plain.dmg) * Bow.PERK_DMG) > 0.01:
		return "beam too weak: %s" % shot
	var ar := Arrows.new()
	ar.bounds = Rect2(-500, -500, 1000, 1000)
	var a := ar.fire(Vector3(0, 1.4, 0), Vector3(0, 0, -1), shot)
	for k in 10:
		ar.update(1.0 / 60.0, null)
	var drop := 1.4 - float(a.pos.y)
	var far := -float(a.pos.z)
	ar.free()
	return "" if absf(drop) < 0.001 and far > 25.0 else "arced %.3f m, went %.1f m" % [drop, far]


func test_rift_and_powder_dont_mix() -> String:
	var bow := Bow.create()
	Bow.grant_perk(bow, "powder")
	if "rift" in Odditron.open_perks(bow):
		return "rift offered with powder"
	Bow.grant_perk(bow, "rift")
	return "" if not Bow.has_perk(bow, "powder") and not bool(bow.explosive) else "both held: %s" % [bow.perks]


func test_rift_is_rare() -> String:
	var open := Odditron.open_perks(Bow.create())
	var n := {}
	for k in 1000:
		var id := Odditron.pick(open, (k + 0.5) / 1000.0)
		n[id] = int(n.get(id, 0)) + 1
	return "" if int(n.get("rift", 0)) < int(n.get("lance", 0)) * 0.4 and int(n.get("rift", 0)) > 0 else "rolls: %s" % n


func test_every_power_the_same_damage() -> String:
	var base := float(Bow.create().dmg)
	for id: String in Bow.PERKS:
		var b := Bow.create()
		Bow.grant_perk(b, id)
		if absf(float(b.dmg) - base * Bow.PERK_DMG) > 0.01:
			return "%s: %.1f" % [id, b.dmg]
	var b3 := Bow.create()
	for id: String in ["splinter", "lance", "ember"]:
		Bow.grant_perk(b3, id)
	return "" if absf(float(b3.dmg) - base * pow(Bow.PERK_DMG, 3)) < 0.01 else "three: %.1f" % b3.dmg


func test_acid_corrodes_and_melts() -> String:
	var ef := Effects.new()
	var z := Zombie.new()
	z.hp = 100.0
	z.max_hp = 100.0
	ef.roll = func() -> float: return 0.9   # RIME's odds: nothing past slow + freeze
	ef.pre_hit({ "acid": true, "dmg": 50.0 }, z)
	var ok := z.acid <= 0.0 and not z.melting
	ef.roll = func() -> float: return 0.5   # corroding (as slowed)
	ef.pre_hit({ "acid": true, "dmg": 50.0 }, z)
	ok = ok and z.acid > 0.0 and not z.melting
	ef.roll = func() -> float: return 0.1   # melted (as frozen)
	ef.pre_hit({ "acid": true, "dmg": 50.0 }, z)
	ok = ok and z.melting
	var why := "acid: %s %s" % [z.acid, z.melting]
	z.free()
	ef.free()
	return "" if ok else why


func test_acid_rides_the_arrow() -> String:
	var p := Player.new()
	Bow.grant_perk(p.bow, "acid")
	var shot := p._fire()
	var ar := Arrows.new()
	var a := ar.fire(Vector3(0, 1, 0), Vector3(0, 0, -1), shot)
	var ok := bool(shot.get("acid", false)) and bool(a.get("acid", false))
	ar.free()
	return "" if ok else "acid lost: shot %s arrow %s" % [shot.get("acid"), a.get("acid")]


func test_unseen_zombies_still_take_arrows() -> String:
	# Sight hides a zombie he can't see; an arrow into it must still hit (hidden parts were skipped)
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	root.add_child(m)
	root.visible = false
	var r := Hitbox.ray_parts([m], [Vector3(0.3, 0.3, 0.3)], ["torso"], Vector3(0, 0, -3), Vector3(0, 0, 3))
	m.visible = false
	var r2 := Hitbox.ray_parts([m], [Vector3(0.3, 0.3, 0.3)], ["torso"], Vector3(0, 0, -3), Vector3(0, 0, 3))
	root.free()
	return "" if not r.is_empty() and r2.is_empty() else "hidden zombie hit %s, hidden part hit %s" % [not r.is_empty(), not r2.is_empty()]


## The hymn (2026-12-03): three of the six notes, random each game, one per window; cranked full the organ's
## ready, E at the keyboard opens it; three keys played and not the hymn: sour, the charge gone, crank again;
## the hymn: it wakes. Uncranked, a ready organ runs down.
func test_the_hymn() -> String:
	var o := Odditron.new().setup(b.quest, null, 7)
	if o.order.size() != 3 or q_unique(o.order).size() != 3:
		return "order %s" % [o.order]
	if (b.quest.odditron.get("windows", []) as Array).size() != 3:
		return "windows: %s" % b.quest.odditron.get("windows", [])
	var kr: Array = o.data.organ.keys_use
	var at := Vector3((float(kr[0]) + float(kr[2])) / 2.0, 0, float(kr[1]) + 0.35)
	if not b.full_grid().is_clear(at.x, at.z, 0.3):
		return "nowhere to stand at the keys"
	o.state = "charging"
	o.fitted = true
	if o.near(at, "bow", {}).get("prompt", "") == "PLAY THE ORGAN":
		return "keys open before it's ready"
	_run(o, Odditron.CRANK_T + 0.5, true)
	if o.state != "ready" or o.near(at, "bow", {}).get("prompt", "") != "PLAY THE ORGAN":
		return "not ready: %s %s" % [o.state, o.near(at, "bow", {})]
	# a wrong hymn: two right, the last wrong; nothing judged till the third
	o.play(int(o.order[0]))
	o.play(int(o.order[1]))
	if o.state != "ready":
		return "judged early: %s" % o.state
	o.play((int(o.order[2]) + 1) % Odditron.NOTES.size() if (int(o.order[2]) + 1) % Odditron.NOTES.size() != int(o.order[2]) else 0)
	if o.state != "charging" or o.charge > 0.0 or not o.events.any(func(e: Dictionary) -> bool: return e.kind == "sour"):
		return "wrong hymn didn't sour: %s %.2f" % [o.state, o.charge]
	_run(o, Odditron.CRANK_T + 0.5, true)
	o.play_hymn()
	_run(o, Odditron.FLOW_T + 0.7)
	if o.state != "awake":
		return "right hymn, not awake: %s" % o.state
	# a ready organ left alone runs down
	var o2 := Odditron.new().setup(b.quest, null, 3)
	o2.state = "charging"
	o2.fitted = true
	_run(o2, Odditron.CRANK_T + 0.5, true)
	_run(o2, Odditron.READY_T + 1.0)
	return "" if o2.state == "charging" else "ready didn't run down: %s %.2f" % [o2.state, o2.charge]


static func q_unique(a: Array) -> Array:
	var out: Array = []
	for x: Variant in a:
		if not out.has(x):
			out.append(x)
	return out
