class_name Bow
extends RefCounted
## The bow (web upgrades.js and perks.js): base stats, the tool bench's stat lines bought tier by tier,
## and perks. It is always rebuilt from scratch (base, then bench tiers, then perks) so everything
## stacks predictably, and rebuilt in place, so whoever holds the Dictionary sees the change.

## The tool bench: each tier sets its stats outright, in order (web LINES).
const LINES := {
	"broadheads": { "name": "Broadheads", "stat": "Damage", "tiers": [
		{ "cost": 750, "set": { "dmg": 60.0 } },
		{ "cost": 1750, "set": { "dmg": 80.0 } },
		{ "cost": 3500, "set": { "dmg": 110.0 } },
		{ "cost": 6000, "set": { "dmg": 150.0 } },
	] },
	"drawweight": { "name": "Heavy Limbs", "stat": "Arrow velocity", "tiers": [
		{ "cost": 1000, "set": { "speed": 72.0, "power": 0.66 }, "desc": "Faster arrows, harder hits" },
		{ "cost": 2250, "set": { "speed": 88.0, "power": 0.8 }, "desc": "Faster still; arrows start taking limbs" },
		{ "cost": 4500, "set": { "speed": 110.0, "power": 0.9 }, "desc": "Near-flat flight; arrows pin bodies" },
	] },
	"quickdraw": { "name": "Quick Draw", "stat": "Reload", "tiers": [
		{ "cost": 1000, "set": { "cooldown": 0.72 } },
		{ "cost": 2250, "set": { "cooldown": 0.58 } },
		{ "cost": 4500, "set": { "cooldown": 0.44 } },
	] },
	"steady": { "name": "Steady Hands", "stat": "Accuracy", "tiers": [
		{ "cost": 1000, "set": { "hipSpread": 0.055, "aimSpread": 0.01, "aimTime": 0.8 }, "desc": "Tighter spread, aim settles in 0.8s" },
		{ "cost": 2250, "set": { "hipSpread": 0.043, "aimSpread": 0.007, "aimTime": 0.65 }, "desc": "Tighter again, aim in 0.65s" },
		{ "cost": 4500, "set": { "hipSpread": 0.032, "aimSpread": 0.004, "aimTime": 0.5 }, "desc": "Dead steady, aim in 0.5s" },
	] },
	# the web's 20 -> 30 -> 45, from our 50 (the user's quiver): half as much again, then about that again
	"quiver": { "name": "Deep Quiver", "stat": "Capacity", "tiers": [
		{ "cost": 1000, "set": { "quiver": 75, "pickup": 2.4 } },
		{ "cost": 2500, "set": { "quiver": 110, "pickup": 3.2 } },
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
		"aimSlow": 0.5,     # move speed multiplier while aiming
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
		"tiers": {},        # bench line -> tiers bought
	}


## Base, bench tiers, perks: in place, so the player's Dictionary is the rebuilt bow.
static func rebuild(b: Dictionary) -> void:
	var fresh := create()
	fresh.tiers = b.get("tiers", {})
	fresh.perks = b.get("perks", [])
	for key: String in fresh.tiers:
		for i in int(fresh.tiers[key]):
			_apply(fresh, LINES[key].tiers[i])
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


static func tier_of(b: Dictionary, key: String) -> int:
	return int(b.get("tiers", {}).get(key, 0))


## The next tier of a bench line, {} once it's maxed.
static func next_tier(b: Dictionary, key: String) -> Dictionary:
	var tiers: Array = LINES[key].tiers
	var n := tier_of(b, key)
	return tiers[n] if n < tiers.size() else {}


## Buy the next tier of a line (no points here: the caller charges). Returns the tier, {} if maxed.
static func buy(b: Dictionary, key: String) -> Dictionary:
	var t := next_tier(b, key)
	if t.is_empty():
		return {}
	if not b.has("tiers"):
		b.tiers = {}
	b.tiers[key] = tier_of(b, key) + 1
	rebuild(b)
	return t


## What the next tier of a line does, worked out from the bow (web tierDesc).
static func tier_desc(b: Dictionary, key: String) -> String:
	var t := next_tier(b, key)
	if t.is_empty():
		return "Maxed out"
	if t.has("desc"):
		return t.desc
	var s: Dictionary = t.set
	match key:
		"broadheads":
			return "Damage %d -> %d" % [roundi(float(b.dmg)), roundi(float(s.dmg))]
		"quickdraw":
			return "Nock time %ss -> %ss" % [str(snappedf(float(b.cooldown), 0.01)), str(s.cooldown)]
		"quiver":
			return "Carry %d arrows, wider pickup" % int(s.quiver)
	return ""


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
