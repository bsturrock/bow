class_name Workbench
extends RefCounted
## The workbench: the forge against the smithy's back wall (user, 2026-12-02, pointing it out in a
## screenshot; the anvil and the bench of tools are scenery): standing in the smithy, E at it opens its panel for the weapon in hand; 1-5 buy a rank of one of its stats (Bow.STATS,
## in ORDER) at the bow's price (Bow.cost); E or Esc closes it, and it closes if he walks off. The game
## doesn't pause (user): mid-wave, shopping is a risk. Only the bow so far; the machete's come later.

const REACH := 1.0              # m from the bench: right up to it (user: no hand-holding)
const ORDER := ["damage", "velocity", "accuracy", "quiver", "speed"]   # keys 1-5

var bench: Array = []           # [x0, z0, x1, z1]
var room: Array = []            # the smithy's [x0, z0, x1, z1]: the bench is used from inside
var open := false


## `quest` as MapBuilder.quest has it.
func setup(quest: Dictionary) -> Workbench:
	var sm: Dictionary = quest.get("smithy", {})
	bench = sm.get("bench", [])
	room = sm.get("rect", [])
	return self


## Whether he's at the bench: in the smithy, right up to it (not through the wall from outside).
func near(pos: Vector3) -> bool:
	if bench.is_empty():
		return false
	if not (pos.x > float(room[0]) and pos.x < float(room[2]) and pos.z > float(room[1]) and pos.z < float(room[3])):
		return false
	return Quests._to_rect(bench, pos) < REACH


## Buy the next rank of `key` on `bow` with `points`: { spent, error ("" or what to tell him) }.
static func upgrade(bow: Dictionary, key: String, points: int) -> Dictionary:
	if Bow.rank_of(bow, key) >= Bow.MAX_RANK:
		return { "spent": 0, "error": "%s MAXED" % String(Bow.STATS[key].name).to_upper() }
	var c := Bow.cost(bow)
	if points < c:
		return { "spent": 0, "error": "NOT ENOUGH POINTS" }
	Bow.buy(bow, key)
	return { "spent": c, "error": "" }
