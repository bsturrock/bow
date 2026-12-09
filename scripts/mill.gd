class_name Mill
extends Node3D

const REACH := 1.0
const TURN := 0.55
const SPIN_UP := 0.25
const STRAIN_EVERY := 3.2
const GATE_UP := 1.3
const GATE_T := 2.2
const DRAIN_T := 6.0
const POND_COL := Color("#26363a")
const POND_FULL := 0.09
const LOG_R := 0.5
const SPARK_SPEED := 22.0
const WOOD := "#4a3826"
const WOOD_LIT := "#6a5236"
const IRON := "#2b2a28"
const STONE := "#77736a"
const LEATHER := "#3a2418"
const FLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float flow = 0.0;
uniform vec4 foam : source_color = vec4(0.78, 0.86, 0.88, 1.0);
uniform vec4 deep : source_color = vec4(0.10, 0.22, 0.25, 1.0);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = TIME * 2.6;
	// long streaks stretched along the flow, two layers at different speeds
	float a = noise(vec2((wp.x + t) * 0.6, wp.z * 3.2));
	float b = noise(vec2((wp.x + t * 1.7) * 1.3, wp.z * 6.0 + 7.0));
	float streak = smoothstep(0.62, 0.9, a * 0.6 + b * 0.55);
	float body = noise(vec2((wp.x + t * 0.8) * 0.35, wp.z * 1.2)) * 0.5;
	ALBEDO = mix(deep.rgb, foam.rgb, streak);
	ALPHA = flow * clamp(streak * 0.75 + body * 0.22, 0.0, 1.0);
}
"""

var data := {}
var has_key := false
var key_taken := false
var sluice_open := false
var stone_out := false
var log_out := false
var belted := false
var hatch_open := false
var events: Array = []
var sfx: Sfx
var fx: Fx
var has_shovel: Callable = func() -> bool: return false
var hunter := Vector3.ZERO

var angle := 0.0
var spin := 0.0
var _gate := 0.0
var _strain_t := 0.0
var _rock_t := -1.0
var _was_turning := false
var _was_powered := false
var _spark := -1.0
var _cable_len := 0.0
var _log_v := Vector3.ZERO
var _log_at := Vector3.ZERO
var _log_t := -1.0
var _run: AudioStreamPlayer3D
var _run_t := 0.0

var shapes := Shapes.new()
var wheel_n: Node3D
var pulley_n: Node3D
var engine_pulley_n: Node3D
var gate_n: Node3D
var hatch_n: Node3D
var lever_n: Node3D
var _hatch := 0.0
var pipe_glow: Array = []
var _flow_d := -1.0
var handwheel_n: Node3D
var chain_n: Node3D
var key_n: Node3D
var key_known := false
var stone_n: Node3D
var log_n: Node3D
var belt_off_n: Node3D
var belt_on_n: Node3D
var needle_n: Node3D
var glow: OmniLight3D
var flow_mat: ShaderMaterial
var pond_n: MeshInstance3D
var dry_mat: StandardMaterial3D
var pond_mat: StandardMaterial3D
var _drain := 0.0


func setup(quest: Dictionary, sfx_: Sfx, fx_: Fx = null, look := true) -> Mill:
	data = quest.get("mill", {})
	sfx = sfx_
	fx = fx_
	if not data.is_empty():
		var tops: Array = data.tops
		for i in range(1, tops.size()):
			_cable_len += (tops[i] as Vector3).distance_to(tops[i - 1])
		if look:
			_build()
	return self


func turning() -> bool:
	return sluice_open and hatch_open and stone_out and log_out


func powered() -> bool:
	return turning() and belted


func drained() -> bool:
	return _drain >= 1.0


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	var k: Dictionary = data.get("key", {})
	if not k.is_empty() and not key_taken and Quests._to_rect(k.rect, pos) < REACH:
		return { "prompt": "TAKE THE FERRYMAN'S KEY" if String(k.get("on", "")) == "ferryman" else "TAKE THE KEY", "use": take_key, "ok": true }
	if not sluice_open and Quests._to_rect(data.sluice.rect, pos) < REACH:
		if has_key or k.is_empty():
			return { "prompt": "UNLOCK THE FLOODGATE", "use": open_sluice, "ok": true }
		return { "prompt": "CHAINED SHUT  ·  A CRANE IS STAMPED ON THE LOCK", "use": chained, "ok": false }
	if not stone_out and Quests._to_rect(data.stone.rect, pos) < REACH:
		if has_shovel.call():
			return { "prompt": "PRISE OUT THE STONE", "use": prise, "ok": true }
		return { "prompt": "A STONE IS WEDGED IN THE PULLEY", "use": wedged, "ok": false }
	var ht: Dictionary = data.get("hatch", {})
	if not hatch_open and not ht.is_empty() and Quests._to_rect(ht.rect, pos) < REACH:
		if sluice_open:
			return { "prompt": "PULL THE LEVER  ·  WATER ONTO THE WHEEL", "use": open_hatch, "ok": true }
		return { "prompt": "THE RACE IS DRY", "use": dry, "ok": false }
	if not belted and Quests._to_rect(data.engine_rect, pos) < REACH:
		return { "prompt": "LOOP ON THE BELT", "use": fit_belt, "ok": true }
	return {}


func take_key() -> void:
	if key_taken:
		return
	key_taken = true
	has_key = true
	_sound("key_pickup", data.key.at)
	events.append({ "kind": "key", "popup": "AN IRON KEY" })


func chained() -> void:
	_sound("lift_clunk", data.sluice.at)
	events.append({ "kind": "chained", "popup": "CHAINED AND LOCKED", "color": Hud.REFUSED })


func open_sluice() -> void:
	if sluice_open or (not has_key and not (data.get("key", {}) as Dictionary).is_empty()):
		return
	sluice_open = true
	has_key = false
	if chain_n:
		chain_n.visible = false
	_sound("sluice_open", data.sluice.at)
	events.append({ "kind": "sluice", "popup": "THE FLOODGATE OPENS" })
	_check()


func dry() -> void:
	_sound("lift_clunk", data.hatch.at)
	events.append({ "kind": "dry", "popup": "NOTHING COMES  ·  THE RACE IS DRY", "color": Hud.REFUSED })


func open_hatch() -> void:
	if hatch_open or not sluice_open:
		return
	hatch_open = true
	_sound("sluice_open", data.hatch.at)
	events.append({ "kind": "hatch", "popup": "THE RACE TURNS ONTO THE WHEEL" })
	_check()


func wedged() -> void:
	_sound("shrine_click", data.stone.at)
	events.append({ "kind": "wedged", "popup": "IT WON'T BUDGE BY HAND", "color": Hud.REFUSED })


func prise() -> void:
	if stone_out or not has_shovel.call():
		return
	stone_out = true
	_sound("stone_prise", data.stone.at)
	if fx:
		fx.burst(data.stone.at, 18, { "colors": "smoke", "speed": 2.0, "up": 1.0, "size": [0.03, 0.08], "life": [0.4, 0.9], "grav": 6.0 })
	if stone_n:
		stone_n.visible = false
	events.append({ "kind": "stone", "popup": "THE STONE COMES FREE", "shake": 0.1 })
	_check()


func _build_pond() -> void:
	var pd: Dictionary = data.get("pond", {})
	if pd.is_empty():
		return
	var r: Array = pd.rect
	pond_mat = StandardMaterial3D.new()
	pond_mat.albedo_color = Color(POND_COL, 0.94)
	pond_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pond_mat.roughness = 0.15
	pond_mat.metallic_specular = 0.7
	var pm := PlaneMesh.new()
	pm.size = Vector2(float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
	pond_n = MeshInstance3D.new()
	pond_n.mesh = pm
	pond_n.material_override = pond_mat
	pond_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pond_n.position = Vector3((float(r[0]) + float(r[2])) / 2.0, POND_FULL, (float(r[1]) + float(r[3])) / 2.0)
	add_child(pond_n)


func log_under(o: Vector3, e: Vector3) -> Vector3:
	if log_out or data.is_empty():
		return Vector3.INF
	var c := Geometry3D.get_closest_points_between_segments(o, e, data.log.a, data.log.b)
	return c[1] if (c[0] as Vector3).distance_to(c[1]) < LOG_R * 1.6 else Vector3.INF


func shot(p0: Vector3, p1: Vector3) -> bool:
	if log_out or data.is_empty():
		return false
	var a: Vector3 = data.log.a
	var b: Vector3 = data.log.b
	var d := _seg_seg(p0, p1, a, b)
	if d > LOG_R:
		return false
	log_out = true
	_sound("log_break", (a + b) / 2.0)
	if fx:
		fx.burst((a + b) / 2.0, 30, { "colors": "leaf", "speed": 3.0, "up": 1.5, "size": [0.04, 0.1], "life": [0.6, 1.4], "grav": 5.0, "drag": 2.0 })
	_log_v = Vector3(-1.2, 1.5, 0.6)
	_log_t = 0.0
	events.append({ "kind": "log", "popup": "THE LOG BREAKS FREE" })
	_check()
	return true


func fit_belt() -> void:
	if belted:
		return
	belted = true
	_sound("lift_fit", data.engine_pulley)
	if belt_off_n:
		belt_off_n.visible = false
		belt_on_n.visible = true
	events.append({ "kind": "belt", "popup": "THE BELT IS ON" })
	_check()


func run() -> void:
	key_taken = true
	has_key = false
	sluice_open = true
	hatch_open = true
	stone_out = true
	log_out = true
	belted = true
	_drain = 1.0
	if stone_n:
		stone_n.visible = false
		log_n.visible = false
		chain_n.visible = false
		belt_off_n.visible = false
		belt_on_n.visible = true
	_check()


func _check() -> void:
	if turning() and not _was_turning:
		_was_turning = true
		events.append({ "kind": "turning", "popup": "THE WHEEL TURNS" })
	if powered() and not _was_powered:
		_was_powered = true
		_spark = 0.0
		_sound("power_on", data.engine)
		events.append({ "kind": "powered", "popup": "THE ENGINE WAKES", "color": Hud.POWER, "shake": 0.2 })


func update(dt: float) -> void:
	if data.is_empty():
		return
	if turning():
		spin = move_toward(spin, TURN, SPIN_UP * dt)
	else:
		spin = 0.0
		if sluice_open and hatch_open:
			_strain_t -= dt
			if _strain_t <= 0.0:
				_strain_t = STRAIN_EVERY
				_rock_t = 0.0
				if hunter.distance_to(data.wheel) < 30.0:
					_sound("wheel_strain", data.wheel)
				events.append({ "kind": "strain" })
	angle += spin * dt
	var rock := 0.0
	if _rock_t >= 0.0:
		_rock_t += dt
		rock = 0.06 * sin(_rock_t * 14.0) * exp(-_rock_t * 2.5)
		if _rock_t > 1.6:
			_rock_t = -1.0
	_gate = move_toward(_gate, 1.0 if sluice_open else 0.0, dt / GATE_T)
	_hatch = move_toward(_hatch, 1.0 if hatch_open else 0.0, dt / 1.2)
	if hatch_n:
		hatch_n.position.y = _hatch * 0.9
		lever_n.rotation.z = lerpf(0.55, -0.55, _hatch)
	if sluice_open and _drain < 1.0:
		_drain = move_toward(_drain, 1.0, dt / DRAIN_T)
		if _drain >= 1.0:
			events.append({ "kind": "drained", "popup": "THE POND RUNS DRY" })
	if pond_n:
		var pd: Dictionary = data.pond
		pond_n.position.y = lerpf(POND_FULL, -float(pd.deep) + 0.02, 1.0 - (1.0 - _drain) * (1.0 - _drain))
		pond_n.visible = _drain < 1.0
		pond_mat.albedo_color.a = lerpf(0.94, 0.3, _drain)
	if flow_mat:
		flow_mat.set_shader_parameter("flow", _gate)
	if dry_mat:
		dry_mat.albedo_color.a = 0.93 * (1.0 - _gate)
	if key_n:
		key_n.visible = not key_taken and key_known
	if wheel_n:
		wheel_n.rotation.x = angle + rock
		pulley_n.rotation.x = angle * 5.4 + rock * 5.4
		if belted:
			engine_pulley_n.rotation.z = -angle * 14.0
		gate_n.position.y = _gate * GATE_UP
		handwheel_n.rotation.y = _gate * TAU * 3.0
		needle_n.rotation.z = lerpf(0.6, -0.9, clampf(spin / TURN, 0.0, 1.0) if belted else 0.0)
		glow.visible = powered()
		if glow.visible:
			glow.light_energy = 0.6 + 0.25 * sin(_run_t * 31.0) * sin(_run_t * 7.0)
		if (log_n as Node3D).visible and _log_t < 0.0 and _rock_t >= 0.0:
			log_n.position = _log_at + Vector3(0, rock * 2.0, 0)
	_fall_log(dt)
	_water(dt)
	_power_run(dt)
	_pipes(dt)
	_sound_run(dt)


func _fall_log(dt: float) -> void:
	if _log_t < 0.0 or log_n == null:
		return
	_log_t += dt
	var p := log_n.position
	if log_n.global_position.y > LakeGlow.SURFACE + 0.3:
		_log_v.y -= 9.8 * dt
		log_n.rotation.z += 2.0 * dt
	else:
		if _log_v.y < -1.0:
			_sound("lurker_splash", log_n.global_position)
			if fx:
				fx.burst(log_n.global_position, 40, { "colors": "smoke", "speed": 3.0, "up": 3.0, "size": [0.06, 0.14], "life": [0.4, 0.9], "grav": 8.0 })
		_log_v = Vector3(-0.8, 0, 0)
		log_n.scale = Vector3.ONE * maxf(0.01, 1.0 - maxf(0.0, _log_t - 3.0) / 2.0)
	log_n.position = p + _log_v * dt
	if _log_t > 5.0:
		log_n.visible = false
		_log_t = -1.0


func _water(dt: float) -> void:
	if fx == null:
		return
	var race: Array = data.sluice.get("race", data.race)
	var out_x: float = data.sluice.out_x
	var foam := Color(0.85, 0.9, 0.92, 0.6)
	if not sluice_open:
		if randf() < 0.12 and hunter.distance_to(data.sluice.at) < 25.0:
			fx.spawn(Vector3(out_x, 0.0, randf_range(race[0] + 0.6, race[1] - 0.6)), Vector3(-randf_range(0.6, 1.2), randf_range(0.05, 0.2), 0),
				randf_range(0.03, 0.05), randf_range(0.3, 0.5), foam, 4.0, 1.5)
		return
	var head := 1.0 - 0.6 * _drain
	for k in 2:
		if randf() < 0.9 * _gate * head:
			fx.spawn(Vector3(out_x - 0.1, randf_range(0.0, 0.3), randf_range(race[0] + 0.2, race[1] - 0.2)), Vector3(-randf_range(2.5, 4.5), randf_range(0.3, 1.2), randf_range(-0.3, 0.3)),
				randf_range(0.07, 0.14), randf_range(0.5, 0.9), foam, 4.0, 1.5)
	var pd: Dictionary = data.get("pond", {})
	if not pd.is_empty() and _drain < 1.0 and randf() < 0.5:
		var r: Array = pd.rect
		var p := Vector3(randf_range(float(r[0]) + 0.3, float(r[2]) - 0.3), (pond_n.position.y if pond_n else 0.0) + 0.03, randf_range(float(r[1]) + 0.3, float(r[3]) - 0.3))
		var to := Vector3(data.sluice.gate_x, p.y, (race[0] + race[1]) / 2.0) - p
		fx.spawn(p, to.normalized() * randf_range(0.8, 1.6), randf_range(0.04, 0.07), randf_range(0.8, 1.4), Color(0.7, 0.78, 0.8, 0.5), 0.0, 0.5)
	race = data.race
	if spin > 0.1 and randf() < 0.7:
		var w: Vector3 = data.wheel
		fx.spawn(Vector3(w.x + randf_range(-0.5, 0.5), 0.05, randf_range(race[0] + 0.3, race[1] - 0.3)), Vector3(randf_range(-1.0, 1.0), randf_range(1.0, 2.2), 0),
			randf_range(0.05, 0.11), randf_range(0.4, 0.7), Color(0.85, 0.9, 0.92, 0.6), 6.0, 1.5)


func _power_run(dt: float) -> void:
	if not powered():
		return
	var tops: Array = data.tops
	var organ: Array = data.organ
	if _spark >= 0.0:
		var was := _spark
		_spark += SPARK_SPEED * dt
		var d := 0.0
		for i in tops.size():
			if i > 0:
				d += (tops[i] as Vector3).distance_to(tops[i - 1])
			if d > was and d <= _spark:
				_zap(tops[i], 14)
				if i == 10 and not organ.is_empty():
					for p: Vector3 in organ:
						_zap(p, 8)
		if _spark > _cable_len:
			_spark = -1.0
	elif randf() < dt * 0.6 and fx:
		_zap(tops[randi() % tops.size()], 5)


func _zap(at: Vector3, n: int) -> void:
	if fx == null:
		return
	for k in n:
		fx.spawn(at, Gore.rand_dir() * randf_range(1.0, 3.5), randf_range(0.02, 0.05), randf_range(0.15, 0.4), Color(0.55, 0.9, 1.0), 6.0, 2.0)
	if n > 6:
		fx.flash(at, Color(0.55, 0.85, 1.0), 2.0, 0.25, 5.0)


func _sound_run(dt: float) -> void:
	_run_t += dt
	if sfx == null or not turning():
		if _run and _run.playing:
			_run.stop()
		return
	if _run == null:
		var l: Array = sfx.streams.get("mill_run", [])
		if l.is_empty():
			return
		_run = AudioStreamPlayer3D.new()
		_run.stream = l[0]
		if _run.stream is AudioStreamWAV and (_run.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
			(_run.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(_run.stream as AudioStreamWAV).loop_end = (_run.stream as AudioStreamWAV).data.size() / 2
		_run.unit_size = 4.0
		_run.max_distance = 40.0
		_run.pitch_scale = float(Sfx.CUES.mill_run.get("pitch", 1.0))
		add_child(_run)
		_run.global_position = (data.wheel as Vector3).lerp(data.engine, 0.5)
	if not _run.playing:
		_run.play()
	_run.volume_db = float(Sfx.CUES.mill_run.db) + linear_to_db(maxf(0.01, spin / TURN)) + (0.0 if belted else -4.0)
	if spin > 0.2 and fmod(_run_t, 1.4) < dt and hunter.distance_to(data.wheel) < 25.0:
		_sound("wheel_creak", data.wheel)


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


static func _seg_seg(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var c := Geometry3D.get_closest_points_between_segments(p1, q1, p2, q2)
	return (c[0] as Vector3).distance_to(c[1])


func _vc() -> ShaderMaterial:
	return Grey.mat("#ffffff", "", true)


func _node(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	return n


func _build() -> void:
	var r: float = data.radius
	wheel_n = _node(data.wheel)
	var st := Shapes.begin()
	for sx: float in [-0.45, 0.45]:
		shapes.ring(st, Vector3(sx, 0, 0), Vector3(1, 0, 0), r - 0.3, r, 0.12, Color(WOOD), 32)
		shapes.ring(st, Vector3(sx, 0, 0), Vector3(1, 0, 0), 1.0, 1.2, 0.1, Color(WOOD), 20)
		for k in 8:
			var a := TAU * k / 8.0
			var dir := Vector3(0, cos(a), sin(a))
			shapes.tube(st, Vector3(sx, 0, 0) + dir * 0.3, Vector3(sx, 0, 0) + dir * (r - 0.2), 0.06, Color(WOOD), 6)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		shapes.ob(st, Vector3(0, cos(a), sin(a)) * (r - 0.3), Vector3(1.02, 0.75, 0.06), Vector3(a, 0, 0), WOOD_LIT if k % 2 == 0 else WOOD)
	shapes.tube(st, Vector3(-0.65, 0, 0), Vector3(0.65, 0, 0), 0.32, Color("#3a2c1e"), 12)
	shapes.mesh(st, _vc(), wheel_n)
	var ax: Vector3 = data.axle
	var px: Vector3 = data.pulley
	var w: Vector3 = data.wheel
	var axle := _node(Vector3.ZERO)
	st = Shapes.begin()
	shapes.tube(st, Vector3(w.x, w.y, w.z), Vector3(px.x + 0.2, ax.y, ax.z), 0.12, Color(WOOD), 10)
	shapes.mesh(st, _vc(), axle)
	pulley_n = _node(px)
	st = Shapes.begin()
	shapes.ring(st, Vector3.ZERO, Vector3(1, 0, 0), 0.5, 0.65, 0.22, Color("#5a4430"), 20)
	for k in 6:
		var a := TAU * k / 6.0
		shapes.ob(st, Vector3(0, cos(a), sin(a)) * 0.3, Vector3(0.1, 0.55, 0.08), Vector3(a, 0, 0), "#5a4430")
	shapes.mesh(st, _vc(), pulley_n)
	stone_n = _node(data.stone.at)
	st = Shapes.begin()
	shapes.ob(st, Vector3(0, 0, 0), Vector3(0.5, 0.42, 0.55), Vector3(0.3, 0.5, 0.2), STONE)
	shapes.ob(st, Vector3(0.12, 0.12, 0.08), Vector3(0.3, 0.3, 0.3), Vector3(0.1, 1.1, 0.5), "#8a867c")
	shapes.mesh(st, _vc(), stone_n)
	var la: Vector3 = data.log.a
	var lb: Vector3 = data.log.b
	log_n = _node((la + lb) / 2.0 + Vector3(0, 0.12, 0))
	_log_at = log_n.position
	st = Shapes.begin()
	var half := (lb - la) / 2.0 * 1.1
	var bark := Color("#9a917c")
	shapes.tube(st, -half, half, 0.24, bark, 10)
	shapes.ring(st, half, half.normalized(), 0.0, 0.2, 0.02, Color("#d8c9a0"), 10)
	shapes.ring(st, -half, -half.normalized(), 0.0, 0.2, 0.02, Color("#d8c9a0"), 10)
	var twigs := [[-0.35, Vector3(0, 0.7, 0.3)], [0.15, Vector3(0.1, 0.6, -0.45)], [0.55, Vector3(-0.1, 0.75, 0.2)], [-0.7, Vector3(0.05, 0.4, -0.5)]]
	for tw: Array in twigs:
		var base := half * float(tw[0])
		var tip: Vector3 = base + tw[1]
		shapes.tube(st, base, tip, 0.05, bark.darkened(0.2), 6)
		for k in 3:
			shapes.ob(st, tip + Vector3(randf_range(-0.15, 0.15), randf_range(-0.05, 0.12), randf_range(-0.15, 0.15)),
				Vector3(0.28, 0.08, 0.22), Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5)), ["#5f8a3a", "#7aa04a", "#4e7232"][k])
	shapes.mesh(st, _vc(), log_n)
	engine_pulley_n = _node(data.engine_pulley)
	st = Shapes.begin()
	shapes.ring(st, Vector3.ZERO, Vector3(0, 0, 1), 0.06, 0.25, 0.1, Color("#5a4430"), 14)
	shapes.ob(st, Vector3(0, 0.12, 0.06), Vector3(0.05, 0.14, 0.02), Vector3.ZERO, "#8a7040")
	shapes.mesh(st, _vc(), engine_pulley_n)
	needle_n = _node(data.dial + Vector3(0, 0, 0.012))
	st = Shapes.begin()
	shapes.ob(st, Vector3(0, 0.05, 0), Vector3(0.012, 0.1, 0.008), Vector3.ZERO, "#b03a2a")
	shapes.mesh(st, _vc(), needle_n)
	belt_off_n = _node(data.belt)
	st = Shapes.begin()
	for k in 9:
		var a := TAU * k / 9.0
		shapes.ob(st, Vector3(cos(a) * 0.45, 0, sin(a) * 0.3), Vector3(0.14, 0.015, 0.35), Vector3(0, a + PI / 2.0, 0), LEATHER)
	shapes.mesh(st, _vc(), belt_off_n)
	belt_on_n = _node(Vector3.ZERO)
	st = Shapes.begin()
	var ep: Vector3 = data.engine_pulley
	shapes.tube(st, px + Vector3(0, 0.65, 0), ep + Vector3(0, 0.25, 0), 0.035, Color(LEATHER), 6)
	shapes.tube(st, px + Vector3(0, -0.4, 0.45), ep + Vector3(0, -0.25, 0), 0.035, Color(LEATHER), 6)
	shapes.mesh(st, _vc(), belt_on_n)
	belt_on_n.visible = false
	var race: Array = data.sluice.get("race", data.race)
	var gx: float = data.sluice.gate_x
	var hwp: Vector3 = data.sluice.get("wheel", Vector3(gx - 0.35, 1.55, race[1] - 0.6))
	var frame := _node(Vector3.ZERO)
	st = Shapes.begin()
	for z: float in [race[0] + 0.1, race[1] - 0.1]:
		shapes.ob(st, Vector3(gx, 1.0, z), Vector3(0.22, 2.8, 0.22), Vector3.ZERO, WOOD)
	shapes.ob(st, Vector3(gx, 2.45, (race[0] + race[1]) / 2.0), Vector3(0.24, 0.24, race[1] - race[0]), Vector3.ZERO, WOOD)
	shapes.ob(st, Vector3(hwp.x, 0.5, hwp.z), Vector3(0.12, 1.0, 0.12), Vector3.ZERO, IRON)
	shapes.tube(st, Vector3(hwp.x, 1.5, hwp.z), Vector3(gx, 2.3, (race[0] + race[1]) / 2.0), 0.03, Color(IRON), 5)
	shapes.mesh(st, _vc(), frame)
	gate_n = _node(Vector3.ZERO)
	st = Shapes.begin()
	shapes.ob(st, Vector3(gx, 0.25, (race[0] + race[1]) / 2.0), Vector3(0.1, 1.3, race[1] - race[0] - 0.4), Vector3.ZERO, "#5a4632")
	for k in 4:
		shapes.ob(st, Vector3(gx - 0.06, -0.2 + k * 0.32, (race[0] + race[1]) / 2.0), Vector3(0.03, 0.05, race[1] - race[0] - 0.4), Vector3.ZERO, "#3e3020")
	shapes.ob(st, Vector3(gx, 1.6, (race[0] + race[1]) / 2.0), Vector3(0.06, 1.6, 0.06), Vector3.ZERO, IRON)
	shapes.mesh(st, _vc(), gate_n)
	_build_hatch()
	_build_pipes()
	handwheel_n = _node(hwp)
	st = Shapes.begin()
	shapes.ring(st, Vector3.ZERO, Vector3(0, 1, 0), 0.28, 0.34, 0.04, Color(IRON), 16)
	for k in 3:
		var a := TAU * k / 6.0
		shapes.ob(st, Vector3.ZERO, Vector3(0.62, 0.03, 0.03), Vector3(0, a, 0), IRON)
	shapes.mesh(st, _vc(), handwheel_n)
	chain_n = _node(Vector3(hwp.x, 0, hwp.z))
	st = Shapes.begin()
	for k in 8:
		var a := TAU * k / 8.0
		shapes.ring(st, Vector3(cos(a) * 0.2, 1.3 + sin(a * 2.0) * 0.03 - k * 0.02, sin(a) * 0.2), Vector3(cos(a + 1.0), 0.3, sin(a + 1.0)).normalized(),
			0.025, 0.05, 0.015, Color("#3a3a3c"), 8)
	for k in 4:
		shapes.ring(st, Vector3(0.08, 1.45 - k * 0.07, 0.08), Vector3(1, 0, 0) if k % 2 == 0 else Vector3(0, 0, 1), 0.025, 0.05, 0.015, Color("#3a3a3c"), 8)
	shapes.ob(st, Vector3(0.1, 1.02, 0.1), Vector3(0.12, 0.13, 0.05), Vector3(0, 0.6, 0), "#6a5a30")
	var face := Vector3(0.1, 1.02, 0.1) + Vector3(0, 0, 0.028).rotated(Vector3.UP, 0.6)
	for seg: Array in [[Vector3(-0.012, -0.045, 0), Vector3(-0.008, -0.01, 0)], [Vector3(0.006, -0.045, 0), Vector3(0.0, -0.01, 0)],
			[Vector3(-0.03, 0.0, 0), Vector3(0.015, -0.005, 0)], [Vector3(0.015, -0.005, 0), Vector3(0.022, 0.04, 0)], [Vector3(0.022, 0.04, 0), Vector3(0.045, 0.035, 0)]]:
		shapes.tube(st, face + (seg[0] as Vector3).rotated(Vector3.UP, 0.6), face + (seg[1] as Vector3).rotated(Vector3.UP, 0.6), 0.004, Color("#2a2418"), 4)
	shapes.ring(st, Vector3(0.1, 1.11, 0.1), Vector3(0, 0, 1).rotated(Vector3.UP, 0.6), 0.03, 0.05, 0.015, Color("#5a5a5c"), 8)
	shapes.mesh(st, _vc(), chain_n)
	var kd: Dictionary = data.get("key", {})
	if not kd.is_empty():
		key_n = _node(kd.at)
		st = Shapes.begin()
		shapes.ring(st, Vector3(0, 0.02, 0), Vector3.UP, 0.05, 0.07, 0.02, Color("#5a5650"), 12)
		shapes.ob(st, Vector3(0.14, 0.02, 0), Vector3(0.18, 0.025, 0.025), Vector3.ZERO, "#4a4844")
		shapes.ob(st, Vector3(0.21, 0.02, 0.03), Vector3(0.04, 0.025, 0.06), Vector3.ZERO, "#4a4844")
		shapes.mesh(st, _vc(), key_n)
		key_n.visible = false
	_build_pond()
	var mb := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var rx: Array = [float(data.race_x[0]), maxf(float(data.race_x[1]), gx)]
	pm.size = Vector2(float(rx[1]) - float(rx[0]), float(race[1]) - float(race[0]))
	mb.mesh = pm
	mb.position = Vector3((float(rx[0]) + float(rx[1])) / 2.0, -0.07, (float(race[0]) + float(race[1])) / 2.0)
	flow_mat = ShaderMaterial.new()
	flow_mat.shader = Shader.new()
	flow_mat.shader.code = FLOW_SHADER
	mb.material_override = flow_mat
	mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mb)
	var dry := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = pm.size
	dry.mesh = dm
	dry.position = mb.position + Vector3(0, 0.005, 0)
	dry_mat = StandardMaterial3D.new()
	dry_mat.albedo_color = Color("#3a3226")
	dry_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dry_mat.roughness = 0.95
	dry.material_override = dry_mat
	dry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dry)
	glow = OmniLight3D.new()
	glow.light_color = Color("#8fd8ff")
	glow.omni_range = 4.0
	glow.shadow_enabled = false
	glow.position = data.engine + Vector3(0, 1.4, 0)
	glow.visible = false
	add_child(glow)
	shapes.free_root()


func _build_hatch() -> void:
	var h: Dictionary = data.get("hatch", {})
	if h.is_empty():
		return
	var bx: float = h.board_x
	var r: Array = h.race
	var mz := (float(r[0]) + float(r[1])) / 2.0
	var wz := float(r[1]) - float(r[0])
	var st := Shapes.begin()
	for z: float in [float(r[0]) + 0.08, float(r[1]) - 0.08]:
		shapes.ob(st, Vector3(bx, 0.35, z), Vector3(0.16, 1.5, 0.1), Vector3.ZERO, IRON)
	shapes.ob(st, Vector3(bx, 1.12, mz), Vector3(0.14, 0.1, wz), Vector3.ZERO, WOOD)
	shapes.mesh(st, _vc(), self)
	hatch_n = _node(Vector3.ZERO)
	st = Shapes.begin()
	shapes.ob(st, Vector3(bx, -0.25, mz), Vector3(0.08, 0.7, wz - 0.24), Vector3.ZERO, WOOD_LIT)
	for k in 3:
		shapes.ob(st, Vector3(bx + 0.05, -0.45 + k * 0.22, mz), Vector3(0.02, 0.04, wz - 0.24), Vector3.ZERO, "#3e3020")
	shapes.tube(st, Vector3(bx, 0.1, mz), Vector3(bx, 1.05, mz), 0.025, Color(IRON), 6)
	shapes.mesh(st, _vc(), hatch_n)
	var at: Vector3 = h.at
	st = Shapes.begin()
	shapes.ob(st, at + Vector3(0, 0.25, 0), Vector3(0.3, 0.5, 0.22), Vector3.ZERO, "#3a2c1e")
	shapes.ring(st, at + Vector3(0, 0.5, 0), Vector3(0, 0, 1), 0.36, 0.42, 0.03, Color(IRON), 12)
	shapes.mesh(st, _vc(), self)
	lever_n = _node(at + Vector3(0, 0.5, 0))
	st = Shapes.begin()
	shapes.tube(st, Vector3.ZERO, Vector3(0, 1.0, 0), 0.03, Color("#8a7050"), 6)
	shapes.ob(st, Vector3(0, 1.02, 0), Vector3(0.07, 0.12, 0.07), Vector3.ZERO, "#3a2418")
	shapes.mesh(st, _vc(), lever_n)
	lever_n.rotation.z = 0.55


func _build_pipes() -> void:
	for line: Dictionary in data.get("pipes", []):
		var pts: Array = line.pts
		var w: float = line.w
		var r := 0.09 * (0.6 + 0.4 * w)
		var d: float = line.d0
		var i := 0
		while i < pts.size() - 1:
			var st := Shapes.begin()
			var d_start := d
			for k in 5:
				if i >= pts.size() - 1:
					break
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var z := (b - a).normalized()
				var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.95 else Vector3.RIGHT
				var y := z.cross(x)
				var lift := y * (r * 0.85 + 0.006)
				shapes.ob(st, (a + b) / 2.0 + lift, Vector3(0.06 * (0.5 + 0.5 * w), 0.012, a.distance_to(b) + 0.03), Basis(x, y, z).get_euler(), "#ffffff")
				d += a.distance_to(b)
				i += 1
			var m := shapes.glow_mat("#1c3238", "#6ae8ff", 0.0)
			var mi := shapes.mesh(st, m, self)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pipe_glow.append([m, d_start, w])


func _pipes(dt: float) -> void:
	if pipe_glow.is_empty():
		return
	if powered():
		_flow_d = maxf(_flow_d, 0.0) + SPARK_SPEED * 0.6 * dt
	else:
		_flow_d = -1.0
	for g: Array in pipe_glow:
		var m: ShaderMaterial = g[0]
		var d: float = g[1]
		var k := 0.0
		if _flow_d >= d:
			var pulse := pow(maxf(0.0, sin(_run_t * 2.6 - d * 0.3)), 6.0)
			k = (0.7 + 1.8 * pulse) * (0.5 + 0.5 * float(g[2]))
			if _flow_d - d < 3.0:
				k += 2.5
		m.set_shader_parameter("emissive_intensity", k)
