class_name LanternBench

const ASKED_FOR := "--lantern"
const QUEST := "lantern"
const KEPT := ["capstan", "well", "rope_below"]


static func wanted(args: PackedStringArray) -> bool:
	return not args.has(ASKED_FOR)


static func put_away(b: MapBuilder) -> void:
	var stays := func(made: Dictionary) -> bool: return String(made.get("quest", "")) != QUEST and Era.in_present(made)
	b.pieces = b.pieces.filter(stays)
	b.colliders = b.colliders.filter(stays)
	b.lights = b.lights.filter(stays)
	b.era_colliders = b.era_colliders.filter(stays)
	if b.quest.has("journals"):
		b.quest.journals = (b.quest.journals as Array).filter(stays)
	for made: Dictionary in [b.roofs, b.occluders]:
		for id: String in made.keys():
			if not stays.call(made[id]):
				made.erase(id)
	b.layout.data.erase("past")
	b.quest.lantern = _the_rope_and_the_well(b.quest.get("lantern", {}))


static func _the_rope_and_the_well(spots: Dictionary) -> Dictionary:
	var kept := { "water": [], "lamps": [], "sights": [] }
	for id: String in KEPT:
		if spots.has(id):
			kept[id] = spots[id]
	kept.climbs = (spots.get("climbs", []) as Array).filter(func(c: Dictionary) -> bool:
		return (c.ends as Array).all(func(end: String) -> bool: return kept.has(end)))
	return kept
