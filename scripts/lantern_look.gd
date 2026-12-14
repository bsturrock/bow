class_name LanternLook
extends Node3D

const ROPE := Color("#a89064")
const HAWSER := 0.036
const DRUM_WRAPS := 4
const DRUM_WAIST := 0.36
const DRUM_R := 0.18
const HAWSER_SAG := 0.2
const HAWSER_SPANS := 6
const GLOW := Color(TIME_GLASS)
const GLOW_LIGHT := 0.55
const GLOW_ALPHA := 0.5
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 glow : source_color = vec4(1.0, 0.72, 0.4, 1.0);
uniform float k = 0.0;
uniform float radius = 1.0;
varying vec2 lp;
void vertex() { lp = VERTEX.xz / radius; }
void fragment() {
	float r = clamp(length(lp), 0.0, 1.0);
	ALBEDO = glow.rgb;
	ALPHA = k * pow(1.0 - r, 1.6);
}
"""
const POOL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 glow : source_color = vec4(0.56, 0.85, 0.73, 1.0);
uniform float k = 0.0;
uniform vec3 seeps[8];
uniform int count = 0;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	float deep = -9.0;
	for (int i = 0; i < count; i++) {
		deep = max(deep, seeps[i].z - length(p - seeps[i].xy));
	}
	float water = smoothstep(0.0, 0.16, deep) * (0.6 + 0.4 * smoothstep(0.0, 0.55, deep));
	float halo = exp(-max(0.0, -deep) * 3.4) * smoothstep(-1.2, -0.7, deep);
	float ripple = 0.88 + 0.12 * sin(length(p) * 15.0 - TIME * 2.1) * sin(p.x * 6.0 + TIME * 0.7);
	ALBEDO = glow.rgb;
	ALPHA = k * (0.8 * water * ripple + 0.28 * halo * (1.0 - water));
}
"""
const GLOW_RANGE := 3.4
const GLOW_FADE := 0.6
const POOL_GLOW_R := 2.2
const POOL_LIGHT := 4.6
const POOL_LIGHT_R := 9.0
const POOL_LIGHT_UP := 0.9
const BREATHE_T := 3.6
const POST_X := -1.0
const TIE_Y := 1.35
const SOUNDS := {
	"rope_taken": "lantern_rope_creak", "rope_lowered": "lantern_rope_drop", "hatch_barred": "door_try_locked",
	"lantern_taken": "lantern_lift", "dipped": "lantern_dip", "woken": "lantern_dip", "died": "lantern_die", "put_out": "lantern_die",
	"lamp_caught": "lantern_lamp_catch", "round_lost": "lantern_lamps_out", "chest_taken": "lantern_chest_lift",
	"chest_returned": "lantern_chest_set", "chest_set": "lantern_chest_set", "hung": "lantern_hang",
}
const RING_FULL := EraWorld.LIGHT_R
const RING_LOW := 3.0
const GUTTER := 0.9
const BRONZE := "#66704c"
const BRONZE_DARK := "#4a4a34"
const VERDIGRIS := "#6f9078"
const FLAME := "#fff1c4"
const GLASS_LIT := "#ffd98a"
const GLASS_DARK := "#2c2e26"
const LIGHT_COL := Color("#ffcf8a")
const TIME_GLASS := "#8fd8bb"
const BEAT := 0.12
const EMBER_COL := Color("#d0582a")
const EMBER := Vector2(1.2, 2.8)
const CARRIED_LIGHT := 4.6
const CARRIED_LIGHT_UP := 1.15
const LIGHT_DECAY := 0.9
const BELT_AT := Vector3(-0.23, -0.34, 0.03)
const BELT_ROT := Vector3(0.12, 0.4, -0.1)
const BACK_AT := Vector3(0.0, 0.12, -0.27)
const BACK_ROT := Vector3(0.08, 0.0, 0.0)
const OAK := "#6e4b2f"
const OAK_LID := "#5e4128"
const SHELL := ["#efe4cc", "#e2d4b6", "#f6eee0"]
const CHEST := Vector3(0.58, 0.32, 0.34)
const LID_H := 0.1
const SHAFT_COL := Color("#9fb6c8")
const SHAFT_LIGHT := 1.7
const SHAFT_NIGHT := 0.4
const SHAFT_R := 6.5
const SHAFT_K := 0.05
const SHAFT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.62, 0.71, 0.78, 1.0);
uniform float k = 0.05;
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = k * smoothstep(1.0, 0.3, UV.y) * smoothstep(0.0, 0.25, UV.y) * abs(dot(NORMAL, VIEW));
}
"""
const STEAM := { "colors": "steam", "speed": 0.45, "up": 0.9, "size": [0.06, 0.11], "life": [0.7, 1.4], "grav": -0.9, "drag": 1.8, "spread": 0.6 }
const STEAM_PUFFS := 24
const STEAM_OFF_THE_HOT_GLASS := Vector3(0, 0.22, 0)
const HIP_HEIGHT := Vector3(0, 0.7, 0)
const LAMP_LIGHT := 3.0
const LAMP_REACH := 7.0
const LAMP_CATCH_T := 0.3
const GLASS_CLOUDED := "#4a5246"
const WISP := { "colors": "steam", "speed": 0.2, "up": 0.6, "size": [0.04, 0.09], "life": [1.4, 2.4], "grav": -0.45, "drag": 1.6, "spread": 0.25 }
const WISP_PUFFS := 16
const OUT_HEARD_WITHIN := 6.0
const HOOK_DROP := Vector3(-0.07, -0.44, 0)
const GLASS_UP := Vector3(0, 0.11, 0)
const HOOK_LIGHT := 2.6
const HOOK_REACH := RING_FULL + 0.6
const SWELL := 1.6
const STEADY := 0.8
const REFUSE_T := 1.2
const FLINCH := 0.5

var lantern: Lantern
var sfx: Sfx
var hawser: Node3D
var well_rope: Node3D
var glow_light: OmniLight3D
var glow_disc: MeshInstance3D
var pool_light: OmniLight3D
var pool_disc: MeshInstance3D
var _glow := 0.0
var _pooled := 0.0
var _t := 0.0
var fx: Fx
var on_stone: Node3D
var on_table: Node3D
var carried: Node3D
var worn: Node3D
var hum: AudioStreamPlayer3D
var cistern_rope: Node3D
var shaft_light: OmniLight3D
var shaft_beam: MeshInstance3D
var below := true
var _flame := 0.0
var era: EraWorld
var street: Array[Node3D] = []
var _caught: Array[float] = []
var on_hook: Node3D
var lifted: Node3D
var _refused := -1.0
var on_stand: Node3D
var feast_lamps := 0
var swell := 0.0
var light: DrownedLight
var _hook_glass: ShaderMaterial


func setup(lantern_: Lantern, sfx_: Sfx, era_: EraWorld = null) -> LanternLook:
	lantern = lantern_
	sfx = sfx_
	era = era_
	var d := lantern.data
	if d.has("capstan"):
		hawser = LanternLook.hawser_on_the_drum(d.capstan.at, d.capstan.moors)
		add_child(hawser)
	if d.has("well"):
		_build_well(d.well.at)
	if d.has("lantern"):
		_build_stone(d.lantern.at)
	if d.has("pool"):
		pool_disc = LanternLook.glow_on_water(POOL_GLOW_R, POOL_SHADER)
		var lit_seeps := PackedVector3Array((d.pool.seeps as Array).map(func(s: Array) -> Vector3: return Vector3(s[0], s[1], s[2])))
		var water := pool_disc.material_override as ShaderMaterial
		water.set_shader_parameter("seeps", lit_seeps)
		water.set_shader_parameter("count", lit_seeps.size())
		pool_disc.name = "LightInThePool"
		pool_disc.position = (d.pool.at as Vector3) + Vector3(0, 0.02, 0)
		add_child(pool_disc)
		pool_light = Lamp.omni((d.pool.at as Vector3) + Vector3(0, POOL_LIGHT_UP, 0), GLOW, 0.0, POOL_LIGHT_R, LIGHT_DECAY)
		add_child(pool_light)
	if d.has("rope_below"):
		_build_shaft(d.rope_below.way[0])
	if d.has("chest"):
		on_table = LanternLook.alms_chest()
		on_table.position = d.chest.at
		on_table.rotation.y = 0.08
		add_child(on_table)
	for at: Vector3 in lantern.lamps():
		var lamp := LanternLook.street_lamp()
		lamp.position = at
		add_child(lamp)
		street.append(lamp)
		_caught.append(0.0)
	if d.has("hook"):
		on_hook = LanternLook.old_lantern()
		on_hook.name = "LanternOnTheHook"
		on_hook.position = (d.hook.at as Vector3) + HOOK_DROP
		_hook_glass = Grey.glow(TIME_GLASS).duplicate()
		(on_hook.get_node("Glass") as MeshInstance3D).material_override = _hook_glass
		add_child(on_hook)
		lifted = LanternLook.old_lantern()
		lifted.name = "LanternLifted"
		add_child(lifted)
		lifted.visible = false
	if d.has("stand"):
		on_stand = LanternLook.alms_chest()
		on_stand.name = "AlmsOnTheStand"
		on_stand.position = d.stand.at
		on_stand.rotation.y = -0.05
		add_child(on_stand)
		if era:
			for mi: Node in on_stand.find_children("*", "GeometryInstance3D", true, false):
				era.add_node(mi as GeometryInstance3D, Era.PAST | Era.AFTER)
	hum = AudioStreamPlayer3D.new()
	hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	hum.panning_strength = 0.3
	add_child(hum)
	return self


static func hawser_on_the_drum(capstan: Vector3, mooring: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HawserOnTheCapstan"
	root.position = capstan
	var sh := Shapes.new()
	var st := Shapes.begin()
	for k in DRUM_WRAPS:
		sh.ring(st, Vector3(0, DRUM_WAIST + HAWSER * 2.0 * k, 0), Vector3(0.04, 1, 0.03 * (k % 2)).normalized(), DRUM_R, DRUM_R + HAWSER * 2.0, HAWSER * 1.9,
			ROPE.darkened(0.16 * (k % 2)), 16)
	var to := mooring - capstan
	var side := Vector3(to.z, 0, -to.x).normalized() * (DRUM_R + HAWSER)
	var off := side + Vector3(0, DRUM_WAIST, 0)
	var hangs := func(k: float) -> Vector3: return off.lerp(to, k) - Vector3(0, HAWSER_SAG * 4.0 * k * (1.0 - k), 0)
	for k in HAWSER_SPANS:
		sh.tube(st, hangs.call(float(k) / HAWSER_SPANS), hangs.call(float(k + 1) / HAWSER_SPANS), HAWSER, ROPE.darkened(0.05 * (k % 2)), 7)
	sh.ring(st, to, to.normalized(), 0.02, 0.02 + HAWSER * 2.0, HAWSER * 2.0, ROPE.darkened(0.1), 10)
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	sh.free_root()
	return root


func _build_well(at: Vector3) -> void:
	well_rope = Node3D.new()
	well_rope.name = "WellRope"
	well_rope.position = Vector3(at.x, 0, at.z)
	add_child(well_rope)
	var sh := Shapes.new()
	var st := Shapes.begin()
	for k in 2:
		sh.ring(st, Vector3(POST_X, TIE_Y + 0.05 * k, 0), Vector3(0.06 * k, 1, 0.04).normalized(), 0.115, 0.14, 0.03, ROPE.darkened(0.06 * k), 14)
	var knot := Vector3(POST_X + 0.08, TIE_Y, 0.1)
	var lip := Vector3(-0.55, at.y + 0.025, 0.55)
	sh.ob(st, knot, Vector3(0.07, 0.07, 0.06), Vector3(0.4, 0.3, 0.2), "#7a6646")
	sh.tube(st, knot, lip, 0.02, ROPE, 6)
	sh.tube(st, lip, Vector3(-0.5, at.y - 0.6, 0.5), 0.02, ROPE.darkened(0.1), 6)
	sh.mesh(st, Grey.mat("#ffffff", "", true), well_rope)
	sh.free_root()
	well_rope.visible = false
	glow_disc = LanternLook.glow_on_water(LanternDress.SHAFT_R - 0.04)
	glow_disc.position = Vector3(at.x, at.y + 0.016, at.z)
	add_child(glow_disc)
	glow_light = Lamp.omni(Vector3(at.x, at.y + 0.35, at.z), GLOW, 0.0, GLOW_RANGE, 1.6)
	add_child(glow_light)


static func glow_on_water(radius: float, code := GLOW_SHADER) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("glow", GLOW)
	mat.set_shader_parameter("radius", radius)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	var disc := MeshInstance3D.new()
	disc.mesh = plane
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc


static func _glow_up(disc: MeshInstance3D, lamp: OmniLight3D, energy: float, alpha: float, k: float) -> void:
	lamp.light_energy = energy * k
	lamp.visible = k > 0.0
	disc.visible = k > 0.0
	(disc.material_override as ShaderMaterial).set_shader_parameter("k", alpha * k)


func update(dt: float, night: bool, hunter := Vector3.ZERO, lamps_k := 1.0) -> void:
	_t += dt
	_street_frame(dt, lamps_k)
	_hook_frame(dt)
	if on_stand:
		on_stand.visible = lantern.chest == "returned"
	if hawser:
		hawser.visible = lantern.rope == "capstan"
	if well_rope:
		well_rope.visible = lantern.rope == "tied"
	if cistern_rope:
		cistern_rope.visible = below and lantern.rope == "tied"
	if shaft_light:
		shaft_light.light_energy = SHAFT_NIGHT if night else SHAFT_LIGHT
		shaft_light.visible = below
		shaft_beam.visible = below
	if on_stone:
		on_stone.visible = below and lantern.lamp == "drowned"
	if on_table:
		on_table.visible = below and lantern.chest == "strongroom"
	_flame = move_toward(_flame, 1.0 if lantern.lit() else 0.0, dt / EraWorld.CLOSE_T)
	if carried:
		var e := lantern.ebb()
		var dim := (1.0 - 0.55 * e) * (1.0 - _gutter() * e * 0.6)
		var ember := EMBER.x * (0.75 + 0.25 * sin(_t * 1.7)) if lantern.light == "lantern" else 0.0
		var flinch := 1.0 - 0.8 * flinch()
		_light_up(carried, lerpf(ember, CARRIED_LIGHT * dim * flinch * beat() * Crafting.flicker(_t), _flame), _flame, lerpf(EMBER.y, reach() + 0.4, _flame))
		(carried.get_node("Light") as OmniLight3D).light_color = EMBER_COL.lerp(LIGHT_COL, _flame)
	_hum_frame(hunter)
	var breath := 0.75 + 0.25 * sin(TAU * _t / BREATHE_T)
	if glow_disc:
		_glow = move_toward(_glow, 1.0 if lantern.well_glows(night) else 0.0, dt / GLOW_FADE)
		LanternLook._glow_up(glow_disc, glow_light, GLOW_LIGHT, GLOW_ALPHA, _glow * breath)
	if pool_disc:
		_pooled = move_toward(_pooled, 1.0 if lantern.light == "pool" else 0.0, dt / GLOW_FADE)
		LanternLook._glow_up(pool_disc, pool_light, POOL_LIGHT, 1.0, _pooled * breath if below else 0.0)


func beat() -> float:
	return 1.0 + BEAT * cos(TAU * era.pulse()) if era and era.lit else 1.0


func glowing() -> bool:
	return glow_disc != null and glow_disc.visible


func heard(e: Dictionary, hunter: Vector3) -> void:
	match String(e.kind):
		"round_lost":
			_snuff(hunter)
			return
		"hang_refused", "hang_dark":
			_refused = 0.0
	var cue := String(SOUNDS.get(String(e.kind), ""))
	if cue != "" and sfx:
		sfx.play(cue, e.get("at", hunter))


func reach() -> float:
	var e := lantern.ebb()
	var r := maxf(RING_LOW - GUTTER * 0.5, lerpf(RING_FULL, RING_LOW, e) - GUTTER * e * _gutter())
	return r * (1.0 - FLINCH * flinch())


func flinch() -> float:
	if _refused < 0.0:
		return 0.0
	var k := clampf(_refused / REFUSE_T, 0.0, 1.0)
	return pow(sin(PI * k), 0.6) * (0.7 + 0.3 * sin(_t * 31.0))


func burning(i: int) -> bool:
	if lantern.feast == "on":
		var at := street[i].position
		return i < feast_lamps or not (era and era.lit_at(Vector2(at.x, at.z)))
	return lantern.done() or i < lantern.round


func lamps_alight() -> Array[int]:
	var out: Array[int] = []
	for i in street.size():
		if (street[i].get_node("Light") as Light3D).visible:
			out.append(i)
	return out


func _street_frame(dt: float, lamps_k: float) -> void:
	for i in street.size():
		var on := burning(i)
		var was := _caught[i]
		_caught[i] = move_toward(_caught[i], 1.0 if on else 0.0, dt / LAMP_CATCH_T if on else 1.0)
		if was == 0.0 and on and lantern.feast == "on" and sfx:
			sfx.play(String(SOUNDS.lamp_caught), street[i].position)
		if was == 0.0 and on and fx:
			fx.burst(street[i].position + Vector3(0, -0.2, 0), 6, { "colors": "spark", "speed": 0.6, "up": 0.5, "size": [0.015, 0.03], "life": [0.2, 0.45], "grav": -0.3 })
		var k := _caught[i]
		_light_up(street[i], LAMP_LIGHT * lamps_k * k * Crafting.flicker(_t * 0.7 + i * 1.7), k)


func _snuff(hunter: Vector3) -> void:
	var near := Vector3.INF
	for i in street.size():
		if _caught[i] <= 0.0:
			continue
		var at := street[i].position
		if fx:
			fx.burst(at + Vector3(0, -0.12, 0), WISP_PUFFS, WISP)
		if near == Vector3.INF or at.distance_to(hunter) < near.distance_to(hunter):
			near = at
		_caught[i] = 0.0
	if near != Vector3.INF and sfx:
		sfx.play(String(SOUNDS.round_lost), hunter + (near - hunter).limit_length(OUT_HEARD_WITHIN))


func _hook_frame(dt: float) -> void:
	if on_hook == null:
		return
	var hung := lantern.lamp == "hung"
	on_hook.visible = hung
	var steady := lerpf(Crafting.flicker(_t * 1.1 + 2.0), 1.0, swell * STEADY)
	var given := light.given() if light else 0.0
	var glass := Color(TIME_GLASS).lerp(Color(GLASS_LIT), given)
	_hook_glass.set_shader_parameter("albedo", glass)
	_hook_glass.set_shader_parameter("emissive", glass)
	_light_up(on_hook, HOOK_LIGHT * steady * lerpf(beat(), 1.0, given) * (1.0 + SWELL * swell) if hung else 0.0, 1.0 if hung else 0.0, HOOK_REACH * (1.0 + swell))
	if _refused < 0.0:
		return
	_refused += dt
	var k := clampf(_refused / REFUSE_T, 0.0, 1.0)
	var ok := carried != null and carried.is_inside_tree()
	lifted.visible = ok and k < 1.0
	if carried:
		carried.visible = not lifted.visible
	if ok:
		var up := smoothstep(0.0, 0.4, k) * (1.0 - smoothstep(0.65, 1.0, k))
		lifted.position = carried.global_position.lerp(on_hook.position, up)
		lifted.rotation = Vector3(0, 0.4, 0.3 * sin(_t * 23.0) * up)
		_light_up(lifted, CARRIED_LIGHT * _flame * (1.0 - 0.8 * flinch()) * Crafting.flicker(_t * 3.0), _flame, reach() + 0.4)
	if k >= 1.0:
		_refused = -1.0


func _gutter() -> float:
	return guttering(_t)


static func guttering(t: float) -> float:
	var g := sin(t * 1.9) * sin(t * 3.7 + 1.1) + 0.5 * sin(t * 7.3 + 0.4)
	return clampf(g - 0.2, 0.0, 1.0)


func dress(rig: HunterRig, alive: bool) -> void:
	carried = rig.hold_in_off_hand("old_lantern", lantern.lamp == "carried" and alive, LanternLook.carried_lantern)
	rig.carry("stowed_lantern", lantern.lamp == "stowed" and alive, LanternLook.dark_lantern, BELT_AT, BELT_ROT)
	worn = rig.carry("alms_chest", lantern.chest == "carried" and alive, LanternLook.alms_chest, BACK_AT, BACK_ROT)


static func _light_up(lamp: Node3D, energy: float, lit: float, reach_ := -1.0) -> void:
	var l := lamp.get_node("Light") as OmniLight3D
	l.light_energy = energy
	l.visible = energy > 0.01
	if reach_ > 0.0:
		l.omni_range = reach_
	(lamp.get_node("Flame") as Node3D).visible = lit > 0.5
	(lamp.get_node("Glass") as Node3D).visible = lit > 0.2
	(lamp.get_node("GlassDark") as Node3D).visible = lit <= 0.2


func _hum_frame(hunter: Vector3) -> void:
	if hum.stream == null and sfx and not (sfx.streams.get("lantern_hum", []) as Array).is_empty():
		hum.stream = sfx.streams.lantern_hum[0]
		var w := hum.stream as AudioStreamWAV
		if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	if hum.stream == null:
		return
	var past_is_his := light != null and light.shows_past()
	var on := lantern.lit() or past_is_his
	if on and not hum.playing:
		hum.play()
	elif not on and hum.playing:
		hum.stop()
	hum.global_position = hunter
	var e := light.ebb() if past_is_his else lantern.ebb()
	hum.pitch_scale = 1.0 - 0.22 * e - 0.06 * e * _gutter()
	hum.volume_db = float(Sfx.CUES.lantern_hum.db) - 4.0 * e


func steam(at: Vector3) -> void:
	if fx:
		var lamp := carried.global_position if carried and carried.is_inside_tree() else at + HIP_HEIGHT
		fx.burst(lamp + STEAM_OFF_THE_HOT_GLASS, STEAM_PUFFS, STEAM)


static func old_lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "OldLantern"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.lathe(st, Vector3.ZERO, [[0.0, 0.0], [0.06, 0.0], [0.068, 0.014], [0.056, 0.03], [0.0, 0.03]], Color(BRONZE_DARK), 10)
	for k in 4:
		var d := Vector3(cos(TAU * (k + 0.5) / 4.0), 0, sin(TAU * (k + 0.5) / 4.0))
		var belly := d * 0.098 + Vector3(0, 0.11, 0)
		sh.tube(st, d * 0.058 + Vector3(0, 0.026, 0), belly, 0.008, Color(BRONZE), 5)
		sh.tube(st, belly, d * 0.066 + Vector3(0, 0.204, 0), 0.008, Color(BRONZE), 5)
	sh.lathe(st, Vector3.ZERO, [[0.078, 0.198], [0.074, 0.224], [0.058, 0.248], [0.034, 0.266], [0.014, 0.276], [0.0, 0.28]], Color(VERDIGRIS), 10)
	sh.lathe(st, Vector3.ZERO, [[0.0, 0.198], [0.078, 0.198]], Color(BRONZE_DARK), 10)
	sh.lathe(st, Vector3.ZERO, [[0.0, 0.272], [0.016, 0.276], [0.012, 0.29], [0.0, 0.292]], Color(BRONZE), 8)
	sh.ring(st, Vector3(0, 0.335, 0), Vector3.RIGHT, 0.036, 0.048, 0.012, Color(BRONZE_DARK), 10)
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	var globe := [[0.054, 0.03], [0.078, 0.058], [0.09, 0.11], [0.084, 0.16], [0.064, 0.19], [0.05, 0.198]]
	var gl := Shapes.begin()
	sh.lathe(gl, Vector3.ZERO, globe, Color.WHITE, 12)
	sh.mesh(gl, Grey.glow(TIME_GLASS), root).name = "Glass"
	var gd := Shapes.begin()
	sh.lathe(gd, Vector3.ZERO, globe, Color(GLASS_DARK), 12)
	sh.mesh(gd, Grey.mat("#ffffff", "", true), root).name = "GlassDark"
	var fl := Shapes.begin()
	sh.ob(fl, Vector3(0, 0.105, 0), Vector3(0.02, 0.055, 0.02), Vector3(0, 0.785, 0), "#ffffff")
	sh.mesh(fl, Grey.glow(FLAME), root).name = "Flame"
	sh.free_root()
	var l := Lamp.omni(Vector3(0, 0.13, 0), LIGHT_COL, CARRIED_LIGHT, RING_FULL + 0.6, LIGHT_DECAY)
	l.name = "Light"
	root.add_child(l)
	return root


static func street_lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "RoundLamp"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.ob(st, Vector3(0, -0.02, 0), Vector3(0.014, 0.16, 0.014), Vector3.ZERO, BRONZE_DARK)
	sh.ob(st, Vector3(0, -0.12, 0), Vector3(0.18, 0.05, 0.18), Vector3(0, 0.785, 0), BRONZE)
	sh.ob(st, Vector3(0, -0.098, 0), Vector3(0.1, 0.03, 0.1), Vector3(0, 0.785, 0), VERDIGRIS)
	sh.ob(st, Vector3(0, -0.36, 0), Vector3(0.17, 0.03, 0.17), Vector3.ZERO, BRONZE_DARK)
	for k in 4:
		sh.ob(st, Vector3(0.064 if k & 1 else -0.064, -0.245, 0.064 if k & 2 else -0.064), Vector3(0.016, 0.23, 0.016), Vector3.ZERO, BRONZE)
	sh.ob(st, Vector3(0.07, -0.3, 0.071), Vector3(0.012, 0.05, 0.012), Vector3.ZERO, VERDIGRIS)
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	var gl := Shapes.begin()
	sh.ob(gl, Vector3(0, -0.245, 0), Vector3(0.12, 0.2, 0.12), Vector3.ZERO, "#ffffff")
	sh.mesh(gl, Grey.glow(GLASS_LIT), root).name = "Glass"
	var gd := Shapes.begin()
	sh.ob(gd, Vector3(0, -0.245, 0), Vector3(0.12, 0.2, 0.12), Vector3.ZERO, GLASS_CLOUDED)
	sh.mesh(gd, Grey.mat("#ffffff", "", true), root).name = "GlassDark"
	var fl := Shapes.begin()
	sh.ob(fl, Vector3(0, -0.27, 0), Vector3(0.03, 0.08, 0.03), Vector3(0, 0.785, 0), "#ffffff")
	sh.mesh(fl, Grey.glow(FLAME), root).name = "Flame"
	sh.free_root()
	var l := Lamp.omni(Vector3(0, -0.3, 0), LIGHT_COL, LAMP_LIGHT, LAMP_REACH, 1.3)
	l.name = "Light"
	root.add_child(l)
	return root


static func carried_lantern() -> Node3D:
	var root := LanternLook.old_lantern()
	(root.get_node("Light") as Node3D).position.y += CARRIED_LIGHT_UP
	_light_up(root, 0.0, 0.0)
	return root


static func dark_lantern() -> Node3D:
	var root := LanternLook.old_lantern()
	_light_up(root, 0.0, 0.0)
	return root


static func alms_chest() -> Node3D:
	var root := Node3D.new()
	root.name = "AlmsChest"
	var sh := Shapes.new()
	var st := Shapes.begin()
	var c := CHEST
	var top := c.y + LID_H
	sh.ob(st, Vector3(0, c.y / 2.0, 0), c, Vector3.ZERO, OAK)
	sh.ob(st, Vector3(0, c.y + 0.03, 0), Vector3(c.x + 0.03, 0.06, c.z + 0.03), Vector3.ZERO, OAK_LID)
	sh.ob(st, Vector3(0, top - 0.02, 0), Vector3(c.x + 0.02, 0.04, c.z - 0.1), Vector3.ZERO, OAK_LID)
	for x: float in [-c.x * 0.36, c.x * 0.36]:
		sh.ob(st, Vector3(x, (c.y + 0.06) / 2.0, 0), Vector3(0.045, c.y + 0.072, c.z + 0.044), Vector3.ZERO, ChapelDress.IRON)
		sh.ob(st, Vector3(x, top - 0.02, 0), Vector3(0.045, 0.044, c.z - 0.088), Vector3.ZERO, ChapelDress.IRON)
	sh.ob(st, Vector3(0, c.y - 0.04, c.z / 2.0 + 0.01), Vector3(0.07, 0.1, 0.018), Vector3.ZERO, ChapelDress.IRON)
	for k in 3:
		var yaw := 0.45 * (k - 1)
		var at := Vector3((k - 1) * c.x * 0.3, top + 0.006, 0.03 - 0.05 * (k % 2))
		sh.ob(st, at, Vector3(0.11, 0.014, 0.095), Vector3(0, yaw, 0), SHELL[k])
		sh.ob(st, at + Vector3(0, 0.002, -0.054).rotated(Vector3.UP, yaw), Vector3(0.04, 0.014, 0.022), Vector3(0, yaw, 0), SHELL[(k + 1) % 3])
		for r in 5:
			sh.ob(st, at + Vector3(-0.04 + r * 0.02, 0.008, 0.006).rotated(Vector3.UP, yaw), Vector3(0.007, 0.003, 0.085),
				Vector3(0, yaw + (r - 2) * 0.22, 0), "#a8987a")
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	sh.free_root()
	return root


func _build_stone(at: Vector3) -> void:
	on_stone = LanternLook.dark_lantern()
	on_stone.name = "LanternOnItsStone"
	on_stone.position = at
	on_stone.rotation.y = 0.5
	add_child(on_stone)
	var sh := Shapes.new()
	var st := Shapes.begin()
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		sh.ob(st, Vector3(cos(a) * 0.072, 0.11 - 0.02 * (k % 2), sin(a) * 0.072), Vector3(0.008, 0.16, 0.008), Vector3(0, -a, 0), "#a9c2c4")
	sh.mesh(st, Grey.mat("#ffffff", "", true), on_stone).name = "Sheen"
	sh.free_root()


func _build_shaft(top: Vector3) -> void:
	var sh_code := Shader.new()
	sh_code.code = SHAFT_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh_code
	m.set_shader_parameter("k", SHAFT_K)
	var cyl := CylinderMesh.new()
	cyl.top_radius = LanternDress.SHAFT_R - 0.05
	cyl.bottom_radius = LanternDress.SHAFT_R + 0.25
	cyl.height = top.y
	cyl.radial_segments = 12
	cyl.cap_top = false
	cyl.cap_bottom = false
	shaft_beam = MeshInstance3D.new()
	shaft_beam.name = "ShaftBeam"
	shaft_beam.mesh = cyl
	shaft_beam.material_override = m
	shaft_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft_beam.position = Vector3(top.x - 0.25, top.y / 2.0, top.z - 0.2)
	add_child(shaft_beam)
	shaft_light = Lamp.omni(Vector3(top.x - 0.25, top.y - 0.3, top.z - 0.2), SHAFT_COL, SHAFT_LIGHT, SHAFT_R, LIGHT_DECAY)
	shaft_light.name = "ShaftLight"
	add_child(shaft_light)
	cistern_rope = Node3D.new()
	cistern_rope.name = "CisternRope"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.tube(st, top, Vector3(top.x + 0.05, 0.12, top.z + 0.04), 0.02, ROPE.darkened(0.1), 6)
	for k in 3:
		sh.ring(st, Vector3(top.x + 0.18, 0.09 + 0.025 * k, top.z + 0.16), Vector3(0.05 * k, 1, 0.03).normalized(), 0.1 + 0.02 * k, 0.13 + 0.02 * k, 0.026,
			ROPE.darkened(0.06 * k), 12)
	sh.mesh(st, Grey.mat("#ffffff", "", true), cistern_rope)
	sh.free_root()
	cistern_rope.visible = false
	add_child(cistern_rope)
