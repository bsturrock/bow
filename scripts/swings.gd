class_name Swings
extends RefCounted

enum Ease { IN_OUT, IN, OUT }

const COMBO_RESET := 0.6
const CHANNELS := ["torso", "armUR", "armLR", "wrist", "armUL", "armLL"]
const LEAD := { "torso": 0.025, "armUR": 0.0, "armLR": -0.01, "wrist": -0.02, "armUL": 0.02, "armLL": 0.0 }

const STANCES := {
	"knife": {
		"carry": { "torso": Vector3(0.0, 0.0, 0.0), "armUR": Vector3(-0.25, 0.0, -0.15), "armLR": Vector3(-0.55, 0.0, 0.0),
			"wrist": Vector3(0.0, 0.0, 0.0), "armUL": Vector3(-0.15, 0.0, 0.12), "armLL": Vector3(-0.4, 0.0, 0.0) },
		"guard": { "torso": Vector3(0.12, -0.2, 0.0), "armUR": Vector3(-0.85, 0.25, -0.1), "armLR": Vector3(-1.25, 0.0, 0.0),
			"wrist": Vector3(0.9, 0.0, 0.0), "armUL": Vector3(-0.9, -0.35, 0.15), "armLL": Vector3(-1.3, 0.0, 0.0) },
	},
	"machete": {
		"carry": { "torso": Vector3(0.0, 0.0, 0.0), "armUR": Vector3(-0.15, 0.0, -0.2), "armLR": Vector3(-0.35, 0.0, 0.0),
			"wrist": Vector3(0.2, 0.0, 0.0), "armUL": Vector3(-0.15, 0.0, 0.12), "armLL": Vector3(-0.4, 0.0, 0.0) },
		"guard": { "torso": Vector3(0.1, -0.25, 0.0), "armUR": Vector3(-0.7, 0.2, -0.1), "armLR": Vector3(-1.0, 0.0, 0.0),
			"wrist": Vector3(0.6, 0.0, 0.0), "armUL": Vector3(-0.7, -0.3, 0.15), "armLL": Vector3(-1.2, 0.0, 0.0) },
	},
	"penitent": {
		"carry": { "torso": Vector3(0.0, 0.0, 0.0), "armUR": Vector3(-0.15, 0.0, -0.2), "armLR": Vector3(-0.4, 0.0, 0.0),
			"wrist": Vector3(0.0, 0.0, 0.0), "armUL": Vector3(-0.15, 0.0, 0.12), "armLL": Vector3(-0.4, 0.0, 0.0) },
		"guard": { "torso": Vector3(0.1, -0.2, 0.0), "armUR": Vector3(-0.8, 0.0, -0.2), "armLR": Vector3(-0.9, 0.0, 0.0),
			"wrist": Vector3(0.3, 0.0, 0.0), "armUL": Vector3(-0.6, -0.3, 0.15), "armLL": Vector3(-1.1, 0.0, 0.0) },
	},
}

const MOVES := {
	"knife": [
		{ "name": "hook", "contact": 0.18, "keys": [
			{ "u": 0.1, "ease": Ease.IN_OUT, "torso": Vector3(0.05, -0.6, 0.0), "armUR": Vector3(0.0, -0.03, -1.77),
				"armLR": Vector3(-0.3, 0.0, 0.0), "wrist": Vector3(0.9, 0.0, 0.0), "armUL": Vector3(-0.9, -0.4, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.18, "ease": Ease.IN, "torso": Vector3(0.15, 0.0, 0.0), "armUR": Vector3(0.0, 1.12, -1.47),
				"armLR": Vector3(-0.2, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.25, 0.0, 0.3), "armLL": Vector3(-0.85, 0.0, 0.0) },
			{ "u": 0.36, "ease": Ease.OUT, "torso": Vector3(0.12, 0.55, 0.0), "armUR": Vector3(0.0, 1.87, -1.27),
				"armLR": Vector3(-0.5, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.35, 0.0, 0.35), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.55, "ease": Ease.IN_OUT, "torso": Vector3(0.1, 0.5, 0.0), "armUR": Vector3(0.0, 1.92, -1.25),
				"armLR": Vector3(-0.6, 0.0, 0.0), "wrist": Vector3(0.6, 0.0, 0.0) },
		] },
		{ "name": "backhand", "contact": 0.18, "keys": [
			{ "u": 0.1, "ease": Ease.IN_OUT, "torso": Vector3(0.05, 0.6, 0.0), "armUR": Vector3(0.0, 2.07, -1.72),
				"armLR": Vector3(-1.3, 0.0, 0.0), "wrist": Vector3(0.35, 0.0, 0.0), "armUL": Vector3(0.25, 0.0, 0.3), "armLL": Vector3(-0.85, 0.0, 0.0) },
			{ "u": 0.18, "ease": Ease.IN, "torso": Vector3(0.12, -0.05, 0.0), "armUR": Vector3(0.0, 1.42, -1.47),
				"armLR": Vector3(-0.4, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(-0.9, -0.4, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.36, "ease": Ease.OUT, "torso": Vector3(0.1, -0.55, 0.0), "armUR": Vector3(0.0, 0.37, -1.32),
				"armLR": Vector3(-0.15, 0.0, 0.0), "wrist": Vector3(0.8, 0.0, 0.0), "armUL": Vector3(-1.0, -0.4, 0.2), "armLL": Vector3(-1.3, 0.0, 0.0) },
			{ "u": 0.55, "ease": Ease.IN_OUT, "torso": Vector3(0.08, -0.5, 0.0), "armUR": Vector3(0.0, 0.42, -1.3),
				"armLR": Vector3(-0.2, 0.0, 0.0), "wrist": Vector3(0.8, 0.0, 0.0) },
		] },
		{ "name": "thrust", "contact": 0.18, "keys": [
			{ "u": 0.11, "ease": Ease.IN_OUT, "torso": Vector3(-0.05, -0.45, 0.0), "armUR": Vector3(0.35, 0.0, -0.25),
				"armLR": Vector3(-1.7, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(-0.9, -0.4, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.18, "ease": Ease.IN, "torso": Vector3(0.3, 0.3, 0.0), "armUR": Vector3(-1.75, -0.15, 0.0),
				"armLR": Vector3(-0.05, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.3, 0.0, 0.3), "armLL": Vector3(-0.9, 0.0, 0.0) },
			{ "u": 0.3, "ease": Ease.OUT, "torso": Vector3(0.32, 0.35, 0.0), "armUR": Vector3(-1.75, -0.15, 0.0),
				"armLR": Vector3(-0.02, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0) },
			{ "u": 0.45, "ease": Ease.IN_OUT, "torso": Vector3(0.28, 0.3, 0.0), "armUR": Vector3(-1.6, -0.1, -0.05),
				"armLR": Vector3(-0.3, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0) },
		] },
	],
	"machete": [
		{ "name": "sweep", "contact": 0.36, "keys": [
			{ "u": 0.26, "ease": Ease.IN_OUT, "torso": Vector3(0.0, -0.8, 0.0), "armUR": Vector3(0.0, -0.13, -1.82),
				"armLR": Vector3(-0.5, 0.0, 0.0), "wrist": Vector3(1.3, 0.0, 0.0), "armUL": Vector3(-0.9, -0.5, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.36, "ease": Ease.IN, "torso": Vector3(0.15, 0.1, 0.0), "armUR": Vector3(0.0, 1.07, -1.47),
				"armLR": Vector3(-0.15, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.2, 0.0, 0.3), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.55, "ease": Ease.OUT, "torso": Vector3(0.1, 0.8, 0.0), "armUR": Vector3(0.0, 2.17, -1.32),
				"armLR": Vector3(-0.6, 0.0, 0.0), "wrist": Vector3(0.2, 0.0, 0.0), "armUL": Vector3(0.4, 0.0, 0.35), "armLL": Vector3(-0.7, 0.0, 0.0) },
			{ "u": 0.7, "ease": Ease.IN_OUT, "torso": Vector3(0.08, 0.75, 0.0), "armUR": Vector3(0.0, 2.1, -1.3),
				"armLR": Vector3(-0.7, 0.0, 0.0), "wrist": Vector3(0.25, 0.0, 0.0) },
		] },
		{ "name": "rising", "contact": 0.36, "keys": [
			{ "u": 0.26, "ease": Ease.IN_OUT, "torso": Vector3(0.25, 0.7, 0.0), "armUR": Vector3(0.0, 2.07, -0.87),
				"armLR": Vector3(-0.9, 0.0, 0.0), "wrist": Vector3(0.2, 0.0, 0.0), "armUL": Vector3(0.2, 0.0, 0.3), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.36, "ease": Ease.IN, "torso": Vector3(0.05, -0.05, 0.0), "armUR": Vector3(0.0, 1.37, -1.47),
				"armLR": Vector3(-0.3, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(-0.8, -0.3, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.55, "ease": Ease.OUT, "torso": Vector3(-0.1, -0.6, 0.0), "armUR": Vector3(0.0, 0.47, -2.37),
				"armLR": Vector3(-0.2, 0.0, 0.0), "wrist": Vector3(0.8, 0.0, 0.0), "armUL": Vector3(-0.9, -0.4, 0.2), "armLL": Vector3(-1.3, 0.0, 0.0) },
			{ "u": 0.7, "ease": Ease.IN_OUT, "torso": Vector3(-0.08, -0.55, 0.0), "armUR": Vector3(0.0, 0.5, -2.3),
				"armLR": Vector3(-0.25, 0.0, 0.0), "wrist": Vector3(0.8, 0.0, 0.0) },
		] },
		{ "name": "chop", "contact": 0.36, "keys": [
			{ "u": 0.26, "ease": Ease.IN_OUT, "torso": Vector3(-0.2, -0.35, 0.0), "armUR": Vector3(-2.9, -0.3, -0.1),
				"armLR": Vector3(-1.5, 0.0, 0.0), "wrist": Vector3(0.0, 0.0, 0.0), "armUL": Vector3(-0.9, -0.3, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.36, "ease": Ease.IN, "torso": Vector3(0.35, 0.15, 0.0), "armUR": Vector3(-1.75, 0.0, 0.0),
				"armLR": Vector3(-0.1, 0.0, 0.0), "wrist": Vector3(0.85, 0.0, 0.0), "armUL": Vector3(0.2, 0.0, 0.3), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.55, "ease": Ease.OUT, "torso": Vector3(0.5, 0.3, 0.0), "armUR": Vector3(-0.6, 0.35, 0.0),
				"armLR": Vector3(-0.2, 0.0, 0.0), "wrist": Vector3(0.7, 0.0, 0.0) },
			{ "u": 0.7, "ease": Ease.IN_OUT, "torso": Vector3(0.45, 0.25, 0.0), "armUR": Vector3(-0.65, 0.3, 0.0),
				"armLR": Vector3(-0.3, 0.0, 0.0), "wrist": Vector3(0.7, 0.0, 0.0) },
		] },
	],
	"penitent": [
		{ "name": "slam", "contact": 0.48, "keys": [
			{ "u": 0.34, "ease": Ease.IN_OUT, "torso": Vector3(-0.25, -0.2, 0.0), "armUR": Vector3(-3.0, -0.2, 0.0),
				"armLR": Vector3(-0.9, 0.0, 0.0), "wrist": Vector3(0.0, 0.0, 0.0), "armUL": Vector3(-0.9, -0.3, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.48, "ease": Ease.IN, "torso": Vector3(0.4, 0.1, 0.0), "armUR": Vector3(-1.45, 0.0, 0.0),
				"armLR": Vector3(-0.05, 0.0, 0.0), "wrist": Vector3(0.9, 0.0, 0.0), "armUL": Vector3(0.2, 0.0, 0.3), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.66, "ease": Ease.OUT, "torso": Vector3(0.45, 0.15, 0.0), "armUR": Vector3(-0.8, 0.1, 0.0),
				"armLR": Vector3(-0.15, 0.0, 0.0), "wrist": Vector3(1.0, 0.0, 0.0) },
			{ "u": 0.8, "ease": Ease.IN_OUT, "torso": Vector3(0.4, 0.12, 0.0), "armUR": Vector3(-0.85, 0.1, 0.0),
				"armLR": Vector3(-0.25, 0.0, 0.0), "wrist": Vector3(1.0, 0.0, 0.0) },
		] },
		{ "name": "wheel", "contact": 0.48, "keys": [
			{ "u": 0.34, "ease": Ease.IN_OUT, "torso": Vector3(0.0, -0.9, 0.0), "armUR": Vector3(0.0, -0.13, -1.67),
				"armLR": Vector3(-0.3, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(-0.9, -0.5, 0.2), "armLL": Vector3(-1.2, 0.0, 0.0) },
			{ "u": 0.48, "ease": Ease.IN, "torso": Vector3(0.15, 0.15, 0.0), "armUR": Vector3(0.0, 1.22, -1.52),
				"armLR": Vector3(-0.1, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.2, 0.0, 0.3), "armLL": Vector3(-0.8, 0.0, 0.0) },
			{ "u": 0.66, "ease": Ease.OUT, "torso": Vector3(0.1, 0.9, 0.0), "armUR": Vector3(0.0, 2.17, -1.47),
				"armLR": Vector3(-0.5, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0), "armUL": Vector3(0.4, 0.0, 0.35), "armLL": Vector3(-0.7, 0.0, 0.0) },
			{ "u": 0.8, "ease": Ease.IN_OUT, "torso": Vector3(0.08, 0.85, 0.0), "armUR": Vector3(0.0, 2.1, -1.45),
				"armLR": Vector3(-0.55, 0.0, 0.0), "wrist": Vector3(0.55, 0.0, 0.0) },
		] },
	],
}


static func move(id: String, combo: int) -> Dictionary:
	var list: Array = MOVES[id]
	return list[posmod(combo, list.size())]


static func u_at(m: Dictionary, swing_t: float, hit_at: float) -> float:
	var c := float(m.contact)
	if swing_t < hit_at:
		return swing_t * c / hit_at
	return c + (swing_t - hit_at) * (1.0 - c) / (1.0 - hit_at)


static func stance(id: String, guard: float) -> Dictionary:
	var s: Dictionary = STANCES[id]
	var out := {}
	for ch: String in CHANNELS:
		out[ch] = (s.carry[ch] as Vector3).lerp(s.guard[ch], guard)
	return out


static func pose(m: Dictionary, u: float, from: Dictionary) -> Dictionary:
	var out := {}
	for ch: String in CHANNELS:
		out[ch] = _track(m.keys, ch, clampf(u + float(LEAD[ch]), 0.0, 1.0), from[ch])
	return out


static func cutting(m: Dictionary, u: float) -> bool:
	var c := float(m.contact)
	var from := 0.0
	var to := 1.0
	for k: Dictionary in m.keys:
		if k.u < c:
			from = k.u
		elif k.u > c:
			to = minf(to, k.u)
	return u >= from and u <= to


static func _track(keys: Array, ch: String, u: float, rest: Vector3) -> Vector3:
	var u0 := 0.0
	var v0 := rest
	for k: Dictionary in keys:
		if not k.has(ch):
			continue
		if u < float(k.u):
			return v0.lerp(k[ch], _ease(k.ease, (u - u0) / (float(k.u) - u0)))
		u0 = k.u
		v0 = k[ch]
	return v0.lerp(rest, smoothstep(u0, 1.0, u))


static func _ease(e: Ease, k: float) -> float:
	match e:
		Ease.IN:
			return k * k
		Ease.OUT:
			return 1.0 - (1.0 - k) * (1.0 - k)
	return k * k * (3.0 - 2.0 * k)
