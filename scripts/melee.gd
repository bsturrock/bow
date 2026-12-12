class_name Melee
extends RefCounted

const SWITCH_T := 0.35

const WEAPONS := {
	"knife": {
		"id": "knife", "name": "KNIFE",
		"dmg": 60.0,
		"range": 1.3,
		"arc": 0.55,
		"swing": 0.42,
		"hitAt": 0.18,
		"cleave": 1,
		"power": 0.45,
		"points": 130,
		"through": 0.3,
		"wear": 1.2,
		"sever": 0.2,
		"swing_cue": "knife_swing",
		"hit": "knife_hit",
	},
	"machete": {
		"id": "machete", "name": "MACHETE",
		"dmg": 120.0,
		"range": 2.3,
		"arc": 1.15,
		"swing": 0.62,
		"hitAt": 0.36,
		"cleave": 3,
		"power": 0.8,
		"points": 130,
		"through": 0.3,
		"wear": 1.2,
		"sever": 0.55,
		"swing_cue": "machete_swing",
		"hit": "machete_hit",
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
		"through": 0.3,
		"wear": 1.2,
		"sever": 0.55,
		"shock": true,
		"element_plus": true,
		"swing_cue": "machete_swing",
		"hit": "hit_metal",
	},
}

const LADDERS := {
	"knife": { "first": 300, "step": 150, "stats": {
		"damage": { "name": "Damage", "ranks": [
			{ "set": { "dmg": 70.0 } }, { "set": { "dmg": 80.0 } }, { "set": { "dmg": 95.0 } }, { "set": { "dmg": 110.0 } },
		] },
		"speed": { "name": "Swing speed", "ranks": [
			{ "set": { "swing": 0.38 } }, { "set": { "swing": 0.34 } }, { "set": { "swing": 0.3 } }, { "set": { "swing": 0.27 } },
		] },
	} },
	"machete": { "first": 500, "step": 250, "stats": {
		"damage": { "name": "Damage", "ranks": [
			{ "set": { "dmg": 150.0 } }, { "set": { "dmg": 185.0 } }, { "set": { "dmg": 225.0 } }, { "set": { "dmg": 270.0 } },
		] },
		"speed": { "name": "Swing speed", "ranks": [
			{ "set": { "swing": 0.56 } }, { "set": { "swing": 0.51 } }, { "set": { "swing": 0.46 } }, { "set": { "swing": 0.42 } },
		] },
		"edge": { "name": "Edge", "ranks": [
			{ "set": { "through": 0.45, "wear": 1.4 } }, { "set": { "through": 0.6, "wear": 1.7 } },
			{ "set": { "through": 0.75, "wear": 2.0, "sever": 0.7 }, "note": "takes more limbs" },
			{ "set": { "through": 0.9, "wear": 2.4, "sever": 0.85 }, "note": "takes more limbs" },
		] },
	} },
}


static func create(id: String) -> Dictionary:
	var w: Dictionary = WEAPONS[id].duplicate()
	w.ranks = {}
	w.perks = []
	return w


static func ladder(w: Dictionary) -> Dictionary:
	return LADDERS.get(String(w.id), {})


static func rebuild(w: Dictionary) -> void:
	var fresh := create(String(w.id))
	fresh.ranks = w.get("ranks", {})
	fresh.perks = w.get("perks", [])
	if not ladder(fresh).is_empty():
		Ranks.apply_owned(fresh, ladder(fresh))
	w.merge(fresh, true)


static func buy(w: Dictionary, key: String) -> Dictionary:
	var r := Ranks.bump(ladder(w), w, key)
	if not r.is_empty():
		rebuild(w)
	return r


static func rank_desc(w: Dictionary, key: String) -> String:
	var r := Ranks.next_rank(ladder(w), w, key)
	if r.is_empty():
		return "Maxed"
	var s: Dictionary = r.set
	var d := ""
	match key:
		"damage":
			d = "%d -> %d" % [roundi(float(w.dmg)), roundi(float(s.dmg))]
		"speed":
			d = "%.2f -> %.2f s a swing" % [float(w.swing), float(s.swing)]
		"edge":
			d = "through armour %d%% -> %d%%, wears it x%.1f -> x%.1f" % [roundi(float(w.through) * 100.0),
				roundi(float(s.through) * 100.0), float(w.wear), float(s.wear)]
	return d + (", " + String(r.note) if r.has("note") else "")


static func the(w: Dictionary) -> String:
	var n := String(w.name)
	return n if n.begins_with("THE ") else "THE " + n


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
