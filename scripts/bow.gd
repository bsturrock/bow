class_name Bow
extends RefCounted
## The bow (web upgrades.js and perks.js): base stats, the tool bench's stat lines bought tier by tier,
## and perks. It is always rebuilt from scratch (base, then bench tiers, then perks) so everything
## stacks predictably, and rebuilt in place, so whoever holds the Dictionary sees the change.

## The workbench in the smithy (user, 2026-12-02): each upgrade buys one rank of one stat, six ranks each,
## so a bow is level 0 to 30 (MAX_LEVEL); each rank sets its stats outright. The price goes by the bow's
## level, not the stat (COST_FIRST, then COST_STEP more each time), so every route to 30 costs the same
## and the choice is the order. Steady growth: the perks (powers) are the big spikes (user).
##   Damage: 45 -> 65, 90, 120, 160, 210, 280 (x6.2), front-loaded (user, 2026-12-02: "bow upgrades are too
##   weak", "up to wave 10 we shouldn't need to like 4 shot zombies, especially with damage upgrades"; it was
##   x1.35 a rank from 60). Against Horde.wave_hp (easy to wave 10: 60 to 114): one rank kills in two torso
##   shots to wave 10, three ranks in one; maxed, two to the torso at wave 20, one to a limb at wave 3. +15 a
##   rank (45 -> 135) was too flat once (user).
##   Velocity: speed and impact together; impact passes limb-severing (0.8) at rank 5, pinning (0.85) at 6.
##   Accuracy and shoot speed: each rank cuts by about the same share (about 13% off the reload, 17% off
##   the spread), easing toward a floor instead of running away; stronger since 2026-12-02 (user: too weak;
##   and with aiming no longer settling the shot, the spread is all there is).
##   Quiver: +10 arrows a rank, 50 -> 110, and a wider pickup.
const NAME := "Longbow"         # what the workbench calls it (user)
const MAX_RANK := 6
const MAX_LEVEL := 30
const COST_FIRST := 500         # user: "500 to start", and more each time
const COST_STEP := 250
const STATS := {
	"damage": { "name": "Damage", "ranks": [
		{ "set": { "dmg": 65.0 } }, { "set": { "dmg": 90.0 } }, { "set": { "dmg": 120.0 } },
		{ "set": { "dmg": 160.0 } }, { "set": { "dmg": 210.0 } }, { "set": { "dmg": 280.0 } },
	] },
	"velocity": { "name": "Velocity", "ranks": [
		{ "set": { "speed": 66.0, "power": 0.61 } }, { "set": { "speed": 74.0, "power": 0.67 } },
		{ "set": { "speed": 82.0, "power": 0.73 } }, { "set": { "speed": 90.0, "power": 0.79 } },
		{ "set": { "speed": 100.0, "power": 0.85 }, "note": "takes limbs" },
		{ "set": { "speed": 110.0, "power": 0.9 }, "note": "pins bodies" },
	] },
	"accuracy": { "name": "Accuracy", "ranks": [
		{ "set": { "hipSpread": 0.058, "aimSpread": 0.0114, "aimTime": 0.89 } },
		{ "set": { "hipSpread": 0.048, "aimSpread": 0.0092, "aimTime": 0.79 } },
		{ "set": { "hipSpread": 0.04, "aimSpread": 0.0075, "aimTime": 0.71 } },
		{ "set": { "hipSpread": 0.033, "aimSpread": 0.0061, "aimTime": 0.63 } },
		{ "set": { "hipSpread": 0.027, "aimSpread": 0.0049, "aimTime": 0.56 } },
		{ "set": { "hipSpread": 0.022, "aimSpread": 0.004, "aimTime": 0.5 } },
	] },
	"quiver": { "name": "Quiver", "ranks": [
		{ "set": { "quiver": 60, "pickup": 1.9 } }, { "set": { "quiver": 70, "pickup": 2.1 } },
		{ "set": { "quiver": 80, "pickup": 2.35 } }, { "set": { "quiver": 90, "pickup": 2.6 } },
		{ "set": { "quiver": 100, "pickup": 2.9 } }, { "set": { "quiver": 110, "pickup": 3.2 } },
	] },
	"speed": { "name": "Shoot speed", "ranks": [
		{ "set": { "cooldown": 0.78 } }, { "set": { "cooldown": 0.68 } }, { "set": { "cooldown": 0.6 } },
		{ "set": { "cooldown": 0.53 } }, { "set": { "cooldown": 0.47 } }, { "set": { "cooldown": 0.42 } },
	] },
}

## Perks (web PERKS, granted by the Odditron there; the debug panel here). Stat perks change the bow;
## effect perks set a flag the arrows carry and Effects acts on. Perks sharing an `excl` group
## replace each other.
const PERKS := {
	"splinter": { "name": "SPLINTERSHOT", "color": "#ffd36b", "min": { "shots": 3 },
		"desc": "Every release looses a fan of three arrows. Costs one." },
	"lance": { "name": "LANCE", "color": "#c9ecff", "add": { "pierce": 3 },
		"desc": "Arrows punch clean through three bodies and keep going." },
	"powder": { "name": "POWDER KEG", "color": "#ff5a2a", "set": { "explosive": true },
		"desc": "Arrows stick, hiss for a moment, then blow everything near them apart." },
	"livewire": { "name": "LIVEWIRE", "color": "#6fb8ff", "set": { "shock": true },
		"desc": "Hits arc lightning through up to four more zombies and lock them up." },
	"ember": { "name": "EMBER", "color": "#ff8a1a", "excl": "element", "set": { "burn": true },
		"desc": "Sets zombies ablaze. Burning ones light up whoever they touch." },
	"rime": { "name": "RIME", "color": "#9ff0ff", "excl": "element", "set": { "chill": true },
		"desc": "Chills and slows. Three hits freeze solid; frozen ones shatter." },
}


static func create() -> Dictionary:
	return {
		"dmg": 45.0,        # damage per body hit (head x2.6, limbs x0.55)
		"speed": 58.0,      # arrow launch speed, m/s
		"power": 0.55,      # impact 0-1: knockback and gore (head pops >0.5, limb sever >0.8, pinning >0.85)
		"cooldown": 0.9,    # seconds between shots
		"aimTime": 1.0,     # seconds to settle into a full aim
		"hipSpread": 0.07,  # max cone half-angle (rad) from the hip
		"aimSpread": 0.014, # ...and fully aimed
		"hipRange": 11.0,   # m before an arrow runs out of steam and dives
		"aimRange": 20.0,
		"hipDraw": 0.72,    # fraction of launch speed from a hip shot
		"aimSlow": 0.85,    # move speed multiplier while aiming (0.5 before right-click aim was the default: user)
		"quiver": 50,       # arrows carried (web 20; the user wants 50: 30 ran out too fast)
		"pickup": 1.7,      # walk-over pickup radius, m
		"shots": 1,         # arrows per release
		"pierce": 0,        # extra bodies an arrow passes through
		# perk effects (set by PERKS)
		"explosive": false, # arrows lodge and burst after a short fuse
		"shock": false,     # hits arc lightning on
		"burn": false,      # hits set zombies alight
		"chill": false,     # hits chill, three freeze
		"perks": [],        # perk ids, in the order they were granted
		"ranks": {},        # workbench stat -> ranks bought
	}


## Base, workbench ranks, perks: in place, so the player's Dictionary is the rebuilt bow.
static func rebuild(b: Dictionary) -> void:
	var fresh := create()
	fresh.ranks = b.get("ranks", {})
	fresh.perks = b.get("perks", [])
	for key: String in fresh.ranks:
		for i in int(fresh.ranks[key]):
			_apply(fresh, STATS[key].ranks[i])
	for id: String in fresh.perks:
		_apply(fresh, PERKS[id])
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


## The bow's level: every rank it has, 0 to MAX_LEVEL.
static func level(b: Dictionary) -> int:
	var n := 0
	for key: String in b.get("ranks", {}):
		n += int(b.ranks[key])
	return n


## What the next upgrade costs, whichever stat it's on; 0 once the bow is maxed.
static func cost(b: Dictionary) -> int:
	return 0 if level(b) >= MAX_LEVEL else COST_FIRST + COST_STEP * level(b)


## The next rank of a stat, {} once it's maxed.
static func next_rank(b: Dictionary, key: String) -> Dictionary:
	var ranks: Array = STATS[key].ranks
	var n := rank_of(b, key)
	return ranks[n] if n < ranks.size() else {}


## Buy the next rank of a stat (no points here: the caller charges). Returns the rank, {} if maxed.
static func buy(b: Dictionary, key: String) -> Dictionary:
	var r := next_rank(b, key)
	if r.is_empty():
		return {}
	if not b.has("ranks"):
		b.ranks = {}
	b.ranks[key] = rank_of(b, key) + 1
	rebuild(b)
	return r


## What the next rank of a stat does, from the bow as it is: "60 -> 75", "Maxed".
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
			d = "%d -> %d m/s" % [roundi(float(b.speed)), roundi(float(s.speed))]   # impact rises with it (user: "implied")
		"accuracy":
			d = "spread %.1f -> %.1f deg" % [rad_to_deg(float(b.hipSpread)), rad_to_deg(float(s.hipSpread))]
		"quiver":
			d = "%d -> %d arrows" % [int(b.quiver), int(s.quiver)]
		"speed":
			d = "%.2f -> %.2f s a shot" % [float(b.cooldown), float(s.cooldown)]
	return d + (", " + String(r.note) if r.has("note") else "")


static func has_perk(b: Dictionary, id: String) -> bool:
	return (b.get("perks", []) as Array).has(id)


## The perk a new one would replace (same `excl` group), "" if none.
static func conflict_with(b: Dictionary, id: String) -> String:
	var ex: String = PERKS[id].get("excl", "")
	if ex == "":
		return ""
	for p: String in b.get("perks", []):
		if p != id and PERKS[p].get("excl", "") == ex:
			return p
	return ""


## Add a perk, replacing one it excludes. Returns the replaced id ("" if none).
static func grant_perk(b: Dictionary, id: String) -> String:
	var gone := conflict_with(b, id)
	var keep: Array = (b.get("perks", []) as Array).filter(func(p: String) -> bool: return p != gone and p != id)
	keep.append(id)
	b.perks = keep
	rebuild(b)
	return gone


static func drop_perk(b: Dictionary, id: String) -> void:
	b.perks = (b.get("perks", []) as Array).filter(func(p: String) -> bool: return p != id)
	rebuild(b)


static func perk_colors(b: Dictionary) -> Array:
	return (b.get("perks", []) as Array).map(func(id: String) -> String: return PERKS[id].color)
