class_name HunterRig
extends Node3D

const FADE_T := 0.25

var P := {}
var rest := {}
var order := {}
var eul := {}
var leg := 0.88
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var stepped := 0
var leg_yaw := 0.0
var aim_blend := 0.0
var draw_vis := 0.5
var vib := 0.0
var bow: Node3D
var nocked: Node3D
var machete: Node3D
var orb: Node3D
var hammer: Node3D
var penitent: Node3D
var knife: Node3D
var melee_id := "knife"
var swing_move: Dictionary = {}
var swing_u := -1.0
var _guard := 0.0
var _pen_chain: MeshInstance3D
var _pen_head: Node3D
var _pen_p := Vector3.INF
var _pen_prev := Vector3.INF
var _pen_glow: StandardMaterial3D
var _pen_light: OmniLight3D
var _pen_color := WeaponLooks.PENITENT_GLOW
const PEN_CHAIN := 0.55
const PEN_PULL_BEFORE := 0.12
const PEN_PULL_AFTER := 0.16
const PEN_HEAD_LEN := 0.2
const PEN_HEAD_RADIUS := 0.11
const GUARD_AFTER := 0.9
const GUARD_RATE := 10.0
const CARRY_SWING := 0.35
const MELEE_CLIP_TORSO := 0.3
const EDGES := { "knife": Vector2(0.07, 0.255), "machete": Vector2(0.15, 0.57) }
const FIST := Vector3(0, -0.17, 0)
const FINGERTIPS := Vector3.DOWN
const THUMB := Vector3.BACK
const PALM := Vector3.RIGHT
const GRIP_TILT := 0.26
const HANDLES := {
	"knife": { "at": 0.0, "edge": Vector3.RIGHT },
	"machete": { "at": -0.08, "edge": Vector3.BACK },
	"penitent": { "at": 0.04, "edge": Vector3.BACK },
	"sledgehammer": { "at": 0.0, "edge": Vector3.BACK },
}
var slung: Node3D
var cape: Cape
var bow_away := false
var lantern: Node3D
var rope: Node3D
var held := {}
var in_off_hand: Node3D
var _hand_p := Vector3.INF
var _hand_v := Vector3.ZERO
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var dead_t := -1.0
var down_k := 0.0
var fall_axis := Vector3.RIGHT
var string_mesh := ImmediateMesh.new()
var clips: ZombieClips
var use_clips := true
var anim: HunterAnim
var _rig: Array = []
var _was_anim := false
var _was_melee := false
var _fade := 0.0
var _snap := {}
var _bow_rest := Transform3D()
var _nock_rest := Transform3D()
var _to_hand := false
var _arrow_on := false
var nock := Vector3.ZERO
var bow_meta: Dictionary
const HAND_AT := 0.29
const NOCK_AT := 0.46
const HOLD_AT := 0.56
const ARROW_REST := Vector3.ZERO
const HEAD_PAST := 0.16
const PULL_MAX := 1.4
const OFF_HAND := "armLL"
const BAIL := 0.34
const SWAY_W := 6.3
const SWAY_DAMP := 5.0
const SWAY_MAX := 0.32
const SWAY_PUSH_MAX := 14.0
const GRAVITY := 9.8
const HAND_JUMP := 1.0
const HOLD_ARM := Vector3(-0.55, 0.0, 0.3)
const HOLD_FORE := -0.45

const STRING_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform vec3 bh_hemi_sky;
global uniform vec3 bh_hemi_ground;
uniform vec4 albedo : source_color = vec4(0.94, 0.9, 0.81, 1.0);   // "albedo": the workbench's copy reads it
void fragment() {
	ALBEDO = albedo.rgb * mix(bh_hemi_ground, bh_hemi_sky, 0.6) * 0.55;
}
"""


func setup(model: Node3D, rig: Array, hunter_leg: float, bow_info: Dictionary = {}) -> void:
	HunterLook.dress(model)
	add_child(model)
	leg = hunter_leg
	bow_meta = bow_info
	_rig = rig
	for r in rig:
		var n := model.find_child("P_" + r.name, true, false)
		P[r.name] = n
		rest[r.name] = Vector3(r.rest[0], r.rest[1], r.rest[2])
		order[r.name] = r.order
		eul[r.name] = Vector3(r.rot[0], r.rot[1], r.rot[2])
	cape = Cape.new().setup(P)
	add_child(cape)
	bow = model.find_child("bow", true, false)
	if bow:
		_bow_rest = bow.transform
	nocked = model.find_child("nocked", true, false)
	if nocked:
		_nock_rest = nocked.transform
	machete = model.find_child("machete", true, false)
	slung = model.find_child("slung", true, false)
	if machete:
		hammer = _build_hammer()
		machete.get_parent().add_child(hammer)
		hammer.visible = false
		penitent = _build_penitent()
		machete.get_parent().add_child(penitent)
		penitent.visible = false
		knife = WeaponLooks.knife()
		machete.get_parent().add_child(knife)
		knife.visible = false
		for n: Node3D in [machete, hammer, penitent, knife]:
			n.transform = in_fist(n.name, 0.0, 0.0)
	_show(false)
	if bow and not bow_meta.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = string_mesh
		var sh := Shader.new()
		sh.code = STRING_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("albedo", Color.html(bow_meta.string))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bow.add_child(mi)
		_draw_string(float(bow_meta.restY))


static func in_fist(id: String, ulnar: float, pronation: float) -> Transform3D:
	var handle: Dictionary = HANDLES[id]
	var edge: Vector3 = handle.edge
	var weapon := Basis(edge, Vector3.UP, edge.cross(Vector3.UP))
	var edge_to_fingertips_out_of_the_thumb := Basis(FINGERTIPS, THUMB, FINGERTIPS.cross(THUMB))
	var b := Basis(-FINGERTIPS, pronation) * Basis(PALM, GRIP_TILT + ulnar) * edge_to_fingertips_out_of_the_thumb * weapon.inverse()
	return Transform3D(b, FIST - b * Vector3(0, float(handle.at), 0))


func carry(id: String, on: bool, make: Callable, at: Vector3, rot := Vector3.ZERO, part := "torso") -> Node3D:
	if on == held.has(id):
		return held.get(id)
	if not on:
		(held[id] as Node3D).queue_free()
		held.erase(id)
		return null
	var n: Node3D = make.call()
	n.position = at
	n.rotation = rot
	(P[part] as Node3D).add_child(n)
	held[id] = n
	return n


func hold_in_off_hand(id: String, on: bool, make: Callable) -> Node3D:
	var n := carry(id, on, make, Vector3.ZERO, Vector3.ZERO, OFF_HAND)
	if n and n != in_off_hand:
		n.top_level = true
		_hand_p = Vector3.INF
	in_off_hand = n
	return n


func _hang_frame(dt: float, facing: float) -> void:
	if in_off_hand == null or dt <= 0.0:
		return
	var hand := (P[OFF_HAND] as Node3D).global_transform * Vector3(0, -HAND_AT, 0)
	if _hand_p == Vector3.INF or hand.distance_to(_hand_p) > HAND_JUMP:
		_hand_p = hand
		_hand_v = Vector3.ZERO
		_sway = Vector2.ZERO
		_sway_v = Vector2.ZERO
	var v := (hand - _hand_p) / dt
	var push := Vector2(v.x - _hand_v.x, v.z - _hand_v.z) / dt
	_hand_p = hand
	_hand_v = v
	push = push.limit_length(SWAY_PUSH_MAX) / GRAVITY
	_sway_v += (-SWAY_W * SWAY_W * (_sway + push) - SWAY_DAMP * _sway_v) * dt
	_sway = (_sway + _sway_v * dt).limit_length(SWAY_MAX)
	var up := Vector3(-_sway.x, 1.0, -_sway.y).normalized()
	var tilt := Basis.IDENTITY
	if _sway.length() > 1e-5:
		tilt = Basis(Vector3.UP.cross(up).normalized(), Vector3.UP.angle_to(up))
	var b := tilt * Basis(Vector3.UP, facing)
	in_off_hand.global_transform = Transform3D(b, hand - b.y * BAIL)


func _hold_off_hand() -> void:
	set_rot("armUL", HOLD_ARM.x, HOLD_ARM.y, HOLD_ARM.z)
	set_rot("armLL", HOLD_FORE, 0.0, 0.0)


func set_lantern(on: bool) -> void:
	lantern = carry("belt_lantern", on, Crafting.belt_lantern, LANTERN_AT, Vector3(0.12, 0, 0.1))


const LANTERN_AT := Vector3(0.21, -0.34, 0.02)
const ROPE_AT := Vector3(0, 0.3, 0)
const ROPE_R := 0.21


func set_rope(on: bool) -> void:
	rope = carry("rope", on, _build_slung_rope, ROPE_AT)


func _build_slung_rope() -> Node3D:
	var n := Node3D.new()
	n.name = "rope"
	var sh := Shapes.new()
	var st := Shapes.begin()
	for k in 3:
		var ax := Vector3(1, 1, 0.08 * (k - 1)).normalized()
		sh.ring(st, Vector3(0, 0.02 * (k - 1), 0), ax, ROPE_R + 0.014 * k, ROPE_R + 0.014 * k + 0.032, 0.034, LanternLook.ROPE.darkened(0.06 * k), 18)
	sh.mesh(st, Grey.mat("#ffffff", "", true), n)
	sh.free_root()
	return n


func set_rot(name: String, x: float, y: float, z: float) -> void:
	var qx := Quaternion(Vector3.RIGHT, x)
	var qy := Quaternion(Vector3.UP, y)
	var qz := Quaternion(Vector3.BACK, z)
	var q := qy * qx * qz if order[name] == "YXZ" else qx * qy * qz
	var n: Node3D = P[name]
	n.quaternion = q
	eul[name] = Vector3(x, y, z)


func euler_of(name: String) -> Vector3:
	return eul[name]


func gait(along: float, sp: float, dt: float, lean: float) -> float:
	var target := minf(0.62, 0.12 + sp * 0.17) if sp > 0.15 else 0.0
	sw += (target - sw) * (1.0 - exp(-dt * 9.0))
	var A := leg * sin(sw)
	var d := clampf(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62)
	duty += (d - duty) * (1.0 - exp(-dt * 4.0))
	var was := phase
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	stepped = 0
	if sp > 0.3:
		for off: float in [0.0, 0.5]:
			if fposmod(was / TAU + off, 1.0) >= duty and fposmod(phase / TAU + off, 1.0) < duty:
				stepped += 1
	var hip := 0.0
	for side in [["legUL", "legLL", 0.0], ["legUR", "legLR", 0.5]]:
		var t := fposmod(phase / TAU + side[2], 1.0)
		var x := 0.0
		var lift := 0.0
		if t < duty:
			x = A - (2.0 * A * t) / duty
		else:
			var k := (t - duty) / (1.0 - duty)
			x = -A + 2.0 * A * k * k * (3.0 - 2.0 * k)
			lift = sin(PI * k)
		var ang := asin(clampf(x / leg, -0.95, 0.95))
		var eu := euler_of(side[0])
		set_rot(side[0], -ang - lean - lift * sw * 0.55, eu.y, eu.z)
		var el := euler_of(side[1])
		set_rot(side[1], lift * sw * 1.9, el.y, el.z)
		if t < duty:
			hip = maxf(hip, sqrt(leg * leg - x * x))
	var drop := leg - hip if hip > 0.0 else last_drop * exp(-dt * 6.0)
	last_drop = drop
	return drop


func _show(melee: bool) -> void:
	if bow:
		bow.visible = not melee and not bow_away
	if machete:
		machete.visible = melee and melee_id == "machete"
	if knife:
		knife.visible = melee and melee_id == "knife"
	if penitent:
		_pen_show(melee and melee_id == "penitent")
	if slung:
		slung.visible = melee and not bow_away


func pose(dt: float, pl: Player) -> void:
	position = pl.pos
	var mid := pl.weapon
	if mid != melee_id:
		melee_id = mid
		_show(pl.weapon != "bow")
	_pen_tint(pl.melee)
	_topple(dt, pl)
	var clipped := clips != null and use_clips
	if clipped and anim == null:
		anim = HunterAnim.new().setup(clips, _rig, leg)
	var melee := pl.weapon != "bow"
	if clipped != _was_anim or melee != _was_melee:
		_was_anim = clipped
		_was_melee = melee
		_fade = FADE_T
		_snap = { "hip": (P["torso"] as Node3D).position }
		for part: String in P:
			_snap[part] = (P[part] as Node3D).quaternion
	_to_hand = false
	swing_u = -1.0
	if clipped:
		_pose_anim(dt, pl)
	else:
		_pose_procedural(dt, pl)
	if _fade > 0.0:
		_fade = maxf(0.0, _fade - dt)
		var k := 1.0 - _fade / FADE_T
		k = k * k * (3.0 - 2.0 * k)
		for part: String in P:
			var n: Node3D = P[part]
			n.quaternion = (_snap[part] as Quaternion).slerp(n.quaternion, k)
		var t: Node3D = P["torso"]
		t.position = (_snap.hip as Vector3).lerp(t.position, k)
	_hammer_pose(pl)
	_kindle_pose(pl)
	if _to_hand:
		_string_to_hand(dt)
	_overload_orb(pl)
	_hang_frame(dt, pl.facing)
	if cape:
		cape.update(dt, pl.pos)


func _overload_orb(pl: Player) -> void:
	var on := nocked != null and nocked.visible and pl.alive and pl.overload_next()
	if on and orb == null:
		orb = Node3D.new()
		orb.position = Vector3(0, 0, -0.02)
		for part: Array in [[0.075, Color(1, 1, 0.92), 1.0], [0.16, Color("#fff36a"), 0.35]]:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = part[0]
			sm.height = float(part[0]) * 2.0
			sm.radial_segments = 12
			sm.rings = 6
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.disable_fog = true
			m.albedo_color = Color(part[1].r, part[1].g, part[1].b, part[2])
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			orb.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = Color("#fff0a0")
		l.light_energy = 1.6
		l.omni_range = 3.5
		l.light_specular = 0.0
		l.shadow_enabled = false
		orb.add_child(l)
		nocked.add_child(orb)
	if orb:
		orb.visible = on
		if on:
			var b := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.012)
			orb.scale = Vector3(b, b, b / maxf(nocked.scale.z, 1e-3))


func _build_penitent() -> Node3D:
	var n := Node3D.new()
	n.name = "penitent"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.ob(st, Vector3(0, 0.18, 0), Vector3(0.04, 0.5, 0.04), Vector3.ZERO, "#3e2c1e")
	for y: float in [-0.06, 0.2, 0.42]:
		sh.ob(st, Vector3(0, y, 0), Vector3(0.055, 0.04, 0.055), Vector3.ZERO, "#b8943a")
	sh.ring(st, Vector3(0, 0.47, 0), Vector3.RIGHT, 0.025, 0.04, 0.012, Color("#8a7444"), 10)
	sh.mesh(st, Grey.mat("#ffffff", "", true), n)
	_pen_chain = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.022, 0.022, 1.0)
	_pen_chain.mesh = cm
	_pen_chain.material_override = Grey.mat("#5a5850")
	_pen_chain.top_level = true
	_pen_chain.visible = false
	add_child(_pen_chain)
	_pen_head = Node3D.new()
	_pen_head.top_level = true
	_pen_head.visible = false
	add_child(_pen_head)
	var hs := Shapes.begin()
	sh.lathe(hs, Vector3(0, -0.2, 0), [[0.0, 0.0], [0.05, 0.02], [0.1, 0.07], [0.11, 0.12], [0.1, 0.15], [0.085, 0.16],
		[0.09, 0.2], [0.07, 0.25], [0.035, 0.29], [0.02, 0.33], [0.0, 0.34]], Color("#b8943a"), 12)
	sh.ring(hs, Vector3(0, -0.04, 0), Vector3.UP, 0.08, 0.1, 0.02, Color("#8a7444"), 14)
	sh.mesh(hs, Grey.mat("#ffffff", "", true), _pen_head)
	var gs := Shapes.begin()
	sh.ring(gs, Vector3(0, -0.045, 0), Vector3.UP, 0.0, 0.105, 0.012, Color.WHITE, 14)
	for k in 4:
		var a := TAU * k / 4.0
		sh.ob(gs, Vector3(cos(a) * 0.082, 0.02, sin(a) * 0.082), Vector3(0.015, 0.06, 0.015), Vector3(0, -a, 0.35), "#ffffff")
	_pen_glow = Lab._glow(WeaponLooks.PENITENT_GLOW, 2.4)
	sh.mesh(gs, _pen_glow, _pen_head)
	_pen_light = OmniLight3D.new()
	_pen_light.light_color = WeaponLooks.PENITENT_LIGHT
	_pen_light.light_energy = 0.9
	_pen_light.omni_range = 3.2
	_pen_head.add_child(_pen_light)
	sh.free_root()
	return n


func _pen_tint(w: Dictionary) -> void:
	var c := Melee.glow(w) if String(w.id) == "penitent" else WeaponLooks.PENITENT_GLOW
	if _pen_glow == null or c == _pen_color:
		return
	_pen_color = c
	_pen_glow.albedo_color = Color(c.r * 2.4, c.g * 2.4, c.b * 2.4)
	_pen_light.light_color = WeaponLooks.PENITENT_LIGHT if c == WeaponLooks.PENITENT_GLOW else c


func _pen_show(on: bool) -> void:
	penitent.visible = on
	_pen_chain.visible = on
	_pen_head.visible = on
	if not on:
		_pen_p = Vector3.INF


func penitent_frame(dt: float) -> void:
	if penitent == null or not penitent.visible or dt <= 0.0:
		return
	var anchor := _pen_anchor()
	if _pen_p == Vector3.INF:
		_pen_p = anchor + Vector3(0, -PEN_CHAIN, 0)
		_pen_prev = _pen_p
	var nxt := _pen_p + (_pen_p - _pen_prev) * 0.985 + Vector3(0, -9.8, 0) * dt * dt
	var pull := _pen_pull()
	if pull > 0.0:
		nxt = nxt.lerp(anchor + penitent.global_basis.y.normalized() * PEN_CHAIN, pull)
	var d := nxt - anchor
	if d.length() > 1e-4:
		nxt = anchor + d.normalized() * PEN_CHAIN
	var grounded := _on_the_floor(anchor, nxt)
	_pen_prev = _pen_p
	_pen_p = grounded
	if grounded.y > nxt.y:
		_pen_prev.y = grounded.y
	var mid := (anchor + _pen_p) * 0.5
	var dir := (_pen_p - anchor).normalized()
	_pen_chain.global_position = mid
	_pen_chain.scale = Vector3(1, 1, PEN_CHAIN)
	_pen_chain.look_at(_pen_p, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var up := -dir
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_pen_head.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), _pen_p + dir * 0.02)


func _on_the_floor(anchor: Vector3, head: Vector3) -> Vector3:
	var dir := (head - anchor) / PEN_CHAIN
	var low := global_position.y + maxf(PEN_HEAD_RADIUS, PEN_HEAD_LEN * -dir.y)
	if head.y >= low:
		return head
	var drop := minf(anchor.y - low, PEN_CHAIN)
	var flat := Vector2(head.x - anchor.x, head.z - anchor.z)
	if flat.length() < 1e-4:
		flat = Vector2(global_basis.z.x, global_basis.z.z)
	flat = flat.normalized() * sqrt(PEN_CHAIN * PEN_CHAIN - drop * drop)
	return Vector3(anchor.x + flat.x, anchor.y - drop, anchor.z + flat.y)


func _pen_anchor() -> Vector3:
	return penitent.global_transform * Vector3(0, 0.47, 0)


func _pen_pull() -> float:
	if swing_u < 0.0:
		return 0.0
	var c := float(swing_move.contact)
	return smoothstep(c - PEN_PULL_BEFORE, c, swing_u) * (1.0 - smoothstep(c, c + PEN_PULL_AFTER, swing_u))


func penitent_head() -> Vector3:
	return _pen_p if penitent and penitent.visible else Vector3.INF


func _build_hammer() -> Node3D:
	var n := Node3D.new()
	n.name = "sledgehammer"
	var sh := Shapes.new()
	var st := Shapes.begin()
	sh.ob(st, Vector3(0, 0.3, 0), Vector3(0.045, 0.86, 0.045), Vector3.ZERO, "#8a6a42")
	sh.ob(st, Vector3(0, -0.1, 0), Vector3(0.055, 0.08, 0.055), Vector3.ZERO, "#5a4430")
	sh.ob(st, Vector3(0, 0.74, 0), Vector3(0.12, 0.12, 0.3), Vector3.ZERO, "#4a4c52")
	for z: float in [-0.155, 0.155]:
		sh.ob(st, Vector3(0, 0.74, z), Vector3(0.135, 0.135, 0.02), Vector3.ZERO, "#5c5e64")
	sh.mesh(st, Grey.mat("#ffffff", "", true), n)
	sh.free_root()
	return n


const HAMMER_KEYS := [
	[0.0, [-0.5, 0.2, -1.0, -0.4, -0.2, -0.9, 0.0, 0.0]],
	[0.3, [-1.0, 0.55, -1.5, -1.0, -0.55, -1.5, 0.0, 0.0]],
	[0.62, [-2.75, 0.3, -1.1, -2.75, -0.3, -1.1, -0.18, -0.4]],
	[0.74, [-0.8, 0.18, -0.1, -0.8, -0.18, -0.1, 0.45, 0.7]],
	[0.98, [-0.85, 0.18, -0.15, -0.85, -0.18, -0.15, 0.4, 0.6]],
	[1.2, [-1.0, 0.55, -1.5, -1.0, -0.55, -1.5, 0.0, 0.0]],
]


func _hammer_pose(pl: Player) -> void:
	var t := pl.hammer_t
	if hammer:
		hammer.visible = t >= 0.12 and t < 1.22
	if t < 0.0:
		return
	var w := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(1.1, 1.35, t))
	var v: Array = HAMMER_KEYS[-1][1]
	for i in HAMMER_KEYS.size() - 1:
		var a: Array = HAMMER_KEYS[i]
		var b: Array = HAMMER_KEYS[i + 1]
		if t < float(b[0]):
			var k := (t - float(a[0])) / (float(b[0]) - float(a[0]))
			k = k * k * k if i == 2 else k * k * (3.0 - 2.0 * k)
			v = []
			for j in (a[1] as Array).size():
				v.append(lerpf(float(a[1][j]), float(b[1][j]), k))
			break
	var parts := [["armUR", v[0], v[1]], ["armLR", v[2], 0.0]]
	if not pl.lantern_drawn():
		parts += [["armUL", v[3], v[4]], ["armLL", v[5], 0.0]]
	for p: Array in parts:
		var n: Node3D = P[p[0]]
		var was := n.quaternion
		set_rot(p[0], p[1], p[2], 0.0)
		n.quaternion = was.slerp(n.quaternion, w)
	var torso: Node3D = P["torso"]
	torso.quaternion = torso.quaternion * Quaternion(Vector3.RIGHT, float(v[6]) * w)
	if hammer:
		hammer.transform = in_fist(hammer.name, v[7], 0.0)
	if w > 0.3:
		if bow:
			bow.visible = false
		if nocked:
			nocked.visible = false
		if machete:
			machete.visible = false
		if knife:
			knife.visible = false
		if penitent:
			_pen_show(false)
		if slung:
			slung.visible = not bow_away


const KINDLE_KEYS := [
	{ "t": 0.0, "arm": Vector3(-0.3, 0.0, 0.1), "fore": -0.6, "back": 0.0, "head": 0.0 },
	{ "t": 0.32, "arm": Vector3(-1.05, -0.55, 0.1), "fore": -2.1, "back": 0.5, "head": 0.45 },
	{ "t": 0.55, "arm": Vector3(-1.1, -0.6, 0.1), "fore": -2.2, "back": 0.58, "head": 0.5 },
	{ "t": 0.66, "arm": Vector3(0.25, 0.0, 2.0), "fore": -0.12, "back": -0.38, "head": -0.5 },
	{ "t": 1.05, "arm": Vector3(0.2, 0.0, 1.85), "fore": -0.2, "back": -0.3, "head": -0.4 },
	{ "t": 1.4, "arm": Vector3(-0.1, 0.0, 0.4), "fore": -0.5, "back": 0.0, "head": 0.0 },
]
const KINDLE_IN := 0.16
const KINDLE_OUT := 1.08


static func kindle_lasts() -> float:
	return float(KINDLE_KEYS[-1].t)


func _kindle_pose(pl: Player) -> void:
	var t := pl.kindle_t
	if t < 0.0:
		return
	var w := smoothstep(0.0, KINDLE_IN, t) * (1.0 - smoothstep(KINDLE_OUT, kindle_lasts(), t))
	var i := 0
	while i < KINDLE_KEYS.size() - 2 and t >= float(KINDLE_KEYS[i + 1].t):
		i += 1
	var a: Dictionary = KINDLE_KEYS[i]
	var b: Dictionary = KINDLE_KEYS[i + 1]
	var k := smoothstep(float(a.t), float(b.t), t)
	var arm: Vector3 = (a.arm as Vector3).lerp(b.arm, k)
	for side: Array in [["UL", "LL", 1.0], ["UR", "LR", -1.0]]:
		_blend_rot("arm" + String(side[0]), Vector3(arm.x, arm.y * float(side[2]), arm.z * float(side[2])), w)
		_blend_rot("arm" + String(side[1]), Vector3(lerpf(a.fore, b.fore, k), 0, 0), w)
	var head: Node3D = P["head"]
	head.quaternion = head.quaternion * Quaternion(Vector3.RIGHT, lerpf(a.head, b.head, k) * w)
	_bend_at_the_hips(lerpf(a.back, b.back, k) * w)
	draw_vis *= 1.0 - w
	_arrow_on = _arrow_on and w < 0.3


func _bend_at_the_hips(by: float) -> void:
	var torso: Node3D = P["torso"]
	var bend := Quaternion(Vector3.RIGHT, by)
	var hips: Vector3 = (rest["legUL"] + rest["legUR"]) / 2.0
	torso.position += torso.quaternion * (hips - bend * hips)
	torso.quaternion = torso.quaternion * bend
	for part: String in ["legUL", "legUR"]:
		var leg_n: Node3D = P[part]
		leg_n.quaternion = bend.inverse() * leg_n.quaternion


func _blend_rot(part: String, to: Vector3, w: float) -> void:
	var n: Node3D = P[part]
	var was := n.quaternion
	set_rot(part, to.x, to.y, to.z)
	n.quaternion = was.slerp(n.quaternion, w)


func _pose_anim(dt: float, pl: Player) -> void:
	var melee := pl.weapon != "bow"
	var after := pl.since_attack()
	var aiming := pl.alive and (pl.aim_hold > 0.1 or ((after < Player.FACE_SHOT or pl.trigger) and not (pl.sprinting and after > 0.4)))
	var p := anim.update(dt, pl.facing, pl.step, pl.sprinting, aiming, pl.reload() if pl.cool > 0.0 and not melee else -1.0,
		pl.since_shot if not melee else 99.0, not melee)
	stepped = anim.stepped
	var swing := _carry(_swing(dt, pl), sin(TAU * anim.phase) * CARRY_SWING * anim.move_w) if melee and pl.alive else {}
	if not swing.is_empty():
		p.torso = _lean(swing.torso) * Quaternion.IDENTITY.slerp(p.torso, MELEE_CLIP_TORSO)
	var torso: Node3D = P["torso"]
	torso.position = p.hip
	torso.quaternion = p.torso
	for part: String in P:
		if part == "torso":
			continue
		var n: Node3D = P[part]
		n.quaternion = (p[anim.parents[part]] as Quaternion).inverse() * (p[part] as Quaternion)
		n.position = rest[part]
	if not swing.is_empty():
		_wield(pl, swing)
		draw_vis = 0.0
		_set_draw(0.0, false, dt)
		return
	_show(false)
	if bow and p.has("handL"):
		bow.transform = _bow_rest
		bow.global_basis = global_basis * Basis((p.handL as Quaternion) * anim.bow_in_hand)
	var ready := pl.cool <= 0.0 and pl.ammo > 0 and anim.aim_w > 0.5
	var up := smoothstep(0.5, 0.9, anim.aim_w)
	if pl.cool > 0.0:
		var r := pl.reload()
		_arrow_on = pl.ammo > 0 and anim.aim_w > 0.5 and r >= NOCK_AT
		draw_vis = smoothstep(NOCK_AT, HOLD_AT, r) * up if _arrow_on else 0.0
	else:
		_arrow_on = ready
		draw_vis += ((up if ready else 0.0) - draw_vis) * (1.0 - exp(-dt * (10.0 if ready else 30.0)))
	_to_hand = true


func _pose_procedural(dt: float, pl: Player) -> void:
	if bow:
		bow.transform = _bow_rest
	var dx := pl.step.x
	var dz := pl.step.y
	var dist := sqrt(dx * dx + dz * dz)
	var sp := dist / dt if dt > 0.0 else 0.0
	var yaw := leg_yaw
	if dist > 1e-4:
		var y1 := wrapf(atan2(dx, dz) - pl.facing, -PI, PI)
		var y2 := wrapf(y1 + PI, -PI, PI)
		var lim := PI / 2.0 + 0.35
		var ok1 := absf(y1) <= lim
		var ok2 := absf(y2) <= lim
		if ok1 and ok2:
			yaw = y1 if absf(wrapf(y1 - leg_yaw, -PI, PI)) <= absf(wrapf(y2 - leg_yaw, -PI, PI)) else y2
		else:
			yaw = y1 if ok1 else y2
	elif sp < 0.1:
		yaw = 0.0
	leg_yaw = lerp_angle(leg_yaw, yaw, 1.0 - exp(-dt * 10.0))
	var leg_dir := pl.facing + leg_yaw
	var along := dx * sin(leg_dir) + dz * cos(leg_dir)
	var e := pl.aim_ease
	var melee := pl.weapon != "bow"
	var swing := _swing(dt, pl) if melee and pl.alive else {}
	var lean: Vector3 = swing.torso if not swing.is_empty() else Vector3.ZERO
	var pitch := (0.22 if pl.sprinting else 0.04 * sw + 0.08 * e) + lean.x
	var torso: Node3D = P["torso"]
	var drop := gait(along, sp, dt, pitch)
	torso.position = Vector3(0, rest["torso"].y - drop - 0.05 * e, 0)
	var arm_swing := sin(phase) * sw * (1.4 if pl.sprinting else 0.7)
	if not swing.is_empty():
		_carry(swing, arm_swing * 0.4)

	var after := pl.since_attack()
	var aiming := pl.aim_hold > 0.1 or ((after < 1.4 or pl.trigger) and not (pl.sprinting and after > 0.4))
	aim_blend += ((1.0 if aiming else 0.0) - aim_blend) * (1.0 - exp(-dt * 12.0))
	var b := aim_blend
	var torso_yaw: float = lean.y if melee else -0.25 * b - 0.2 * e
	set_rot("torso", pitch, torso_yaw, lean.z)
	var hy := leg_yaw - torso_yaw
	for n in ["legUL", "legUR"]:
		var r: Vector3 = rest[n]
		var pv: Node3D = P[n]
		pv.position = Vector3(r.x * cos(hy), r.y, -r.x * sin(hy))
		var eu := euler_of(n)
		set_rot(n, eu.x, hy, eu.z)

	if not pl.alive:
		return
	_show(melee)
	if melee:
		_wield(pl, swing)
		return
	var up := pl.switch_t / Melee.SWITCH_T
	var ready := pl.cool <= 0.0 and pl.ammo > 0
	draw_vis += ((0.5 + 0.5 * e if ready else 0.0) - draw_vis) * (1.0 - exp(-dt * (10.0 if ready else 30.0)))
	var d := draw_vis
	var low := (1.0 - e) * b
	set_rot("armUL", -0.3 + arm_swing * 0.5 * (1.0 - b) + (-PI / 2.0 + 0.35) * b + 0.32 * low + up * 0.9, -0.2 * b, 0.12 * (1.0 - b) + 0.3 * low)
	set_rot("armLL", -0.5 * (1.0 - b), 0.0, 0.0)
	var ur := Vector3(-0.15 - arm_swing * 0.5 * (1.0 - b) + (-PI / 2.0 + 0.25) * b, 0.45 * b, -0.12 * (1.0 - b))
	var lr := Vector3(-0.4 * (1.0 - b) - (0.9 if pl.sprinting else 0.0), 0.0, (0.4 + 2.3 * d) * b)
	var reach := sin(PI * pl.reload()) if pl.cool > 0.0 else 0.0
	if reach > 0.0:
		ur = Vector3(ur.x + (-2.75 - ur.x) * reach, ur.y + (0.35 - ur.y) * reach, ur.z)
		lr = Vector3(lr.x + (-1.1 - lr.x) * reach, lr.y, lr.z * (1.0 - reach))
	set_rot("armUR", ur.x, ur.y, ur.z)
	set_rot("armLR", lr.x, lr.y, lr.z)
	_set_draw(d, ready, dt)


func _carry(swing: Dictionary, carry_swing: float) -> Dictionary:
	var free := carry_swing * (1.0 - _guard)
	swing.armUR = (swing.armUR as Vector3) + Vector3(free, 0.0, 0.0)
	swing.armUL = (swing.armUL as Vector3) - Vector3(free, 0.0, 0.0)
	return swing


func _swing(dt: float, pl: Player) -> Dictionary:
	var id := String(pl.melee.id)
	var ready := 1.0 - smoothstep(GUARD_AFTER * 0.5, GUARD_AFTER, pl.since_swing)
	_guard += (maxf(pl.aim_hold, ready) - _guard) * (1.0 - exp(-dt * GUARD_RATE))
	var st := Swings.stance(id, _guard)
	if pl.swing_t < 0.0:
		return st
	swing_move = Swings.move(id, pl.combo)
	swing_u = Swings.u_at(swing_move, pl.swing_t, float(pl.melee.hitAt))
	return Swings.pose(swing_move, swing_u, st)


static func _lean(v: Vector3) -> Quaternion:
	return Quaternion(Vector3.UP, v.y) * Quaternion(Vector3.RIGHT, v.x) * Quaternion(Vector3.BACK, v.z)


func _wield(pl: Player, swing: Dictionary) -> void:
	_show(true)
	var up := pl.switch_t / Melee.SWITCH_T
	var ur: Vector3 = swing.armUR
	var lr: Vector3 = swing.armLR
	set_rot("armUR", ur.x + up * 0.9, ur.y, ur.z)
	set_rot("armLR", lr.x * (1.0 - up * 0.5), lr.y, lr.z)
	var held_blade := wielded()
	if held_blade:
		held_blade.transform = in_fist(melee_id, swing.ulnar, swing.pronation)
	if pl.lantern_drawn():
		_hold_off_hand()
	else:
		var ul: Vector3 = swing.armUL
		var ll: Vector3 = swing.armLL
		set_rot("armUL", ul.x, ul.y, ul.z)
		set_rot("armLL", ll.x, ll.y, ll.z)
	if nocked:
		nocked.visible = false


func wielded() -> Node3D:
	return { "knife": knife, "machete": machete, "penitent": penitent }.get(melee_id)


func cutting_edge() -> Array:
	if swing_u < 0.0 or not Swings.cutting(swing_move, swing_u):
		return []
	if melee_id == "penitent":
		return [_pen_anchor().lerp(_pen_p, 0.5), _pen_p] if _pen_p != Vector3.INF else []
	var w := wielded()
	if w == null or not w.visible or not EDGES.has(melee_id):
		return []
	var e: Vector2 = EDGES[melee_id]
	return [w.global_transform * Vector3(0, e.x, 0), w.global_transform * Vector3(0, e.y, 0)]


func _topple(dt: float, pl: Player) -> void:
	if pl.alive:
		dead_t = -1.0
		if pl.downed > 0.0 and down_k <= 0.0:
			fall_axis = _fall_axis(pl)
		down_k = move_toward(down_k, 1.0 if pl.downed > 0.0 else 0.0, dt / (0.45 if pl.downed > 0.0 else 0.7))
		var dk := down_k * down_k * (3.0 - 2.0 * down_k)
		transform.basis = Basis(fall_axis, (PI / 2.0 - 0.15) * dk) * Basis(Vector3.UP, pl.facing) if dk > 0.0 else Basis(Vector3.UP, pl.facing)
		position = pl.pos + Vector3(0, 0.12 * dk, 0)
		return
	if dead_t < 0.0:
		dead_t = 0.0
		fall_axis = _fall_axis(pl)
	dead_t += dt
	var k := clampf(dead_t / 0.6, 0.0, 1.0)
	var ang := (PI / 2.0 - 0.08) * k * k
	transform.basis = Basis(fall_axis, ang) * Basis(Vector3.UP, pl.facing)
	position = pl.pos + Vector3(0, 0.12 * k, 0)


static func _fall_axis(pl: Player) -> Vector3:
	var d := Vector3(pl.vel.x, 0, pl.vel.z)
	d = d.normalized() if d.length() > 0.2 else -Vector3(sin(pl.facing), 0, cos(pl.facing))
	return Vector3.UP.cross(d).normalized()


func _set_draw(d: float, ready: bool, dt: float) -> void:
	vib = maxf(0.0, vib - dt * 3.0)
	var wobble := sin(vib * 90.0) * 0.08 * vib if vib > 0.0 else 0.0
	var mid_y := float(bow_meta.get("restY", 0.24)) + d * 0.5 + wobble
	if nocked:
		nocked.visible = ready
		nocked.transform = _nock_rest
		nocked.position.y = mid_y + float(bow_meta.get("nockY", -0.9))
	_draw_string(mid_y)


func drawing_hand() -> Vector3:
	var fist := (P["armLR"] as Node3D).global_transform * Vector3(0, -HAND_AT, 0)
	return bow.global_transform.affine_inverse() * fist if bow else fist


func _string_to_hand(dt: float) -> void:
	vib = maxf(0.0, vib - dt * 3.0)
	if bow == null or bow_meta.is_empty():
		if nocked:
			nocked.visible = _arrow_on
		return
	var wobble := sin(vib * 90.0) * 0.08 * vib if vib > 0.0 else 0.0
	var a: Array = bow_meta.tips[0]
	var c: Array = bow_meta.tips[1]
	var rest_mid := Vector3((a[0] + c[0]) * 0.5, float(bow_meta.get("restY", 0.24)), (a[2] + c[2]) * 0.5)
	var hand := drawing_hand()
	hand.y = maxf(hand.y, rest_mid.y)
	nock = rest_mid + (hand - rest_mid).limit_length(PULL_MAX) * draw_vis + Vector3(0, wobble, 0)
	_draw_string_through(nock)
	if nocked == null:
		return
	nocked.visible = _arrow_on and bow.visible
	if not nocked.visible:
		return
	var to_rest := ARROW_REST - nock
	var z := to_rest.normalized()
	var x := (Vector3.RIGHT - z * z.dot(Vector3.RIGHT)).normalized()
	var head_back := -float(bow_meta.get("nockY", -0.9))
	var s := maxf(1.0, (to_rest.length() + HEAD_PAST) / head_back)
	nocked.transform = Transform3D(Basis(x, z.cross(x), z * s), nock + z * head_back * s)


func _draw_string(mid_y: float) -> void:
	if bow_meta.is_empty():
		return
	var a: Array = bow_meta.tips[0]
	var c: Array = bow_meta.tips[1]
	_draw_string_through(Vector3((a[0] + c[0]) * 0.5, mid_y, (a[2] + c[2]) * 0.5))


func _draw_string_through(mid: Vector3) -> void:
	if bow_meta.is_empty():
		return
	var a: Array = bow_meta.tips[0]
	var c: Array = bow_meta.tips[1]
	string_mesh.clear_surfaces()
	string_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	string_mesh.surface_add_vertex(Vector3(a[0], a[1], a[2]))
	string_mesh.surface_add_vertex(mid)
	string_mesh.surface_add_vertex(Vector3(c[0], c[1], c[2]))
	string_mesh.surface_end()


func release() -> void:
	vib = 1.0
	draw_vis = 0.0


func bow_tip() -> Vector3:
	if not bow:
		return global_position + Vector3(0, 1.2, 0)
	var t: Array = bow_meta.get("tip", [0, -0.12, 0])
	return bow.global_transform * Vector3(t[0], t[1], t[2])
