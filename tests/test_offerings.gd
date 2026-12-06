extends RefCounted
## The shrine's offerings (Offerings): one for every gift, each where a body can stand to pick it up; laid on the
## shrine, the next judgement offers that gift alone. Past Buffs.FREE gifts the shrine turns.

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


## Carrying an offering doesn't lay it: E still stands in judgement for two cards; F lays it, its own choice.
func test_carrying_an_offering_still_gives_two_cards() -> String:
	var o := Offerings.new().setup(b.quest, null)
	var s := Shrine.new()
	s.data = b.quest
	s.state = "awake"
	s.offerings = o
	o.take("stride")
	var front: Vector3 = Vector3(float(b.quest.shrine.rect[2]) + 0.3, 0, (float(b.quest.shrine.rect[1]) + float(b.quest.shrine.rect[3])) / 2.0)
	var q := s.near(front, [])
	var err := ""
	if String(q.get("prompt", "")) != "STAND IN JUDGEMENT" or not q.has("alt") or not String(q.alt.prompt).contains("FEATHER"):
		err = "at the shrine with the feather: %s" % [q]
	else:
		(q.use as Callable).call()
		if s.offer.size() != 2:
			err = "E with the feather carried gave %s" % [s.offer]
		elif s.placed != "" or o.carried() != ["stride"]:
			err = "the feather was laid without F"
	o.free()
	s.free()
	return err


func test_the_shrine_turns_past_three_gifts() -> String:
	var pl := Player.new()
	var ids: Array = Buffs.LIST.keys()
	for i in Buffs.FREE:
		Buffs.grant(pl, ids[i])
	if Buffs.taint(pl) != 0.0:
		return "turned after %d gifts: %.2f" % [Buffs.FREE, Buffs.taint(pl)]
	Buffs.grant(pl, ids[Buffs.FREE])
	return "" if Buffs.taint(pl) > 0.0 else "not turned after %d gifts" % (Buffs.FREE + 1)
