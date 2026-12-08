class_name Bow
extends RefCounted

const NAME := "Longbow"
const MAX_RANK := 6
const MAX_LEVEL := 30
const COST_FIRST := 500
const COST_STEP := 250
const STATS := {
	"damage": { "name": "Damage", "ranks": [
		{ "set": { "dmg": 70.0 } }, { "set": { "dmg": 100.0 } }, { "set": { "dmg": 140.0 } },
		{ "set": { "dmg": 190.0 } }, { "set": { "dmg": 260.0 } }, { "set": { "dmg": 350.0 } },
	] },
	"velocity": { "name": "Velocity", "ranks": [
		{ "set": { "speed": 66.0, "power": 0.61, "shred": 1.2, "bypass": 0.06 } },
		{ "set": { "speed": 74.0, "power": 0.67, "shred": 1.4, "bypass": 0.12 } },
		{ "set": { "speed": 82.0, "power": 0.73, "shred": 1.6, "bypass": 0.18 } },
		{ "set": { "speed": 90.0, "power": 0.79, "shred": 1.8, "bypass": 0.24 } },
		{ "set": { "speed": 100.0, "power": 0.85, "shred": 2.0, "bypass": 0.30 }, "note": "takes limbs" },
		{ "set": { "speed": 110.0, "power": 0.9, "shred": 2.3, "bypass": 0.36 }, "note": "pins bodies" },
	] },
	"accuracy": { "name": "Accuracy", "ranks": [
		{ "set": { "hipSpread": 0.058, "head": 2.9, "aimTime": 0.89 } },
		{ "set": { "hipSpread": 0.048, "head": 3.2, "aimTime": 0.79 } },
		{ "set": { "hipSpread": 0.04, "head": 3.5, "aimTime": 0.71 } },
		{ "set": { "hipSpread": 0.033, "head": 3.8, "aimTime": 0.63 } },
		{ "set": { "hipSpread": 0.027, "head": 4.2, "aimTime": 0.56 } },
		{ "set": { "hipSpread": 0.022, "head": 4.6, "aimTime": 0.5 } },
	] },
	"quiver": { "name": "Quiver", "ranks": [
		{ "set": { "quiver": 65, "pickup": 1.9 } }, { "set": { "quiver": 80, "pickup": 2.1 } },
		{ "set": { "quiver": 100, "pickup": 2.35 } }, { "set": { "quiver": 120, "pickup": 2.6 } },
		{ "set": { "quiver": 145, "pickup": 2.9 } }, { "set": { "quiver": 175, "pickup": 3.2 } },
	] },
	"speed": { "name": "Shoot speed", "ranks": [
		{ "set": { "cooldown": 0.75 } }, { "set": { "cooldown": 0.63 } }, { "set": { "cooldown": 0.53 } },
		{ "set": { "cooldown": 0.45 } }, { "set": { "cooldown": 0.38 } }, { "set": { "cooldown": 0.32 } },
	] },
}

const PERK_DMG := 1.3

const PERKS := {
	"splinter": { "name": "SPLINTERSHOT", "weight": 0.5, "color": "#ffd36b", "excl": "volley", "min": { "shots": 3 },
		"desc": "Every release looses a fan of three arrows. Costs one.",
		"plus": { "min": { "shots": 5 } }, "plus_desc": "A shotgun spread of five arrows, wider. Still costs one." },
	"lance": { "name": "LANCE", "weight": 0.5, "color": "#c9ecff", "add": { "pierce": 3 },
		"desc": "Arrows punch clean through three bodies and keep going." },
	"powder": { "name": "POWDER KEG", "weight": 0.5, "color": "#ff5a2a", "excl": "head", "set": { "explosive": true },
		"desc": "Arrows stick, hiss for a moment, then blow everything near them apart." },
	"livewire": { "name": "LIVEWIRE", "color": "#6fb8ff", "excl": "element", "set": { "shock": true },
		"desc": "Hits arc lightning through up to four more zombies and lock them up." },
	"ember": { "name": "EMBER", "color": "#ff8a1a", "excl": "element", "set": { "burn": true },
		"desc": "Sets zombies ablaze. Burning ones light up whoever they touch." },
	"rime": { "name": "RIME", "color": "#9ff0ff", "excl": "element", "set": { "chill": true },
		"desc": "Chills and slows. Three hits freeze solid; frozen ones shatter." },
	"acid": { "name": "ACID", "color": "#9dff3a", "excl": "element", "set": { "acid": true },
		"desc": "Hits corrode: armour melts away, and now and then a zombie melts where it stands." },
	"rift": { "name": "RIFT", "color": "#dc1430",
		 "excl": "head", "weight": 0.2, "set": { "beam": true },
		"desc": "Arrows become beams of light: dead straight, near instant, they hit like a hammer and cost no arrows." },
	"homing": { "name": "HOMING", "weight": 0.5, "color": "#ff5fd2", "set": { "homing": true },
		"desc": "Arrows bend in flight toward the nearest zombie ahead. Beams find their mark." },
	"ricochet": { "name": "RICOCHET", "weight": 0.5, "color": "#3dffc4", "set": { "ricochet": 2 },
		"desc": "Arrows that stop in a zombie spring off into the next one near. Twice." },
	"reaper": { "name": "REAPER", "weight": 0.2, "color": "#e0204a", "set": { "reaper": true },
		"desc": "Every kill gives back an arrow (or a cell, with RIFT)." },
	"trinity": { "name": "TRINITY", "weight": 0.5, "color": "#fff1c4", "excl": "volley", "set": { "converge": true },
		"desc": "Three lesser arrows fly wide and meet on the mark, half damage each. Costs one.",
		"plus": { "set": { "converge_n": 5 } }, "plus_desc": "Five lesser arrows fly wide and meet on the mark. Still costs one." },
	"overload": { "name": "OVERLOAD", "weight": 0.3, "color": "#fff36a", "set": { "overload": true },
		"desc": "Every fifth shot is overloaded: twice as fast, twice the damage." },
	"deadeye": { "name": "DEADEYE", "weight": 0.3, "color": "#ff6a3a", "set": { "deadeye": true },
		"desc": "The further an arrow flies before it hits, the harder it hits. Up to two and a half times." },
	"trailblazer": { "name": "TRAILBLAZER", "weight": 0.3, "color": "#ffa64a", "needs": "element", "set": { "trail": true },
		"desc": "Some arrows leave a trail of the bow's element along the ground. It hurts whatever walks through it." },
	"shrapnel": { "name": "SPLINTER", "weight": 0.3, "color": "#d8d0c0", "set": { "shrapnel": true },
		"desc": "Where an arrow stops, shards burst on through behind it: through zombies, through walls." },
	"void": { "name": "VOID", "color": "#a46aff", "excl": "element", "set": { "void": true },
		"desc": "Hits mark zombies with unstable energy that bursts when they die. Sometimes it collapses into a black hole." },
	"barrage": { "name": "BARRAGE", "weight": 0.2, "color": "#ff4a6a", "set": { "barrage": 3 },
		"desc": "Slow to draw, but each release looses a volley of three arrows in a rush. Costs one.",
		"plus": { "set": { "barrage": 5 } }, "plus_desc": "A volley of five arrows in a rush. Still costs one." },
	"graviton": { "name": "GRAVITON", "color": "#8f7dff", "weight": 0.2, "not": ["rift", "homing", "powder"],
		"set": { "wave": true },
		"desc": "No arrows: each release is a wave of gravity through every zombie in its path. Runs on a battery." },
}
const GAMBLER_MAX := 5
const OVERLOAD_EVERY := 5
const DEADEYE_FROM := 4.0
const DEADEYE_TO := 24.0
const DEADEYE_MAX := 2.5
const TRAIL_CHANCE := 0.35
const BARRAGE_CD := 1.7
const BARRAGE_CD_RANK := 0.05
const BARRAGE_GAP := 0.2
const RICOCHET_R := 9.0
const HOMING_R := 10.0
const HOMING_CONE := 0.3
const HOMING_TURN := 3.0
const CONVERGE_DMG := 0.5
const BEAM_SPEED := 3.2
const WAVE_DMG := 0.3
const BEAM_POWER := 0.3
const BEAM_SPREAD := 0.15
const CELLS := 10
const CELL_T := 1.0


static func create() -> Dictionary:
	return {
		"dmg": 45.0,
		"head": 2.6,
		"speed": 58.0,
		"power": 0.55,
		"cooldown": 0.9,
		"aimTime": 1.0,
		"hipSpread": 0.07,
		"hipRange": 11.0,
		"aimRange": 20.0,
		"hipDraw": 0.72,
		"aimSlow": 0.7,
		"quiver": 50,
		"pickup": 1.7,
		"shots": 1,
		"pierce": 0,
		"shred": 1.0,
		"bypass": 0.0,
		"explosive": false,
		"shock": false,
		"burn": false,
		"chill": false,
		"beam": false,
		"acid": false,
		"homing": false,
		"ricochet": 0,
		"reaper": false,
		"converge": false,
		"converge_n": 3,
		"overload": false,
		"deadeye": false,
		"trail": false,
		"shrapnel": false,
		"void": false,
		"barrage": 0,
		"wave": false,
		"gambler": false,
		"element_plus": false,
		"perks": [],
		"ranks": {},
	}


static func rebuild(b: Dictionary) -> void:
	var fresh := create()
	fresh.ranks = b.get("ranks", {})
	fresh.perks = b.get("perks", [])
	for key: String in fresh.ranks:
		for i in int(fresh.ranks[key]):
			_apply(fresh, STATS[key].ranks[i])
	for id: String in fresh.perks:
		_apply(fresh, PERKS[id])
	for id: String in PERKS:
		if PERKS[id].has("plus") and (fresh.perks as Array).count(id) >= 2:
			_apply(fresh, PERKS[id].plus)
	if bool(fresh.barrage):
		fresh.cooldown = BARRAGE_CD * (1.0 - BARRAGE_CD_RANK * int(fresh.ranks.get("speed", 0)))
	fresh.dmg = float(fresh.dmg) * pow(PERK_DMG, fresh.perks.size())
	var el := element_of(fresh)
	fresh.element_plus = el != "" and (fresh.perks as Array).count(el) >= 2
	b.merge(fresh, true)


static func _apply(b: Dictionary, mod: Dictionary) -> void:
	var s: Dictionary = mod.get("set", {})
	for k: String in s:
		b[k] = s[k]
	var add: Dictionary = mod.get("add", {})
	for k: String in add:
		b[k] = b[k] + add[k]
	var lo: Dictionary = mod.get("min", {})
	for k: String in lo:
		b[k] = maxi(int(b[k]), int(lo[k]))


static func rank_of(b: Dictionary, key: String) -> int:
	return int(b.get("ranks", {}).get(key, 0))


static func level(b: Dictionary) -> int:
	var n := 0
	for key: String in b.get("ranks", {}):
		n += int(b.ranks[key])
	return n


static func cost(b: Dictionary) -> int:
	return 0 if level(b) >= MAX_LEVEL else COST_FIRST + COST_STEP * level(b)


static func next_rank(b: Dictionary, key: String) -> Dictionary:
	var ranks: Array = STATS[key].ranks
	var n := rank_of(b, key)
	return ranks[n] if n < ranks.size() else {}


static func buy(b: Dictionary, key: String) -> Dictionary:
	var r := next_rank(b, key)
	if r.is_empty():
		return {}
	if not b.has("ranks"):
		b.ranks = {}
	b.ranks[key] = rank_of(b, key) + 1
	rebuild(b)
	return r


static func rank_desc(b: Dictionary, key: String) -> String:
	var r := next_rank(b, key)
	if r.is_empty():
		return "Maxed"
	var s: Dictionary = r.set
	var d := ""
	match key:
		"damage":
			d = "%d -> %d" % [roundi(float(b.dmg)), roundi(float(s.dmg))]
		"velocity":
			d = "%d -> %d m/s" % [roundi(float(b.speed)), roundi(float(s.speed))]
			d += ", armour x%.1f -> x%.1f, past it %d%% -> %d%%" % [float(b.get("shred", 1.0)), float(s.shred),
				roundi(float(b.get("bypass", 0.0)) * 100.0), roundi(float(s.bypass) * 100.0)]
		"accuracy":
			d = "spread %.1f -> %.1f deg, headshots x%.1f -> x%.1f" % [rad_to_deg(float(b.hipSpread)),
				rad_to_deg(float(s.hipSpread)), float(b.head), float(s.head)]
		"quiver":
			d = "%d -> %d arrows" % [int(b.quiver), int(s.quiver)]
		"speed":
			d = "%.2f -> %.2f s a shot" % [float(b.cooldown), float(s.cooldown)]
	return d + (", " + String(r.note) if r.has("note") else "")


static func has_perk(b: Dictionary, id: String) -> bool:
	return (b.get("perks", []) as Array).has(id)


static func conflicts(b: Dictionary, id: String) -> Array:
	var ex: String = PERKS[id].get("excl", "")
	var out: Array = []
	for p: String in b.get("perks", []):
		if p == id:
			continue
		if ex != "" and PERKS[p].get("excl", "") == ex or p in PERKS[id].get("not", []) or id in PERKS[p].get("not", []):
			out.append(p)
	return out


static func conflict_with(b: Dictionary, id: String) -> String:
	var c := conflicts(b, id)
	return c[0] if not c.is_empty() else ""


static func on_cells(b: Dictionary) -> String:
	if bool(b.get("beam", false)):
		return "rift"
	if bool(b.get("wave", false)):
		return "graviton"
	return ""


static func grant_perk(b: Dictionary, id: String) -> String:
	if can_upgrade(b, id):
		b.perks = (b.get("perks", []) as Array) + [id]
		rebuild(b)
		return ""
	var all := conflicts(b, id)
	var gone: String = all[0] if not all.is_empty() else ""
	var keep: Array = (b.get("perks", []) as Array).filter(func(p: String) -> bool: return not (p in all) and p != id)
	keep.append(id)
	b.perks = keep
	rebuild(b)
	return gone


static func can_upgrade(b: Dictionary, id: String) -> bool:
	return (PERKS[id].get("excl", "") == "element" or PERKS[id].has("plus")) and (b.get("perks", []) as Array).count(id) == 1


static func needs_met(b: Dictionary, id: String) -> bool:
	match String(PERKS[id].get("needs", "")):
		"element":
			return element_of(b) != ""
	return true


static func drop_perk(b: Dictionary, id: String) -> void:
	b.perks = (b.get("perks", []) as Array).filter(func(p: String) -> bool: return p != id)
	rebuild(b)


static func elements() -> Array:
	return PERKS.keys().filter(func(id: String) -> bool: return PERKS[id].get("excl", "") == "element")


static func element_of(b: Dictionary) -> String:
	for id: String in b.get("perks", []):
		if PERKS[id].get("excl", "") == "element":
			return id
	return ""


static func perk_colors(b: Dictionary) -> Array:
	return (b.get("perks", []) as Array).map(func(id: String) -> String: return PERKS[id].color)
