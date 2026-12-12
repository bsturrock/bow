class_name Workbench
extends RefCounted

const REACH := 1.0

var bench: Array = []
var room: Array = []
var open := false


func setup(quest: Dictionary) -> Workbench:
	var sm: Dictionary = quest.get("smithy", {})
	bench = sm.get("bench", [])
	room = sm.get("rect", [])
	return self


func near(pos: Vector3) -> bool:
	if bench.is_empty():
		return false
	if not (pos.x > float(room[0]) and pos.x < float(room[2]) and pos.z > float(room[1]) and pos.z < float(room[3])):
		return false
	return Quests._to_rect(bench, pos) < REACH


func at() -> Vector3:
	return Vector3((float(bench[0]) + float(bench[2])) * 0.5, 1.0, (float(bench[1]) + float(bench[3])) * 0.5)


static func ladder_of(weapon: String) -> Dictionary:
	return Bow.LADDER if weapon == "bow" else Melee.LADDERS.get(weapon, {})


static func keys(weapon: String) -> Array:
	return ladder_of(weapon).get("stats", {}).keys()


static func desc(w: Dictionary, weapon: String, key: String) -> String:
	return Bow.rank_desc(w, key) if weapon == "bow" else Melee.rank_desc(w, key)


static func upgrade(w: Dictionary, weapon: String, key: String, points: int) -> Dictionary:
	var ladder := ladder_of(weapon)
	if Ranks.next_rank(ladder, w, key).is_empty():
		return { "spent": 0, "error": "%s MAXED" % String(ladder.stats[key].name).to_upper() }
	var c := Ranks.cost(w, ladder)
	if points < c:
		return { "spent": 0, "error": "NOT ENOUGH POINTS" }
	if weapon == "bow":
		Bow.buy(w, key)
	else:
		Melee.buy(w, key)
	return { "spent": c, "error": "" }
