class_name Buffs
extends RefCounted
## The hunter's buffs: gifts of the shrine in the orchard, his not the bow's (the bow's are its perks). He
## can hold any number, never one twice; each costs more than the last. Player keeps the ids in `buffs`;
## `apply` sets his numbers from them, so granting and taking are just a list change and a reapply. Heaven's
## Wrath, Second Rising and Blood Tithe act in Game and Player (they react to blows and kills); The Vigil and The
## Watchman's Eye in Sight; The Gleaning in Arrows.

## In the order the debug panel lists them. glyph: Glyphs.lines id.
const LIST := {
	"flesh": { "name": "Hallowed Flesh", "desc": "Health 100 to 150", "color": "#e0605a" },
	"stride": { "name": "Pilgrim's Stride", "desc": "Faster on foot; sprint further, breath back sooner", "color": "#e0b84a" },
	"vigil": { "name": "The Vigil", "desc": "Sense the dead within 8 m, even behind you", "color": "#9fd8e8" },
	"rising": { "name": "Second Rising", "desc": "Struck down, rise again once, the dead thrown back", "color": "#f2e6c0" },
	"gleaning": { "name": "The Gleaning", "desc": "Spent arrows within 8 m fly back to you", "color": "#6ad0c0" },
	"wrath": { "name": "Heaven's Wrath", "desc": "Struck, a gravity wave hurls the dead round you away (every 10 s)", "color": "#a070ff" },
	"quickened": { "name": "Quickened Blood", "desc": "Wounds close sooner and faster", "color": "#ff7a9a" },
	"tithe": { "name": "Blood Tithe", "desc": "Each kill gives back 5 health", "color": "#d4884a" },
	"lucy": { "name": "Saint Lucy's Eyes", "desc": "See in the dark: night and the deep places", "color": "#c8e8b0" },
	"gambler": { "name": "The Gambler", "desc": "Headshot kills in a row multiply their points, up to x5", "color": "#3fd68a" },
	"watch": { "name": "The Watchman's Eye", "desc": "Your sight opens wide: see nearly all round you", "color": "#e8d08a" },
}
## The shrine's price (user, 2026-12-05): the first FREE gifts are clean; every one after comes with a bane, one he
## doesn't have yet, at the level of how far past FREE he's gone (minor first, worse each time), and the shrine
## goes red with it (ShrineLook.set_taint).
const FREE := 3
const BANES := {
	"weary": { "name": "Short Breath", "desc": "Sprinting tires you sooner" },
	"frail": { "name": "Thin Blood", "desc": "Less health" },
	"slow": { "name": "Slow Mending", "desc": "Wounds wait longer to close" },
	"dim": { "name": "Narrowing Sight", "desc": "Your sight narrows" },
	"shake": { "name": "The Palsy", "desc": "Your aim shakes" },
	"heavy": { "name": "Leaden Feet", "desc": "Slower on foot" },
}
const PRICE0 := 1500
const PRICE_STEP := 1000
const BASE_HP := 100.0
const FLESH_HP := 150.0        # a common's 4th blow kills (3 without)
const STRIDE_WALK := 1.15       # x Player.WALK
const STRIDE_SPRINT := 6.4 / 5.6
const STRIDE_DRAIN := 0.5       # stamina lasts twice as long
const STRIDE_REGEN := 1.5
const SENSE := 8.0              # m: The Vigil's ring (Sight.NEAR without it)
const GLEAN := 8.0              # m: The Gleaning's reach for spent arrows
const HEAL_DELAY := 4.0         # s after a blow before healing starts (Player's 8 without Quickened Blood)
const HEAL_RATE := 100.0        # health a second (50)
const TITHE := 5.0              # health back a kill
const WRATH_R := 5.5            # m: Heaven's Wrath's gravity wave reaches this far
const WRATH_STUN := 1.6         # s: what it can't throw (frozen) it stuns
const WRATH_EVERY := 10.0       # s before it can come again
const RISE_R := 6.0             # m: Second Rising's wave
const WATCH_CONE := 220.0       # degrees: The Watchman's Eye's cone of sight (Sight.CONE without it; user, 2026-12-05)


## A bane for the gift just given, if he's past FREE: one he hasn't got, at his level past it. {} if none.
static func curse(pl: Player, roll: Callable = randf) -> Dictionary:
	var level := pl.buffs.size() - FREE
	if level <= 0:
		return {}
	var held: Array = pl.banes.map(func(b: Dictionary) -> String: return String(b.id))
	var pool: Array = BANES.keys().filter(func(id: String) -> bool: return not held.has(id))
	if pool.is_empty():   # (all six on him: the oldest grows worse instead)
		var worst: Dictionary = pl.banes[0]
		worst.level = int(worst.level) + 1
		apply(pl)
		return worst
	var b := { "id": pool[mini(int(float(roll.call()) * pool.size()), pool.size() - 1)], "level": level }
	pl.banes.append(b)
	apply(pl)
	return b


## How far gone the shrine is, 0..1, by his gifts past FREE.
static func taint(pl: Player) -> float:
	return clampf(float(pl.buffs.size() - FREE) / 5.0, 0.0, 1.0)


## What the shrine's next gift costs after `bought` of them.
static func price(bought: int) -> int:
	return PRICE0 + PRICE_STEP * bought


## Up to `n` different buffs he doesn't hold, drawn at random (`roll`: a 0..1 die).
static func offer(held: Array, n := 2, roll: Callable = randf) -> Array:
	var pool: Array = LIST.keys().filter(func(id: String) -> bool: return not held.has(id))
	var out: Array = []
	while out.size() < n and not pool.is_empty():
		var i := mini(int(float(roll.call()) * pool.size()), pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


## Give `id` to `pl` (false if he has it or there's no such buff).
static func grant(pl: Player, id: String) -> bool:
	if not LIST.has(id) or pl.buffs.has(id):
		return false
	pl.buffs.append(id)
	apply(pl)
	return true


static func take(pl: Player, id: String) -> bool:
	if not pl.buffs.has(id):
		return false
	pl.buffs.erase(id)
	apply(pl)
	return true


## Set the hunter's numbers from the buffs he holds. Gaining Hallowed Flesh adds its health; losing it
## takes him down to the plain bar.
static func apply(pl: Player) -> void:
	var has := func(id: String) -> bool: return pl.buffs.has(id)
	var old_max := pl.max_hp
	pl.max_hp = FLESH_HP if has.call("flesh") else BASE_HP
	if pl.max_hp > old_max and pl.alive:
		pl.hp += pl.max_hp - old_max
	pl.hp = minf(pl.hp, pl.max_hp)
	var stride: bool = has.call("stride")
	pl.walk_k = STRIDE_WALK if stride else 1.0
	pl.sprint_k = STRIDE_SPRINT if stride else 1.0
	pl.drain_k = STRIDE_DRAIN if stride else 1.0
	pl.regen_k = STRIDE_REGEN if stride else 1.0
	var quick: bool = has.call("quickened")
	pl.heal_delay = HEAL_DELAY if quick else Player.HEAL_DELAY
	pl.heal_rate = HEAL_RATE if quick else Player.HEAL_RATE
	pl.sense = SENSE if has.call("vigil") else Sight.NEAR
	pl.cone = WATCH_CONE if has.call("watch") else Sight.CONE
	pl.spread_k = 1.0
	for b: Dictionary in pl.banes:   # the shrine's price
		var lv := float(b.level)
		match String(b.id):
			"weary":
				pl.drain_k *= 1.0 + 0.25 * lv
			"frail":
				pl.max_hp = maxf(40.0, pl.max_hp - 10.0 * lv)
				pl.hp = minf(pl.hp, pl.max_hp)
			"slow":
				pl.heal_delay += 1.5 * lv
			"dim":
				pl.cone = maxf(60.0, pl.cone - 15.0 * lv)
			"shake":
				pl.spread_k = 1.0 + 0.2 * lv
			"heavy":
				pl.walk_k *= maxf(0.6, 1.0 - 0.06 * lv)
				pl.sprint_k *= maxf(0.6, 1.0 - 0.06 * lv)
	pl.glean = GLEAN if has.call("gleaning") else 0.0
	pl.bow.gambler = has.call("gambler")   # (Combat reads it off the bow it shoots)
