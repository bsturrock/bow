class_name LakeGlow
extends Node3D
## Something under the lake: now and then a surge of light comes up from the crash in the deep middle of the lake,
## a flash at its heart and bright pulses rolling out from it in circles one after another (user, 2026-12-05: "bright
## pulses coming out circularly from the ufo center", not a line across the lake), lighting the shore in a cold
## colour, with a low hum heard near the water.
## Rare by day, about twice as often at night (`night`, Game), and once at once when the Odditron wakes
## (`surge`, Game). It comes from the crash on the lake's bed (the map's `lake_crash`, MapBuilder._water_dress),
## barely seen through the murk: the UFO is the story's end (HANDOFF).
##
## An overlay over the lake's own water quads (`rects`, MapMeshes.lake_rects) with an additive shader; Slice
## raises the water's own breathing glow by `level` too.

const EVERY := Vector2(60.0, 150.0)   # s between surges by day (random in this range)
const NIGHT_K := 0.5                  # x that at night
const SURGE_T := 6.0                  # s: up, out, and down again
const PULSES := [0.25, 1.0, 1.75, 2.5]   # s into a surge each pulse leaves the centre
const PULSE_V := 15.0                 # m/s a pulse rolls out
const REACH := 48.0                   # m out it fades to nothing
const PULSE_W := 1.3                  # m a pulse's bright band
const COLOR := Color("#8ffff0")       # cold, a little off the lake's teal
const RIM := Color("#b9a4ff")         # the ring's leading edge, the machine's violet
const LIGHT := 1.4                    # the shore light's energy at the peak
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 centre = vec3(0.0);
uniform float radius = 10.0;
uniform float core = 0.0;     // 0..1 the light under the middle
uniform vec4 pulses[4];      // each: x m out from the centre, y its brightness
uniform float reach = 48.0;
uniform float band = 2.2;
uniform vec4 col : source_color;
uniform vec4 rim : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float dm = length(wp.xz - centre.xz);
	float wob = sin(atan(wp.z - centre.z, wp.x - centre.x) * 3.0 + dm * 0.2) * 0.12;   // not quite true circles: water
	float c = core * exp(-dm * dm / 10.0);
	float r = 0.0;
	for (int i = 0; i < 4; i++) {
		float e = (dm + wob - pulses[i].x) / band;
		r += pulses[i].y * exp(-e * e);
	}
	r *= max(0.0, 1.0 - dm / reach);
	float shimmer = 0.8 + 0.2 * sin(wp.x * 1.3 + TIME * 2.0) * sin(wp.z * 1.1 - TIME * 1.6);
	ALBEDO = col.rgb * c * 0.9 + mix(col.rgb, rim.rgb, 0.4) * r * shimmer * 1.2;
	ALPHA = 1.0;
}
"""

## The lake's water for anything that wants to know if a point's in it (Ragdoll floats, Arrows sink): set by
## Slice with the map (empty: no lake).
static var water: Array = []
static var dry: Array = []      # boards over it (MapMeshes.deck_rects): not wet
const SURFACE := -0.08          # the water's surface (MapMeshes draws it there)

var rects: Array = []           # [x0, z0, x1, z1] the lake's water
var centre := Vector3.ZERO
var radius := 10.0
var night := false
var sfx: Sfx                    # null: silent (tests)
var t := -1.0                   # s into the surge, -1 between them
var wait := 0.0                 # s to the next one
var roll: Callable = randf
var _mat: ShaderMaterial
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var frenzy := 0.0               # the lake round (Horde.lake_round): 0..1, eased toward frenzy_to; aglow and humming loud, surges one after another
var frenzy_to := 0.0
var _clock := 0.0


static func wet(p: Vector3, inset := 0.0) -> bool:
	for r: Array in dry:
		if p.x > float(r[0]) and p.x < float(r[2]) and p.z > float(r[1]) and p.z < float(r[3]):
			return false
	for r: Array in water:
		if p.x > float(r[0]) + inset and p.x < float(r[2]) - inset and p.z > float(r[1]) + inset and p.z < float(r[3]) - inset:
			return true
	return false


func setup(rects_: Array, at := Vector3.INF) -> LakeGlow:
	rects = rects_
	var area := 0.0
	var c := Vector2.ZERO
	for r: Array in rects:
		var a := (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1]))
		c += Vector2((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5) * a
		area += a
	if area > 0.0:
		c /= area
	centre = Vector3(c.x, 0.0, c.y)
	if at != Vector3.INF:
		centre = Vector3(at.x, 0.0, at.z)
		c = Vector2(at.x, at.z)
	radius = 1.0
	for r: Array in rects:
		for p: Vector2 in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[0], r[3]), Vector2(r[2], r[3])]:
			radius = maxf(radius, p.distance_to(c))
	_build()
	_next()
	return self


func _build() -> void:
	if rects.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# over the shore's sand and mud where it spills past the water's edge (at 2 cm it fought them for the same depth
	# and they flickered through every surge), not over the jetty's deck
	var cut: Array = []
	for r: Array in rects:
		cut.append_array(MapBuilder.cut(r, LakeGlow.dry))
	for r: Array in cut:
		var y := 0.05
		var a := Vector3(r[0], y, r[1])
		var b := Vector3(r[2], y, r[1])
		var c := Vector3(r[2], y, r[3])
		var d := Vector3(r[0], y, r[3])
		for v: Vector3 in [a, b, c, a, c, d]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("centre", centre)
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("col", COLOR)
	_mat.set_shader_parameter("rim", RIM)
	_mat.set_shader_parameter("reach", REACH)
	_mat.set_shader_parameter("band", PULSE_W)
	_mat.render_priority = 1   # (over the lake's own clear water)
	mi.material_override = _mat
	add_child(mi)
	_light = OmniLight3D.new()
	_light.position = centre + Vector3(0, 1.5, 0)
	_light.omni_range = radius * 1.5
	_light.light_color = COLOR
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_apply(0.0, [])


func _next() -> void:
	wait = lerpf(EVERY.x, EVERY.y, float(roll.call())) * (NIGHT_K if night else 1.0)


## A surge now (the Odditron waking; the debug panel).
func surge() -> void:
	if rects.is_empty() or t >= 0.0:
		return
	t = 0.0


## How bright the surge is now, 0..1 (Slice adds it to the water's own glow).
func level() -> float:
	var f := frenzy * (0.7 + 0.3 * (0.5 + 0.5 * sin(_clock * 1.9)) * (0.8 + 0.2 * sin(_clock * 5.3)))
	if t < 0.0:
		return f
	var k := t / SURGE_T
	return maxf(f, smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.55, 1.0, k)))


func update(dt: float) -> void:
	if rects.is_empty():
		return
	_clock += dt
	frenzy = move_toward(frenzy, frenzy_to, dt / 4.0)
	_hum_frame()
	if t < 0.0:
		wait -= dt * (1.0 + 8.0 * frenzy)
		if wait <= 0.0:
			surge()
		elif frenzy > 0.0:   # the lake round: pulses keep coming, smaller
			var fp: Array = []
			for k in 4:
				fp.append(Vector2(fposmod(_clock * PULSE_V * 0.6 + k * REACH / 4.0, REACH), 0.5 * frenzy))
			_apply(level(), fp)
		return
	t += dt
	_apply(level(), pulses_at(t))
	if t >= SURGE_T:
		t = -1.0
		_apply(0.0, [])
		_next()


## The surge's pulses `ts` s into it: each Vector2(m out, brightness), bright as it leaves, fading as it goes.
static func pulses_at(ts: float) -> Array:
	var out: Array = []
	for t0: float in PULSES:
		var age := ts - t0
		if age < 0.0:
			out.append(Vector2(0.0, 0.0))
			continue
		var d := age * PULSE_V
		out.append(Vector2(d, clampf(age * 6.0, 0.0, 1.0) * pow(maxf(0.0, 1.0 - d / REACH), 1.3) * 1.4))
	return out


## The hum: one player of the lake's own, looping, never restarted (Sfx's shared players get taken by the
## next sound, which cut it and started it over), its volume following the surge, and in the frenzy held
## loud; always fading with his distance from the water.
func _hum_frame() -> void:
	if sfx == null:
		return
	var surge_k := 0.0
	if t >= 0.0:
		var k := t / SURGE_T
		surge_k = smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.55, 1.0, k))
	var loud := maxf(surge_k, frenzy * 1.6)
	if loud <= 0.005:
		if _hum and _hum.playing:
			_hum.stop()
		return
	if _hum == null:
		_hum = AudioStreamPlayer3D.new()
		_hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		_hum.panning_strength = 0.5
		_hum.stream = _hum_stream()
		_hum.pitch_scale = float(Sfx.CUES.lake_hum.get("pitch", 1.0))
		add_child(_hum)
		_hum.global_position = centre
	if _hum.stream == null:
		return
	if _hum.stream is AudioStreamWAV and (_hum.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
		(_hum.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(_hum.stream as AudioStreamWAV).loop_end = (_hum.stream as AudioStreamWAV).data.size() / 2
	if not _hum.playing:
		_hum.play()
	# loud by the water, quiet from across the village
	_hum.volume_db = linear_to_db(loud) + float(Sfx.CUES.lake_hum.db) - _hum_falloff()


## Heard near the water only: the falloff from the hunter Sfx gives everything, three times over.
func _hum_falloff() -> float:
	if sfx == null:
		return 0.0
	var d := maxf(0.0, sfx.focus.distance_to(centre) - radius)
	return minf(60.0, d * Sfx.FALLOFF_DB * 3.0)


func _hum_stream() -> AudioStream:
	var l: Array = sfx.streams.get("lake_hum", []) if sfx else []
	return l[0] if not l.is_empty() else null


func _apply(lv: float, pulses: Array) -> void:
	if _mat == null:
		return
	var pv: Array[Vector4] = []
	for k in 4:
		var p: Vector2 = pulses[k] if k < pulses.size() else Vector2.ZERO
		pv.append(Vector4(p.x, p.y, 0.0, 0.0))
	_mat.set_shader_parameter("core", lv)
	_mat.set_shader_parameter("pulses", pv)
	var bright := lv
	for p: Vector4 in pv:
		bright = maxf(bright, p.y * 0.6)
	_light.light_energy = LIGHT * bright * (1.0 + 1.5 * frenzy)
	_light.visible = bright > 0.01
