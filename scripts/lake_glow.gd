class_name LakeGlow
extends Node3D
## Something under the lake (user, 2026-12-03: "does the lake glow sometimes from the ufo" -> yes): now and
## then a surge of light comes up from the deep middle of the lake and rolls out across the water as a ring,
## lighting the shore in a cold colour, with a low hum heard near the water. Rare by day, about twice as often
## at night (`night`, Game), and once at once when the Odditron wakes (`surge()`, Game). Nothing is down there
## yet: the UFO is the story's end (HANDOFF).
##
## An overlay over the lake's own water quads (`rects`, MapMeshes.lake_rects) with an additive shader; Slice
## raises the water's own breathing glow by `level()` too.

const EVERY := Vector2(60.0, 150.0)   # s between surges by day (random in this range)
const NIGHT_K := 0.5                  # x that at night
const SURGE_T := 6.0                  # s: up, out, and down again
const RING_T := 4.2                   # s for the ring to reach the shore
const COLOR := Color("#8ffff0")       # cold, a little off the lake's teal
const RIM := Color("#b9a4ff")         # the ring's leading edge, the machine's violet
const LIGHT := 1.4                    # the shore light's energy at the peak
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 centre = vec3(0.0);
uniform float radius = 10.0;
uniform float core = 0.0;     // 0..1 the light under the middle
uniform float ring = 0.0;     // 0..1 how far out the ring has rolled
uniform float ring_a = 0.0;   // its brightness
uniform vec4 col : source_color;
uniform vec4 rim : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(wp.xz - centre.xz) / radius;
	float c = core * exp(-d * d * 7.0);
	float e = (d - ring) * 9.0;
	float r = ring_a * exp(-e * e) * max(0.0, 1.0 - d * 0.5);
	float shimmer = 0.75 + 0.25 * sin(d * 40.0 - TIME * 3.0 + sin(wp.x * 0.7) * 2.0);
	ALBEDO = col.rgb * c * shimmer * 0.7 + rim.rgb * r * 0.6;
	ALPHA = 1.0;
}
"""

## The lake's water for anything that wants to know if a point's in it (Ragdoll floats, Arrows sink): set by
## Slice with the map (empty: no lake).
static var water: Array = []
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
var frenzy := 0.0               # the lake round (Horde.lake_round): 0..1, eased toward frenzy_to; the lake
var frenzy_to := 0.0            # aglow and humming loud all through it, surges one after another (user: "the
var _clock := 0.0               # lake is glowing and humming like crazy")
var _fhum: AudioStreamPlayer3D


static func wet(p: Vector3, inset := 0.0) -> bool:
	for r: Array in water:
		if p.x > float(r[0]) + inset and p.x < float(r[2]) - inset and p.z > float(r[1]) + inset and p.z < float(r[3]) - inset:
			return true
	return false


func setup(rects_: Array) -> LakeGlow:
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
	for r: Array in rects:
		var y := 0.02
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
	_apply(0.0, 0.0, 0.0)


func _next() -> void:
	wait = lerpf(EVERY.x, EVERY.y, float(roll.call())) * (NIGHT_K if night else 1.0)


## A surge now (the Odditron waking; the debug panel).
func surge() -> void:
	if rects.is_empty() or t >= 0.0:
		return
	t = 0.0
	if sfx:
		_hum = sfx.play("lake_hum", centre)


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
	_frenzy_hum()
	if t < 0.0:
		wait -= dt * (1.0 + 8.0 * frenzy)   # in the frenzy, one surge after another
		if wait <= 0.0:
			surge()
		elif frenzy > 0.0:
			_apply(level(), 0.0, 0.0)
		return
	t += dt
	var lv := level()
	var ring := clampf(t / RING_T, 0.0, 1.2)
	var ring_a := sin(clampf(t / RING_T, 0.0, 1.0) * PI) * 0.9
	_apply(lv, ring, ring_a)
	if _hum and is_instance_valid(_hum) and _hum.playing:
		_hum.volume_db = linear_to_db(maxf(0.001, lv)) + float(Sfx.CUES.lake_hum.db) - _hum_falloff()
	if t >= SURGE_T:
		t = -1.0
		_apply(0.0, 0.0, 0.0)
		if _hum and is_instance_valid(_hum) and _hum.stream == _hum_stream():
			_hum.stop()
		_hum = null
		_next()


## The frenzy's own hum, held under everything and heard much further off than a surge's.
func _frenzy_hum() -> void:
	if sfx == null:
		return
	if frenzy <= 0.01:
		if _fhum and is_instance_valid(_fhum):
			_fhum.stop()
		_fhum = null
		return
	if _fhum == null or not is_instance_valid(_fhum) or not _fhum.playing:
		_fhum = sfx.play("lake_hum", centre)
	if _fhum:
		_fhum.volume_db = linear_to_db(maxf(0.001, frenzy)) + float(Sfx.CUES.lake_hum.db) + 4.0 - _hum_falloff() * (1.0 - 0.75 * frenzy)


## Heard near the water only: the falloff from the hunter Sfx gives everything, three times over.
func _hum_falloff() -> float:
	if sfx == null:
		return 0.0
	var d := maxf(0.0, sfx.focus.distance_to(centre) - radius)
	return minf(60.0, d * Sfx.FALLOFF_DB * 3.0)


func _hum_stream() -> AudioStream:
	var l: Array = sfx.streams.get("lake_hum", []) if sfx else []
	return l[0] if not l.is_empty() else null


func _apply(core: float, ring: float, ring_a: float) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("core", core)
	_mat.set_shader_parameter("ring", ring)
	_mat.set_shader_parameter("ring_a", ring_a)
	_light.light_energy = LIGHT * core * (1.0 + 1.5 * frenzy)
	_light.visible = core > 0.01
