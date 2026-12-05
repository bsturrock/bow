class_name Bow
extends RefCounted
## The bow (web upgrades.js and perks.js): base stats, the tool bench's stat lines bought tier by tier,
## and perks. It is always rebuilt from scratch (base, then bench tiers, then perks) so everything
## stacks predictably, and rebuilt in place, so whoever holds the Dictionary sees the change.

## The workbench in the smithy: each upgrade buys one rank of one stat, six ranks each, so a bow is level 0
## to 30 (MAX_LEVEL); each rank sets its stats outright. The price goes by the bow's level, not the stat
## (COST_FIRST, then COST_STEP more each time), so every route to 30 costs the same and the choice is the
## order. Steady growth: the perks (powers) are the big spikes. Every line is meant to matter: each rank a
## step you feel, each line its own way of killing faster.
##   Damage: 45 -> 70, 100, 140, 190, 260, 350 (x7.8), about +40% a rank. Against Horde.wave_hp (easy to wave
##   10: 60 to 114): one rank kills in two torso shots to wave 10, two in one to wave 7, three in one to 10;
##   maxed, one to the torso at wave 15 and two at wave 20.
##   Velocity: speed and impact together, and arrows punch through bodies: one more at ranks 2, 4 and 6 (a
##   line of them, one arrow); impact passes limb-severing (0.8) at rank 5, pinning (0.85) at 6.
##   Accuracy: the spread (17% off a rank, all there is now aiming doesn't settle it) and headshots hit
##   harder, x2.6 -> x4.6 (a maxed damage bow's headshot one-shots to wave 30).
##   Shoot speed: 0.9 s a shot -> 0.32 (x2.8 the shots).
##   Quiver: 50 -> 175 arrows and a wider pickup.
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
	# (user, 2026-12-05: no piercing: the anti-armour stat, and the arrows fly faster) `shred`: x what an arrow takes
	# off armour; `bypass`: the chance it finds a gap and goes into the body under as if there were none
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

## Each power, whichever it is, multiplies the bow's damage by the same: x1.3 for one, x1.69 two, x2.2
## three.
const PERK_DMG := 1.3

## The elements, EMBER, RIME, LIVEWIRE and ACID (`excl: "element"`), are one to a bow: the bow's one colour
## and what its hits do; the rest go with any of them. Perks (web PERKS, granted by the Odditron there; the
## debug panel here). Stat perks change the bow; effect perks set a flag the arrows carry and Effects acts
## on. Perks sharing an `excl` group replace each other.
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
	# ACID: eats armour off, and now and then melts a zombie where it stands (Effects).
	"acid": { "name": "ACID", "color": "#9dff3a", "excl": "element", "set": { "acid": true },
		"desc": "Hits corrode: armour melts away, and now and then a zombie melts where it stands." },
	# RIFT: arrows become beams of light: no arc, really fast, high impact, high accuracy. Player._fire makes
	# the shot a beam (BEAM_*), Arrows flies it straight and leaves nothing. `weight`: a power's share of the
	# Odditron's roll (the elements 1, the middling powers 0.5, REAPER, RIFT and GRAVITON 0.2). Not with
	# POWDER KEG: one or the other ("head").
	"rift": { "name": "RIFT", "color": "#dc1430",
		 "excl": "head", "weight": 0.2, "set": { "beam": true },
		"desc": "Arrows become beams of light: dead straight, near instant, they hit like a hammer and cost no arrows." },
	# The powers to go with the elements. HOMING: arrows bend toward the nearest zombie ahead (Arrows.update,
	# `seek`); beams don't bend, they're drawn to it at the release (Game._aim_arrow).
	"homing": { "name": "HOMING", "weight": 0.5, "color": "#ff5fd2", "set": { "homing": true },
		"desc": "Arrows bend in flight toward the nearest zombie ahead. Beams find their mark." },
	# RICOCHET: an arrow that would stop in a zombie (or glance off its armour) springs off to the next one
	# near, RICOCHETS times.
	"ricochet": { "name": "RICOCHET", "weight": 0.5, "color": "#3dffc4", "set": { "ricochet": 2 },
		"desc": "Arrows that stop in a zombie spring off into the next one near. Twice." },
	# REAPER: every kill gives back an arrow, or a cell of RIFT's battery (Game._reap).
	"reaper": { "name": "REAPER", "weight": 0.2, "color": "#e0204a", "set": { "reaper": true },
		"desc": "Every kill gives back an arrow (or a cell, with RIFT)." },
	# TRINITY: one or the other with SPLINTERSHOT ("volley"). Arrows.volley flies them on curves to the mark;
	# beams fly straight from apart.
	"trinity": { "name": "TRINITY", "weight": 0.5, "color": "#fff1c4", "excl": "volley", "set": { "converge": true },
		"desc": "Three lesser arrows fly wide and meet on the mark, half damage each. Costs one.",
		"plus": { "set": { "converge_n": 5 } }, "plus_desc": "Five lesser arrows fly wide and meet on the mark. Still costs one." },
	# The rarer powers (`weight` 0.3: between the middling 0.5 and REAPER's 0.2).
	# OVERLOAD: every OVERLOAD_EVERY-th release is charged: twice as fast, twice the damage (Player._fire).
	"overload": { "name": "OVERLOAD", "weight": 0.3, "color": "#fff36a", "set": { "overload": true },
		"desc": "Every fifth shot is overloaded: twice as fast, twice the damage." },
	# DEADEYE: the further an arrow has flown when it hits, the harder (Combat.arrow_hit: DEADEYE_*).
	"deadeye": { "name": "DEADEYE", "weight": 0.3, "color": "#ff6a3a", "set": { "deadeye": true },
		"desc": "The further an arrow flies before it hits, the harder it hits. Up to two and a half times." },
	# TRAILBLAZER: only with an element (`needs`). Now and then an arrow leaves its element along the ground under
	# its flight: patches that burn (freeze, shock, eat, mark) what walks through them (Effects.patch).
	"trailblazer": { "name": "TRAILBLAZER", "weight": 0.3, "color": "#ffa64a", "needs": "element", "set": { "trail": true },
		"desc": "Some arrows leave a trail of the bow's element along the ground. It hurts whatever walks through it." },
	# SPLINTER: where an arrow stops, shards of it fly on the way it was going, through bodies and walls alike
	# (Effects.shrapnel). Not SPLINTERSHOT.
	"shrapnel": { "name": "SPLINTER", "weight": 0.3, "color": "#d8d0c0", "set": { "shrapnel": true },
		"desc": "Where an arrow stops, shards burst on through behind it: through zombies, through walls." },
	# VOID: an element. Hits mark zombies with unstable energy that goes off when they die (a blast that can set
	# off other marked ones); the major: it collapses into a black hole that drags the zombies round it in.
	"void": { "name": "VOID", "color": "#a46aff", "excl": "element", "set": { "void": true },
		"desc": "Hits mark zombies with unstable energy that bursts when they die. Sometimes it collapses into a black hole." },
	# BARRAGE: a set, slow rate of fire (BARRAGE_CD), but each release costs one arrow and looses a volley of three
	# in quick succession (quicker with Shoot speed: BARRAGE_GAP). BARRAGE + : five.
	"barrage": { "name": "BARRAGE", "weight": 0.2, "color": "#ff4a6a", "set": { "barrage": 3 },
		"desc": "Slow to draw, but each release looses a volley of three arrows in a rush. Costs one.",
		"plus": { "set": { "barrage": 5 } }, "plus_desc": "A volley of five arrows in a rush. Still costs one." },
	# GRAVITON. Player._fire makes the shot a wave, GravWaves flies it. Runs on the battery as RIFT does (no
	# arrows to spend). `not`: the perks it won't go with, either way round. Rare, as RIFT is: it changes the
	# whole bow.
	"graviton": { "name": "GRAVITON", "color": "#8f7dff", "weight": 0.2, "not": ["rift", "homing", "powder"],
		"set": { "wave": true },
		"desc": "No arrows: each release is a wave of gravity through every zombie in its path. Runs on a battery." },
}
const GAMBLER_MAX := 5
const OVERLOAD_EVERY := 5
const DEADEYE_FROM := 4.0       # m: no more than the bow's damage nearer than this,
const DEADEYE_TO := 24.0        # m: the most (DEADEYE_MAX) from this on
const DEADEYE_MAX := 2.5
const TRAIL_CHANCE := 0.35      # TRAILBLAZER: of an arrow leaving its trail
const BARRAGE_CD := 1.7         # s between BARRAGE's volleys with no Shoot speed
const BARRAGE_CD_RANK := 0.05   # each Shoot speed rank takes this much off it (x0.7: 1.19 s at the top rank)
const BARRAGE_GAP := 0.2        # x the bow's cooldown between a volley's arrows (0.9 s: 0.18; maxed: 0.064)
const RICOCHET_R := 9.0         # m: how far off an arrow finds the next zombie
const HOMING_R := 10.0          # m ahead it looks
const HOMING_CONE := 0.3        # rad either side of its flight
const HOMING_TURN := 3.0        # rad/s it can bend (a nudge, not a guided missile)
const CONVERGE_DMG := 0.5       # x the bow's damage, each of TRINITY's three
const BEAM_SPEED := 3.2         # x the bow's launch speed, whatever the draw
const WAVE_DMG := 0.3           # GRAVITON: x the bow's damage to each zombie its wave passes through, armour or not (low: it hits a whole line)
const BEAM_POWER := 0.3         # + impact (at least 0.84: limbs come off), up to 1
const BEAM_SPREAD := 0.15       # x the spread
## RIFT runs on a battery, not arrows: CELLS beams full, one back every CELL_T s. At the bare bow's 0.9 s a
## shot it all but keeps up; a fast bow (Shoot speed) or a held trigger drains it.
const CELLS := 10
const CELL_T := 1.0


static func create() -> Dictionary:
	return {
		"dmg": 45.0,        # damage per body hit (limbs x0.55)
		"head": 2.6,        # a headshot's damage, x dmg (Accuracy raises it)
		"speed": 58.0,      # arrow launch speed, m/s
		"power": 0.55,      # impact 0-1: knockback and gore (head pops >0.5, limb sever >0.8, pinning >0.85)
		"cooldown": 0.9,    # seconds between shots
		"aimTime": 1.0,     # seconds to settle into a full aim
		"hipSpread": 0.07,  # max cone half-angle (rad) from the hip
		"hipRange": 11.0,   # m before an arrow runs out of steam and dives
		"aimRange": 20.0,
		"hipDraw": 0.72,    # fraction of launch speed from a hip shot
		"aimSlow": 0.7,     # move speed multiplier while aiming
		"quiver": 50,       # arrows carried
		"pickup": 1.7,      # walk-over pickup radius, m
		"shots": 1,         # arrows per release
		"pierce": 0,        # extra bodies an arrow passes through (LANCE)
		"shred": 1.0,       # x what an arrow takes off armour (Velocity)
		"bypass": 0.0,      # the chance an arrow finds a gap in armour and goes in as if it weren't there (Velocity)
		"explosive": false, # arrows lodge and burst after a short fuse
		"shock": false,     # hits arc lightning on
		"burn": false,      # hits set zombies alight
		"chill": false,     # hits chill, three freeze
		"beam": false,      # arrows are beams of light (RIFT)
		"acid": false,      # hits corrode (ACID)
		"homing": false,    # arrows bend to zombies (HOMING)
		"ricochet": 0,      # zombies an arrow springs on to (RICOCHET)
		"reaper": false,    # kills give an arrow back (REAPER)
		"converge": false,  # three lesser arrows meet on the mark (TRINITY)
		"converge_n": 3,    # how many (TRINITY + : five)
		"overload": false,  # every fifth release charged (OVERLOAD)
		"deadeye": false,   # more damage the further it flies (DEADEYE)
		"trail": false,     # arrows may trail their element (TRAILBLAZER)
		"shrapnel": false,  # shards on through where it stops (SPLINTER)
		"void": false,      # hits mark zombies to burst when they die (VOID)
		"barrage": 0,       # arrows a release (BARRAGE 3, + 5), 0: none
		"wave": false,      # gravity waves, not arrows (GRAVITON)
		"gambler": false,   # headshot kills in a row multiply their points (THE GAMBLER)
		"element_plus": false,   # its element bought twice: better odds (Effects.MAJOR_PLUS)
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
	for id: String in PERKS:   # held twice: its + (SPLINTERSHOT +, TRINITY +, BARRAGE +)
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
			d = "%d -> %d m/s" % [roundi(float(b.speed)), roundi(float(s.speed))]   # impact rises with it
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


## The perks a new one would replace (same `excl` group, or either's `not` names the other).
static func conflicts(b: Dictionary, id: String) -> Array:
	var ex: String = PERKS[id].get("excl", "")
	var out: Array = []
	for p: String in b.get("perks", []):
		if p == id:
			continue
		if ex != "" and PERKS[p].get("excl", "") == ex or p in PERKS[id].get("not", []) or id in PERKS[p].get("not", []):
			out.append(p)
	return out


## The first perk a new one would replace, "" if none.
static func conflict_with(b: Dictionary, id: String) -> String:
	var c := conflicts(b, id)
	return c[0] if not c.is_empty() else ""


## The bow runs on the battery (RIFT's beams, GRAVITON's waves): which of them ("" if it shoots arrows).
static func on_cells(b: Dictionary) -> String:
	if bool(b.get("beam", false)):
		return "rift"
	if bool(b.get("wave", false)):
		return "graviton"
	return ""


## Add a perk, replacing any it excludes. Returns the (first) replaced id ("" if none).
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


## Its element, held once, can be bought again: ELEMENT +; so can a power with a `plus` (SPLINTERSHOT +, TRINITY +,
## BARRAGE +).
static func can_upgrade(b: Dictionary, id: String) -> bool:
	return (PERKS[id].get("excl", "") == "element" or PERKS[id].has("plus")) and (b.get("perks", []) as Array).count(id) == 1


## Whether a power's wants are met (TRAILBLAZER: an element on the bow).
static func needs_met(b: Dictionary, id: String) -> bool:
	match String(PERKS[id].get("needs", "")):
		"element":
			return element_of(b) != ""
	return true


static func drop_perk(b: Dictionary, id: String) -> void:
	b.perks = (b.get("perks", []) as Array).filter(func(p: String) -> bool: return p != id)
	rebuild(b)


## The elements (`excl: "element"`), and the one a bow has ("" if none).
static func elements() -> Array:
	return PERKS.keys().filter(func(id: String) -> bool: return PERKS[id].get("excl", "") == "element")


static func element_of(b: Dictionary) -> String:
	for id: String in b.get("perks", []):
		if PERKS[id].get("excl", "") == "element":
			return id
	return ""


static func perk_colors(b: Dictionary) -> Array:
	return (b.get("perks", []) as Array).map(func(id: String) -> String: return PERKS[id].color)
