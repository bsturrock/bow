class_name Flames
extends RefCounted

const SIDES := 5
const PROFILE := [[0.0, 0.5], [0.2, 1.0], [0.46, 0.74], [0.74, 0.36]]
const CANDLE_UNDER := 0.08
const SMOKES_FROM := 0.1
const CANDLE_HEAT := 0.45
const CANDLE_TALL := 3.25
const PUFFS := 22

static var _candles := {}


static func candle(open: bool) -> MeshInstance3D:
	if not _candles.has(open):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		tongue(st, Vector3.ZERO, 1.0, CANDLE_TALL, 0.0, CANDLE_HEAT, 0.0, float(open), MapMeshes.ROLE_CONTENTS)
		_candles[open] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _candles[open]
	mi.material_override = Grey.burning("FLAME")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func put(st: SurfaceTool, p: Dictionary, outdoors: bool, role: float) -> void:
	var at := Vector3(float(p.at[0]), float(p.y0), float(p.at[1]))
	var r := float(p.r)
	var h := float(p.h)
	var fire := Burn.seed_at(p.fire.x, p.fire.z)
	var open := 1.0 if outdoors else 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(at.x * 100.0), roundi(at.z * 100.0)))
	if r < CANDLE_UNDER:
		tongue(st, at, r, h * 1.25, rng.randf(), CANDLE_HEAT, fire, open, role)
		return
	tongue(st, at, r * 0.62, h, rng.randf(), 0.75, fire, open, role)
	var ring := clampi(roundi(r * 16.0), 3, 6)
	for k in ring:
		var a := TAU * k / ring + rng.randf_range(-0.35, 0.35)
		var d := r * rng.randf_range(0.45, 0.72)
		tongue(st, at + Vector3(cos(a) * d, 0, sin(a) * d), r * rng.randf_range(0.34, 0.5), h * rng.randf_range(0.45, 0.78),
			rng.randf(), rng.randf_range(0.0, 0.35), fire, open, role)
	for k in clampi(roundi(r * 10.0), 1, 4):
		var a := rng.randf() * TAU
		tongue(st, at + Vector3(cos(a) * r * 0.75, h * 0.35, sin(a) * r * 0.75), r * 0.17, h * 0.26, rng.randf(), 2.0, fire, open, role)


static func tongue(st: SurfaceTool, foot: Vector3, r: float, tall: float, seed_: float, heat: float, fire: float, open: float, role: float) -> void:
	st.set_custom(0, Color(foot.x, foot.z, seed_, tall))
	st.set_color(Color(1, 1, 1, role))
	st.set_uv2(Vector2(open, fire))
	var ring := func(k: int, i: int) -> Vector3:
		var a := TAU * (i + 0.5 * (k % 2)) / SIDES + seed_ * TAU
		return foot + Vector3(cos(a) * r * float(PROFILE[k][1]), tall * float(PROFILE[k][0]), sin(a) * r * float(PROFILE[k][1]))
	var corner := func(v: Vector3, u: float) -> void:
		st.set_uv(Vector2(u, heat))
		st.add_vertex(v)
	for i in SIDES:
		var n := Vector3(cos(TAU * (i + 0.5) / SIDES), 0.2, sin(TAU * (i + 0.5) / SIDES)).normalized()
		st.set_normal(n)
		for k in PROFILE.size() - 1:
			var u0 := float(PROFILE[k][0])
			var u1 := float(PROFILE[k + 1][0])
			corner.call(ring.call(k, i), u0)
			corner.call(ring.call(k + 1, i), u1)
			corner.call(ring.call(k, i + 1), u0)
			corner.call(ring.call(k, i + 1), u0)
			corner.call(ring.call(k + 1, i), u1)
			corner.call(ring.call(k + 1, i + 1), u1)
		var last := PROFILE.size() - 1
		corner.call(ring.call(last, i), float(PROFILE[last][0]))
		corner.call(foot + Vector3(0, tall, 0), 1.0)
		corner.call(ring.call(last, i + 1), float(PROFILE[last][0]))


static func smoke(st: SurfaceTool, p: Dictionary, role: float) -> void:
	var r := float(p.r)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(float(p.at[0]) * 100.0), roundi(float(p.at[1]) * 100.0)))
	for k in PUFFS:
		var at := Vector3(float(p.at[0]) + rng.randf_range(-r, r) * 0.6, float(p.y0) + float(p.h) * 0.8, float(p.at[1]) + rng.randf_range(-r, r) * 0.6)
		st.set_custom(0, Color(at.x, at.z, fposmod(k * 0.618 + rng.randf() * 0.04, 1.0), at.y))
		st.set_color(Color(1, 1, 1, role))
		st.set_uv2(Vector2(1.0, 0.0))
		st.set_uv(Vector2(float(k) / PUFFS, 0.0))
		st.set_normal(Vector3.UP)
		var turn := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0))
		var rings := [[-0.62, 0.78], [0.1, 1.0], [0.68, 0.72]]
		var v := func(ring: int, i: int) -> Vector3:
			var a := TAU * (i + 0.5 * ring) / 6.0
			return at + turn * Vector3(cos(a) * float(rings[ring][1]), float(rings[ring][0]), sin(a) * float(rings[ring][1]))
		for i in 6:
			for c: Array in [[at + turn * Vector3(0, -1, 0), v.call(0, i), v.call(0, i + 1)], [v.call(0, i), v.call(1, i), v.call(0, i + 1)],
					[v.call(0, i + 1), v.call(1, i), v.call(1, i + 1)], [v.call(1, i), v.call(2, i), v.call(1, i + 1)],
					[v.call(1, i + 1), v.call(2, i), v.call(2, i + 1)], [v.call(2, i), at + turn * Vector3(0, 1, 0), v.call(2, i + 1)]]:
				for q: int in [0, 2, 1]:
					st.add_vertex(c[q])
