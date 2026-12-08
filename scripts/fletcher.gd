class_name Fletcher
extends RefCounted

const COST := 750
const REACH := 1.0

var table: Array = []


func setup(quest: Dictionary) -> Fletcher:
	table = quest.get("fletcher", {}).get("rect", [])
	return self


func near(pos: Vector3) -> bool:
	return not table.is_empty() and Quests._to_rect(table, pos) < REACH


static func craft(pl: Player, points: int) -> Dictionary:
	var room := int(pl.bow.quiver) - pl.ammo
	if room <= 0:
		return { "spent": 0, "made": 0, "error": "QUIVER FULL" }
	if points < COST:
		return { "spent": 0, "made": 0, "error": "NOT ENOUGH POINTS" }
	pl.ammo += room
	return { "spent": COST, "made": room, "error": "" }
