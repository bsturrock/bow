extends RefCounted
## The shrine's offerings (Offerings): one for every gift, each where a body can stand to pick it up; laid on the
## shrine, the next judgement offers that gift alone. Past Buffs.FREE gifts, each comes with a bane, worse each time.

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))


func test_every_gift_has_an_offering_within_reach() -> String:
	var off: Dictionary = b.quest.get("offerings", {})
	for id: String in Buffs.LIST:
		if not off.has(id):
			return "no offering for %s" % id
	var grid := b.full_grid()
	for id: String in off:
		var r: Array = off[id].rect
		var ok := false
		for k in 24:
			var a := TAU * k / 24.0
			for d: float in [0.5, 0.75, 0.95]:
				var p := Vector3((float(r[0]) + float(r[2])) / 2.0 + cos(a) * (0.3 + d), 0, (float(r[1]) + float(r[3])) / 2.0 + sin(a) * (0.3 + d))
				if Quests._to_rect(r, p) < Offerings.REACH and grid.is_clear(p.x, p.z, 0.3) and b.layout.area_at(p.x, p.z) != "":
					ok = true
		if not ok:
			return "the %s (%s) can't be reached" % [off[id].name, id]
	return ""


func test_an_offering_decides_the_judgement() -> String:
	var o := Offerings.new().setup(b.quest, null)
	var s := Shrine.new()
	s.data = b.quest
	s.state = "awake"
	s.offerings = o
	var at: Vector3 = b.quest.offerings.stride.at
	var err := ""
	var n := o.near(at + Vector3(0, 0, 0.5))
	if String(n.get("prompt", "")) != "TAKE THE CROW'S FEATHER":
		err = "by the feather: %s" % [n]
	else:
		(n.use as Callable).call()
		s.lay("stride")
		if s.placed != "stride" or not o.carried().is_empty():
			err = "laid: %s, still carried %s" % [s.placed, o.carried()]
		else:
			s.begin([])
			if s.offer != ["stride"] or s.placed != "":
				err = "offered %s" % [s.offer]
	o.free()
	s.free()
	return err


func test_gifts_past_three_bring_banes_worse_each_time() -> String:
	var pl := Player.new()
	var ids: Array = Buffs.LIST.keys()
	var banes: Array = []
	for i in 6:
		Buffs.grant(pl, ids[i])
		var bane := Buffs.curse(pl, func() -> float: return 0.0)
		if i < Buffs.FREE and not bane.is_empty():
			return "a bane with gift %d" % (i + 1)
		if i >= Buffs.FREE:
			if bane.is_empty():
				return "no bane with gift %d" % (i + 1)
			banes.append(bane)
	if int(banes[0].level) != 1 or int(banes[2].level) != 3 or banes[0].id == banes[1].id:
		return "banes %s" % [banes]
	var plain := Player.new()
	return "" if pl.walk_k < 1.15 or pl.max_hp < 150.0 or pl.drain_k > 0.5 or pl.heal_delay > Buffs.HEAL_DELAY or pl.cone < Sight.CONE or pl.spread_k > 1.0 \
		else "the banes changed nothing (%s)" % [pl.banes]
