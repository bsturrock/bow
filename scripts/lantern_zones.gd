class_name LanternZones
extends RefCounted

const ZONES := {
	"village": { "place": "above", "spots": ["hook", "board", "cleat", "well", "hatch_above", "ladder", "stand"], "lamps": true, "water": true },
	"cistern": { "place": "below", "spots": ["rope_below", "lantern"], "water": true },
	"pocket_west": { "place": "below", "spots": [], "water": true },
	"pocket_mid": { "place": "below", "spots": [], "water": true },
	"strongroom": { "place": "below", "spots": ["chest"], "water": true },
	"pocket_east": { "place": "below", "spots": ["hatch_below"], "water": true },
	"attic": { "place": "attic", "spots": ["attic_hatch"], "water": false },
}
const WAYS := [
	{ "a": "cistern", "b": "pocket_west", "name": "the bricked arch", "present_blocks": true, "by_the_stone": true },
	{ "a": "pocket_west", "b": "pocket_mid", "name": "the west fall", "present_blocks": true },
	{ "a": "pocket_mid", "b": "strongroom", "name": "the strongroom's bricked door", "present_blocks": true },
	{ "a": "pocket_mid", "b": "pocket_east", "name": "the east fall", "present_blocks": true },
]


static func passable(way: Dictionary, lit: bool, done: bool, on_its_stone := false) -> bool:
	return not bool(way.present_blocks) or lit or done or (on_its_stone and bool(way.get("by_the_stone", false)))


static func zone_of(spot: String) -> String:
	for z: String in ZONES:
		if (ZONES[z].spots as Array).has(spot):
			return z
	return ""
