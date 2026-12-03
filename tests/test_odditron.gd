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
	for p: Vector3 in [q.cradle, q.organ.spindle, q.handle.at]:
		if l.area_at(p.x, p.z) != "C":
			return "%s isn't in the chapel" % p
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
	if o.state != "flowing":
		return "full: %s %.2f" % [o.state, o.charge]
	_run(o, Odditron.FLOW_T + 0.2)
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
	var a := BowAura.new()
	bow.add_child(a)
	a.set_perks(["ember", "livewire"], 7)
	var ok := a._veins.size() == 2 and a._rings.size() >= 2 and not a._motes.is_empty() and a.visible
	a.set_perks([], 7)
	ok = ok and not a.visible
	bow.free()
	return "" if ok else "aura parts wrong"
