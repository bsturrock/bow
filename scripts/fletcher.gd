class_name Fletcher
extends RefCounted

const COST := 750
const REACH := 1.0

var tables: Array = []
var era: EraWorld


func setup(quest: Dictionary, era_: EraWorld = null) -> Fletcher:
	tables = quest.get("fletchers", [])
	era = era_
	return self


func near(pos: Vector3) -> bool:
	for t: Dictionary in tables:
		if Quests._to_rect(t.rect, pos) < REACH and (era == null or era.drawn_at(int(t.era), Vector2(pos.x, pos.z))):
			return true
	return false


static func craft(pl: Player, points: int) -> Dictionary:
	var room := int(pl.bow.quiver) - pl.ammo
	if room <= 0:
		return { "spent": 0, "made": 0, "error": "QUIVER FULL" }
	if points < COST:
		return { "spent": 0, "made": 0, "error": "NOT ENOUGH POINTS" }
	pl.ammo += room
	return { "spent": COST, "made": room, "error": "" }
