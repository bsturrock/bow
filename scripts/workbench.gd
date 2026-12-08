class_name Workbench
extends RefCounted

const REACH := 1.0
const ORDER := ["damage", "velocity", "accuracy", "quiver", "speed"]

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


static func upgrade(bow: Dictionary, key: String, points: int) -> Dictionary:
	if Bow.rank_of(bow, key) >= Bow.MAX_RANK:
		return { "spent": 0, "error": "%s MAXED" % String(Bow.STATS[key].name).to_upper() }
	var c := Bow.cost(bow)
	if points < c:
		return { "spent": 0, "error": "NOT ENOUGH POINTS" }
	Bow.buy(bow, key)
	return { "spent": c, "error": "" }
