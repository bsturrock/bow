class_name Burn
extends RefCounted

const TABLE := {
	"still": { "sheltered": true, "flicker": 0.0, "sway": 0.0, "sparks": 0.0, "casts_from": INF },
	"fire": { "sheltered": false, "flicker": 0.24, "sway": 0.07, "sparks": 11.0, "casts_from": 0.0 },
	"hearth": { "sheltered": false, "flicker": 0.24, "sway": 0.06, "sparks": 4.0, "casts_from": 0.0 },
	"torch": { "sheltered": false, "flicker": 0.2, "sway": 0.05, "sparks": 3.0, "casts_from": 0.0 },
	"lantern": { "sheltered": true, "flicker": 0.07, "sway": 0.012, "sparks": 0.0, "casts_from": 4.5 },
	"candle": { "sheltered": false, "flicker": 0.12, "sway": 0.01, "sparks": 0.0, "casts_from": INF },
	"flame": { "sheltered": false, "shader": "FLAME" },
	"coals": { "sheltered": false, "shader": "COALS" },
	"pane": { "sheltered": true, "shader": "PANE" },
}
const WAVES := [[0.4, 3.1, 0.0], [0.28, 7.7, 1.3], [0.2, 13.9, 0.4], [0.12, 23.1, 2.0]]
const GUTTERS := { "slow": 0.61, "fast": 1.37, "above": 0.6, "deep": 1.5 }
const WET_FLICKER := 0.7
const SEED := Vector2(0.731, 1.237)
const SEED_SPREAD := 40.0


static func in_the_rain(burn: String, area: String, layout: MapLayout) -> bool:
	return layout.areas.get(area, {}).get("kind", "") == "outdoor" and not TABLE[burn].sheltered


static func seed_at(x: float, z: float) -> float:
	return fposmod(x * SEED.x + z * SEED.y, 1.0)


static func flicker(clock: float, seed_: float, wet := 0.0) -> float:
	var t := clock + seed_ * SEED_SPREAD
	var f := 0.0
	for w: Array in WAVES:
		f += float(w[0]) * sin(t * float(w[1]) + float(w[2]))
	f -= GUTTERS.deep * maxf(0.0, sin(t * GUTTERS.slow) * sin(t * GUTTERS.fast) - GUTTERS.above)
	return f * (1.0 + WET_FLICKER * wet)


static func glsl() -> String:
	var waves := " + ".join(WAVES.map(func(w: Array) -> String: return "%f * sin(t * %f + %f)" % w))
	return """
float bh_seed(vec2 at) {
	return fract(dot(at, vec2(%f, %f)));
}

float bh_flicker(float seed, float wet) {
	float t = bh_fire.x + fract(seed) * %f;
	float f = %s;
	f -= %f * max(0.0, sin(t * %f) * sin(t * %f) - %f);
	return f * (1.0 + %f * wet);
}
""" % [SEED.x, SEED.y, SEED_SPREAD, waves, GUTTERS.deep, GUTTERS.slow, GUTTERS.fast, GUTTERS.above, WET_FLICKER]
