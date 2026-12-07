class_name Melee
extends RefCounted
## Melee weapons (web weapons.js). Slot 1 is always the bow; slot 2 holds the melee weapon. Damage is
## flat, so a weapon that two-shots early zombies falls off as wave health climbs.

const SWITCH_T := 0.35          # seconds to swap weapons

const WEAPONS := {
	"machete": {
		"id": "machete", "name": "MACHETE",
		"dmg": 60.0,            # wave 1-2 walkers (90 / 115 hp) die in two hits; three from wave 3
		"range": 2.0,           # m from the hunter's centre to the zombie's edge
		"arc": 1.1,             # half-angle of the swing in front of the hunter (rad)
		"swing": 0.72,          # seconds per swing
		"hitAt": 0.42,          # fraction of the swing where the blade connects
		"cleave": 2,            # zombies hit per swing
		"power": 0.75,          # knockback
		"points": 130,          # melee kills pay more than arrow kills
	},
	# Brother Edmund's (user, 2026-12-06: "The Penitent ... a censer flail melee weapon that basically has
	# livewire+ on it"): the censer on its chain, heavy and wide, and every blow rolls LIVEWIRE at its + odds
	# (Effects.post_hit: arcs through up to four more, its major locking them all up)
	"penitent": {
		"id": "penitent", "name": "THE PENITENT",
		"dmg": 170.0,
		"range": 2.6,
		"arc": 1.3,
		"swing": 0.9,
		"hitAt": 0.48,
		"cleave": 3,
		"power": 1.0,
		"points": 150,
		"shock": true,
		"element_plus": true,
		"hit": "hit_metal",
	},
}


static func create(id: String) -> Dictionary:
	var w: Dictionary = WEAPONS[id].duplicate()
	w.tier = 0
	return w


## A zombie inside the blade's reach and swing arc (walls not considered).
static func in_reach(from: Vector3, facing: float, z_pos: Vector3, z_radius: float, w: Dictionary) -> bool:
	var dx := z_pos.x - from.x
	var dz := z_pos.z - from.z
	var d := sqrt(dx * dx + dz * dz)
	if d - z_radius > float(w.range):
		return false
	if d < 0.5:
		return true
	var c := clampf((dx * sin(facing) + dz * cos(facing)) / d, -1.0, 1.0)
	return acos(c) <= float(w.arc)


## The zombies the blade connects with: the closest `cleave` inside the arc, not through walls.
static func targets(from: Vector3, facing: float, zombies: Array, grid: WorldGrid, w: Dictionary) -> Array:
	var hits: Array = []
	for z: Zombie in zombies:
		if not z.alive or z.rise > 0.0 or z.air or not in_reach(from, facing, z.pos, z.radius, w):   # not one thrown in the air
			continue
		if grid and grid.wall_between(from.x, from.z, z.pos.x, z.pos.z):
			continue
		hits.append([Vector2(z.pos.x - from.x, z.pos.z - from.z).length(), z])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for h in hits.slice(0, int(w.cleave)):
		out.append(h[1])
	return out
