class_name Melee
extends RefCounted

const SWITCH_T := 0.35

const WEAPONS := {
	"machete": {
		"id": "machete", "name": "MACHETE",
		"dmg": 60.0,
		"range": 2.0,
		"arc": 1.1,
		"swing": 0.72,
		"hitAt": 0.42,
		"cleave": 2,
		"power": 0.75,
		"points": 130,
	},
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


static func targets(from: Vector3, facing: float, zombies: Array, grid: WorldGrid, w: Dictionary) -> Array:
	var hits: Array = []
	for z: Zombie in zombies:
		if not z.alive or z.rise > 0.0 or z.air or not in_reach(from, facing, z.pos, z.radius, w):
			continue
		if grid and grid.wall_between(from.x, from.z, z.pos.x, z.pos.z):
			continue
		hits.append([Vector2(z.pos.x - from.x, z.pos.z - from.z).length(), z])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for h in hits.slice(0, int(w.cleave)):
		out.append(h[1])
	return out
