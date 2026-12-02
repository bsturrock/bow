class_name Fletcher
extends RefCounted
## The fletcher's table at the camp (user, 2026-12-02: "a craft arrows option at camp that costs like 750"): E
## there fills the quiver, for points. Game asks near() and calls craft().

const COST := 750
const REACH := 1.0              # m from the table: right up to it (user: no hand-holding)

var table: Array = []           # [x0, z0, x1, z1]


## `quest` as MapBuilder.quest has it.
func setup(quest: Dictionary) -> Fletcher:
	table = quest.get("fletcher", {}).get("rect", [])
	return self


func near(pos: Vector3) -> bool:
	return not table.is_empty() and Quests._to_rect(table, pos) < REACH


## Fill `pl`'s quiver for `points`: { spent, made (arrows), error ("" or what to tell him) }.
static func craft(pl: Player, points: int) -> Dictionary:
	var room := int(pl.bow.quiver) - pl.ammo
	if room <= 0:
		return { "spent": 0, "made": 0, "error": "QUIVER FULL" }
	if points < COST:
		return { "spent": 0, "made": 0, "error": "NOT ENOUGH POINTS" }
	pl.ammo += room
	return { "spent": COST, "made": room, "error": "" }
