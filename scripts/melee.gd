class_name Melee
extends RefCounted

const SWITCH_T := 0.35
const GUARD_SLOW := 0.8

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

const OFFER_FIRST := 3000
const OFFER_STEP := 2000
const MAX_PERKS := 2
const CARVE := 0.33
const BLEED_T := 3.0
const HEADSMAN_R := 3.0
const HEADSMAN_STAGGER := 0.9
const QUICK := 2.0
const LIMBS := ["armUL", "armUR", "legUL", "legUR"]

const PERKS := {
	"knife": {
		"leech": { "name": "LEECH", "color": "#b0182a", "set": { "leech": 10.0 },
			"desc": "Every kill with it gives back 10 health." },
		"quicksilver": { "name": "QUICKSILVER", "color": "#d8e6ff", "set": { "quicksilver": true },
			"desc": "After a kill, the next cut comes twice as fast." },
		"bloodletter": { "name": "BLOODLETTER", "color": "#8a0f1a", "set": { "bleed": true },
			"desc": "Cuts bleed: a cut zombie loses as much again over three seconds." },
		"cold_steel": { "name": "COLD STEEL", "color": "#9ff0ff", "set": { "chill": true },
			"desc": "Cuts chill and slow, and now and then freeze solid. Frozen ones shatter." },
	},
	"machete": {
		"carver": { "name": "CARVER", "color": "#e0c090", "set": { "carve": true },
			"desc": "A cut that doesn't kill may take a limb. Armless, they can't strike; legless, they crawl." },
		"firebrand": { "name": "FIREBRAND", "color": "#ff8a1a", "set": { "burn": true },
			"desc": "Cuts set zombies alight. Burning ones light up whoever they touch." },
		"headsman": { "name": "HEADSMAN", "color": "#ffd36b", "set": { "headsman": true },
			"desc": "Every kill takes the head, and every zombie within three metres staggers at the sight." },
		"verdigris": { "name": "VERDIGRIS", "color": "#9dff3a", "set": { "acid": true },
			"desc": "Cuts corrode: armour melts away, and now and then a zombie melts where it stands." },
	},
}

const FORMS := {
	"zealot": { "name": "THE ZEALOT", "color": "#ff8a1a", "set": { "burn": true },
		"desc": "Its lightning sets what it touches burning." },
	"anchorite": { "name": "THE ANCHORITE", "color": "#9ff0ff", "set": { "chill": true },
		"desc": "Its lightning freezes: the struck lock in ice, and shatter." },
	"heretic": { "name": "THE HERETIC", "color": "#a46aff", "set": { "void": true },
		"desc": "Its lightning marks the dead with the void. They burst when they fall." },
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
	w.form = ""
	w.offered = 0
	return w


static func ladder(w: Dictionary) -> Dictionary:
	return LADDERS.get(String(w.id), {})


static func rebuild(w: Dictionary) -> void:
	var fresh := create(String(w.id))
	fresh.ranks = w.get("ranks", {})
	fresh.perks = w.get("perks", [])
	fresh.form = w.get("form", "")
	fresh.offered = w.get("offered", 0)
	if not ladder(fresh).is_empty():
		Ranks.apply_owned(fresh, ladder(fresh))
	for id: String in fresh.perks:
		Ranks.apply(fresh, gift(id))
	if fresh.form != "":
		Ranks.apply(fresh, FORMS[fresh.form])
		fresh.name = FORMS[fresh.form].name
	w.clear()
	w.merge(fresh)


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


static func gift(id: String) -> Dictionary:
	if FORMS.has(id):
		return FORMS[id]
	for kind: String in PERKS:
		if PERKS[kind].has(id):
			return PERKS[kind][id]
	return {}


static func pool(w: Dictionary) -> Array:
	if String(w.id) == "penitent":
		return FORMS.keys()
	return (PERKS.get(String(w.id), {}) as Dictionary).keys()


static func open_gifts(w: Dictionary) -> Array:
	if String(w.id) == "penitent":
		return FORMS.keys().filter(func(id: String) -> bool: return id != String(w.get("form", "")))
	var owned: Array = w.get("perks", [])
	if owned.size() >= MAX_PERKS:
		return []
	return pool(w).filter(func(id: String) -> bool: return not owned.has(id))


static func fits(w: Dictionary, id: String) -> bool:
	return pool(w).has(id)


static func grant(w: Dictionary, id: String) -> void:
	if FORMS.has(id):
		w.form = id
	elif not (w.perks as Array).has(id):
		w.perks = (w.perks as Array) + [id]
	rebuild(w)


static func drop(w: Dictionary, id: String) -> void:
	if String(w.get("form", "")) == id:
		w.form = ""
	w.perks = (w.get("perks", []) as Array).filter(func(p: String) -> bool: return p != id)
	rebuild(w)


static func offer_price(w: Dictionary) -> int:
	return OFFER_FIRST + OFFER_STEP * int(w.get("offered", 0))


static func glow(w: Dictionary) -> Color:
	var f := String(w.get("form", ""))
	return Color(String(FORMS[f].color)) if f != "" else WeaponLooks.PENITENT_GLOW


static func hit_of(w: Dictionary, dmg: float) -> Dictionary:
	return { "dmg": dmg, "burn": w.get("burn", false), "chill": w.get("chill", false), "acid": w.get("acid", false),
		"void": w.get("void", false), "shock": w.get("shock", false), "element_plus": w.get("element_plus", false) }
