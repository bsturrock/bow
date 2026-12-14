class_name LanternZones
extends RefCounted

const ZONES := {
	"village": { "place": "above", "spots": ["hook", "board", "capstan", "well", "hatch_above", "ladder", "stand"], "lamps": true, "water": true },
	"cave": { "place": "above", "spots": [], "water": true, "past_only": true },
	"cistern": { "place": "below", "spots": ["rope_below", "lantern", "pool"], "water": true },
	"pocket_arch": { "place": "below", "spots": [], "water": true },
	"pocket_mid": { "place": "below", "spots": [], "water": true },
	"strongroom": { "place": "below", "spots": ["chest"], "water": true },
	"pocket_stair": { "place": "below", "spots": ["hatch_below"], "water": true },
	"attic": { "place": "attic", "spots": ["attic_hatch", "rafter"], "water": false },
}
const WAYS := [
	{ "a": "village", "b": "cave", "name": "the gap where the lab's door is today", "past_only": true },
	{ "a": "cistern", "b": "pocket_arch", "name": "the bricked arch", "present_blocks": true },
	{ "a": "pocket_arch", "b": "pocket_mid", "name": "the first fall", "present_blocks": true },
	{ "a": "pocket_mid", "b": "strongroom", "name": "the strongroom's bricked door", "present_blocks": true },
	{ "a": "pocket_mid", "b": "pocket_stair", "name": "the second fall", "present_blocks": true },
]


static func passable(way: Dictionary, lit: bool, done: bool) -> bool:
	if bool(way.get("past_only", false)):
		return lit
	return not bool(way.present_blocks) or lit or done


static func zone_of(spot: String) -> String:
	for z: String in ZONES:
		if (ZONES[z].spots as Array).has(spot):
			return z
	return ""
