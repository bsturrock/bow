class_name HunterRig
extends Node3D
## The hunter's body: the web game's box rig (exported with its pivots) posed from Player state — stride-matched
## gait (entities.js Actor.gait), legs turning toward travel while the torso aims, bow arms from hip to cheek,
## the reload reach to the quiver, the drawn string and nocked arrow; with the machete out the bow is slung on
## the back and the right arm cuts guard -> wind-up -> cut
## -> recover (entities.js meleePose). Dead, he topples over about his feet (ragdoll comes later).
## With `clips` and the bow in hand, his whole body plays them instead (HunterAnim: side-on, facing the mouse,
## walk / run / aim walk by the way he goes, the idle or the aim hold standing, the draw and the recoil over the
## upper body); the string is in the drawing hand's fingers (`_string_to_hand`), so it and the nocked arrow come
## back with his arm, the draw's and the aim hold's alike. With the machete the clips carry him too,
## never aiming, the bow slung; only the right arm's the procedural cut (and the torso's twist into it).
## Switching crossfades.

const FADE_T := 0.25            # s to crossfade between the clips and the procedural body

var P := {}            # part name -> pivot Node3D
var rest := {}         # part name -> rest position
var order := {}        # part name -> Three euler order
var eul := {}          # part name -> current Three euler angles (Vector3)
var leg := 0.88
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var stepped := 0       # feet that came down in the last gait (Game plays a footstep for each)
var leg_yaw := 0.0
var aim_blend := 0.0
var draw_vis := 0.5
var vib := 0.0         # string vibration after a release, 1 -> 0
var bow: Node3D
var nocked: Node3D
var machete: Node3D
var orb: Node3D               # OVERLOAD's charge on the nocked arrow's head (Player.overload_next)
var hammer: Node3D             # the sledgehammer, in his right hand while he swings it (Player.hammer_t)
var penitent: Node3D           # the Penitent's haft, in the machete's grip when it's his melee weapon
var melee_id := "machete"       # which melee weapon he has (Player.melee.id)
var _pen_chain: MeshInstance3D  # its chain and censer hang free (top level): swung on a verlet pendulum
var _pen_head: Node3D
var _pen_p := Vector3.INF
var _pen_prev := Vector3.INF
const PEN_CHAIN := 0.55         # m of chain from the haft's end to the censer
var slung: Node3D
var bow_away := false           # in the Odditron: not in his hands, not on his back
var lantern: Node3D             # the belt lantern, once made (Crafting): at his left hip, for good
var dead_t := -1.0
var down_k := 0.0               # knocked down (Second Rising): 0 standing, 1 on the ground
var fall_axis := Vector3.RIGHT
var string_mesh := ImmediateMesh.new()
var clips: ZombieClips          # the Mixamo clips (null: all procedural)
var use_clips := true           # debug "Mixamo anims": off, the procedural body
var anim: HunterAnim
var _rig: Array = []
var _was_anim := false
var _was_melee := false
var _fade := 0.0                # s left crossfading from the other way of posing
var _snap := {}                 # part -> its orientation as the crossfade began; "hip": the torso's place
var _bow_rest := Transform3D()  # the bow on its forearm, as hung (the procedural body's)
var _nock_rest := Transform3D() # the nocked arrow on the bow, as made (head at its origin, +z to the head)
var _to_hand := false           # on the clips with the bow: the string follows the drawing hand this frame
var _arrow_on := false          # and an arrow's on it
var nock := Vector3.ZERO        # where the string's pulled to, in the bow's frame (+y back toward him)
var bow_meta: Dictionary
## On the clips the string follows the drawing (right) hand: it's in his fingers from the moment the draw clip
## brings the next arrow to the bow (NOCK_AT through HOLD_AT of the reload, see `_pose_anim`) and all through
## the aim hold, so the string and the arrow come back exactly as far and as fast as his arm does.
const HAND_AT := 0.29           # m down the right forearm to where the string sits in his fingers (the fist)
const NOCK_AT := 0.46           # of the reload: the draw clip's hand at the bow with the arrow (nearest the string)
const HOLD_AT := 0.56           # and the string in his fingers, coming back with them
const ARROW_REST := Vector3.ZERO   # where the arrow lies on the bow (its frame: the grip)
const HEAD_PAST := 0.16         # m the head stands past it at least (the arrow lengthens if drawn further)
const PULL_MAX := 1.4           # m the string is ever pulled from its rest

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
		hammer.transform = machete.transform
		hammer.visible = false
		penitent = _build_penitent()
		machete.get_parent().add_child(penitent)
		penitent.transform = machete.transform
		penitent.visible = false
	_show(false)
	if bow and not bow_meta.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = string_mesh
		# Lit by the scene's sky and ground fill (BhMat's hemi globals), so it dims with the hour and the
		# weather: flat unshaded, it shone near-white at night.
		var sh := Shader.new()
		sh.code = STRING_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("albedo", Color.html(bow_meta.string))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bow.add_child(mi)
		_draw_string(float(bow_meta.restY))


## Hang the belt lantern at his hip (or take it off). It rides the torso's pivot (his waist), so it turns
## with him.
func set_lantern(on: bool) -> void:
	if on == (lantern != null):
		return
	if not on:
		lantern.queue_free()
		lantern = null
		return
	lantern = Crafting.belt_lantern()
	lantern.position = LANTERN_AT
	lantern.rotation = Vector3(0.12, 0, 0.1)
	(P["torso"] as Node3D).add_child(lantern)


const LANTERN_AT := Vector3(0.21, -0.34, 0.02)   # off his left hip, under the belt


## Three's Euler (default order XYZ: R = Rx·Ry·Rz; YXZ: R = Ry·Rx·Rz) applied to a pivot.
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
	# a foot comes down as its leg goes from swing into stance: at the wrap walking forward, at `duty`
	# backpedalling, so the footstep sound lands with the foot either way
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
	if penitent:
		_pen_show(melee and melee_id == "penitent")
	if slung:
		slung.visible = melee and not bow_away


func pose(dt: float, pl: Player) -> void:
	position = pl.pos
	var mid := String(pl.melee.get("id", "machete"))
	if mid != melee_id:
		melee_id = mid
		_show(pl.weapon != "bow")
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
	if _to_hand:
		_string_to_hand(dt)   # (the arm as finally posed: after the crossfade and the hammer)
	_overload_orb(pl)


## The nocked arrow's head a ball of light when the next release is OVERLOAD's: a hot core, a halo, a light,
## breathing.
func _overload_orb(pl: Player) -> void:
	var on := nocked != null and nocked.visible and pl.alive and pl.overload_next()
	if on and orb == null:
		orb = Node3D.new()
		orb.position = Vector3(0, 0, -0.02)   # (the nocked arrow runs from its head at z 0 back to the nock at -0.92)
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
			orb.scale = Vector3(b, b, b / maxf(nocked.scale.z, 1e-3))   # (round on an arrow lengthened for the draw)


## The Penitent in the machete's grip (+y out of the fist): a short haft bound in brass, a ring at its end; its
## chain and censer hang from the ring free of him (top level, swung by `penitent_frame`): a brass censer, lidded,
## the lake's light in it showing at its seam and through slits in its lid, a light of its own.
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
	sh.ring(hs, Vector3(0, -0.04, 0), Vector3.UP, 0.08, 0.1, 0.02, Color("#8a7444"), 14)   # (its seam's frame)
	sh.mesh(hs, Grey.mat("#ffffff", "", true), _pen_head)
	var gs := Shapes.begin()
	sh.ring(gs, Vector3(0, -0.045, 0), Vector3.UP, 0.0, 0.105, 0.012, Color.WHITE, 14)   # the light at its seam
	for k in 4:
		var a := TAU * k / 4.0
		sh.ob(gs, Vector3(cos(a) * 0.082, 0.02, sin(a) * 0.082), Vector3(0.015, 0.06, 0.015), Vector3(0, -a, 0.35), "#ffffff")
	sh.mesh(gs, Lab._glow(Color("#7fe8ff"), 2.4), _pen_head)
	var l := OmniLight3D.new()
	l.light_color = Color("#7fd0ff")
	l.light_energy = 0.9
	l.omni_range = 3.2
	_pen_head.add_child(l)
	sh.free_root()
	return n


func _pen_show(on: bool) -> void:
	penitent.visible = on
	_pen_chain.visible = on
	_pen_head.visible = on
	if not on:
		_pen_p = Vector3.INF


## The Penitent's censer on its chain, from the haft's ring: a pendulum (verlet: gravity, a little drag, the chain's
## length held), so it trails his swings and hangs when he stands.
func penitent_frame(dt: float) -> void:
	if penitent == null or not penitent.visible or dt <= 0.0:
		return
	var anchor := penitent.global_transform * Vector3(0, 0.47, 0)
	if _pen_p == Vector3.INF:
		_pen_p = anchor + Vector3(0, -PEN_CHAIN, 0)
		_pen_prev = _pen_p
	var nxt := _pen_p + (_pen_p - _pen_prev) * 0.985 + Vector3(0, -9.8, 0) * dt * dt
	var d := nxt - anchor
	if d.length() > 1e-4:
		nxt = anchor + d.normalized() * PEN_CHAIN
	_pen_prev = _pen_p
	_pen_p = nxt
	var mid := (anchor + _pen_p) * 0.5
	var dir := (_pen_p - anchor).normalized()
	_pen_chain.global_position = mid
	_pen_chain.scale = Vector3(1, 1, PEN_CHAIN)
	_pen_chain.look_at(_pen_p, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var up := -dir
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_pen_head.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), _pen_p + dir * 0.02)


## Where the censer is (Game's sparks and smoke), INF if it isn't out.
func penitent_head() -> Vector3:
	return _pen_p if penitent and penitent.visible else Vector3.INF


## The sledgehammer in the machete's grip (its +y out of the fist): an ash haft held near its end, the iron head
## across it.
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


## Over the clips (or the procedural body): the sledgehammer's swing. Both arms on the haft: out off his back,
## up over his head, down hard, a beat, and away. Keys: armUR x y, armLR x, armUL x y, armLL x, torso pitch.
const HAMMER_KEYS := [
	[0.0, [-0.5, 0.2, -1.0, -0.4, -0.2, -0.9, 0.0]],
	[0.3, [-1.0, 0.55, -1.5, -1.0, -0.55, -1.5, 0.0]],      # out, held across him
	[0.62, [-2.75, 0.3, -1.1, -2.75, -0.3, -1.1, -0.18]],   # up over his head
	[0.74, [-1.2, 0.18, -0.1, -1.2, -0.18, -0.1, 0.38]],    # down
	[0.98, [-1.25, 0.18, -0.15, -1.25, -0.18, -0.15, 0.32]],
	[1.2, [-1.0, 0.55, -1.5, -1.0, -0.55, -1.5, 0.0]],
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
			k = k * k * k if i == 2 else k * k * (3.0 - 2.0 * k)   # the blow comes down fast
			v = []
			for j in (a[1] as Array).size():
				v.append(lerpf(float(a[1][j]), float(b[1][j]), k))
			break
	var parts := [["armUR", v[0], v[1]], ["armLR", v[2], 0.0], ["armUL", v[3], v[4]], ["armLL", v[5], 0.0]]
	for p: Array in parts:
		var n: Node3D = P[p[0]]
		var was := n.quaternion
		set_rot(p[0], p[1], p[2], 0.0)
		n.quaternion = was.slerp(n.quaternion, w)
	var torso: Node3D = P["torso"]
	torso.quaternion = torso.quaternion * Quaternion(Vector3.RIGHT, float(v[6]) * w)
	if w > 0.3:
		if bow:
			bow.visible = false
		if nocked:
			nocked.visible = false
		if machete:
			machete.visible = false
		if penitent:
			_pen_show(false)
		if slung:
			slung.visible = not bow_away


## The whole body from the clips (HunterAnim), the string and the nocked arrow as ever.
func _pose_anim(dt: float, pl: Player) -> void:
	var melee := pl.weapon != "bow"
	var aiming := pl.alive and not melee and (pl.aim_hold > 0.1 or ((pl.since_shot < Player.FACE_SHOT or pl.trigger) and not (pl.sprinting and pl.since_shot > 0.4)))
	var p := anim.update(dt, pl.facing, pl.step, pl.sprinting, aiming, pl.reload() if pl.cool > 0.0 and not melee else -1.0,
		pl.since_shot if not melee else 99.0)
	stepped = anim.stepped
	var mp := _melee_pose(pl, 0.0) if melee and pl.alive else PackedFloat32Array()
	if not mp.is_empty():
		p.torso = Quaternion(Vector3.UP, mp[3]) * (p.torso as Quaternion)   # into the cut (the legs stay as they go)
	var torso: Node3D = P["torso"]
	torso.position = p.hip
	torso.quaternion = p.torso
	for part: String in P:
		if part == "torso":
			continue
		var n: Node3D = P[part]
		n.quaternion = (p[anim.parents[part]] as Quaternion).inverse() * (p[part] as Quaternion)
		n.position = rest[part]
	if not mp.is_empty():
		# the machete: the right arm's the cut's, over the clips (the left swings as they have it)
		_show(true)
		var up := pl.switch_t / Melee.SWITCH_T
		set_rot("armUR", mp[0] + up * 0.9, mp[1], -0.1)
		set_rot("armLR", mp[2] * (1.0 - up * 0.5), 0.0, 0.0)
		if nocked:
			nocked.visible = false
		draw_vis = 0.0
		_set_draw(0.0, false, dt)
		return
	_show(false)
	if bow and p.has("handL"):
		# the bow in the left hand as the clips hold it (their wrist turns it; the forearm alone didn't)
		bow.transform = _bow_rest
		bow.global_basis = global_basis * Basis((p.handL as Quaternion) * anim.bow_in_hand)
	# an arrow on the string only with the bow up (aiming, shooting): down at his side it's slack and empty.
	# `draw_vis`: how much the string's in his fingers (0 at rest, 1 at the hand: `_string_to_hand`)
	var ready := pl.cool <= 0.0 and pl.ammo > 0 and anim.aim_w > 0.5
	var up := smoothstep(0.5, 0.9, anim.aim_w)
	if pl.cool > 0.0:
		# nocking the next as the draw clip plays: the arrow's on and the string in his fingers once the clip
		# has the hand at the bow, then back with it (the reload drives both, so they can't drift apart)
		var r := pl.reload()
		_arrow_on = pl.ammo > 0 and anim.aim_w > 0.5 and r >= NOCK_AT
		draw_vis = smoothstep(NOCK_AT, HOLD_AT, r) * up if _arrow_on else 0.0
	else:
		_arrow_on = ready
		draw_vis += ((up if ready else 0.0) - draw_vis) * (1.0 - exp(-dt * (10.0 if ready else 30.0)))
	_to_hand = true


## The procedural body (the web game's): gait, hips toward travel, the arms for the bow or the machete.
func _pose_procedural(dt: float, pl: Player) -> void:
	if bow:
		bow.transform = _bow_rest
	var dx := pl.step.x
	var dz := pl.step.y
	var dist := sqrt(dx * dx + dz * dz)
	var sp := dist / dt if dt > 0.0 else 0.0
	# legs turn toward travel (torso keeps aiming); past 90° we backpedal instead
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
	var pitch := 0.22 if pl.sprinting else 0.04 * sw + 0.08 * e
	var torso: Node3D = P["torso"]
	var drop := gait(along, sp, dt, pitch)
	torso.position = Vector3(0, rest["torso"].y - drop - 0.05 * e, 0)

	var aiming := pl.aim_hold > 0.1 or ((pl.since_shot < 1.4 or pl.trigger) and not (pl.sprinting and pl.since_shot > 0.4))
	aim_blend += ((1.0 if aiming else 0.0) - aim_blend) * (1.0 - exp(-dt * 12.0))
	var b := aim_blend
	var arm_swing := sin(phase) * sw * (1.4 if pl.sprinting else 0.7)
	var melee := pl.weapon != "bow"
	var mp := _melee_pose(pl, arm_swing) if melee else PackedFloat32Array()
	var torso_yaw: float = mp[3] if melee else -0.25 * b - 0.2 * e
	set_rot("torso", pitch, torso_yaw, euler_of("torso").z)
	# turn the hips (leg joints + swing plane) toward travel so strafing legs don't cross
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
	var up := pl.switch_t / Melee.SWITCH_T
	if melee:
		set_rot("armUR", mp[0] + up * 0.9, mp[1], -0.1)
		set_rot("armLR", mp[2] * (1.0 - up * 0.5), 0.0, 0.0)
		set_rot("armUL", -0.45 - arm_swing * 0.4 + (-0.35 if pl.swing_t >= 0.0 else 0.0), -mp[1] * 0.3, 0.15)
		set_rot("armLL", -0.7, 0.0, 0.0)
		if nocked:
			nocked.visible = false
		return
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


## Right-arm machete pose (armUR.x, armUR.y, armLR.x, torso yaw): guard -> wind-up -> fast cut ->
## recover. Flat sweeps read best from above, so the blade stays near shoulder height.
func _melee_pose(pl: Player, arm_swing: float) -> PackedFloat32Array:
	var s := pl.swing_t
	var G := PackedFloat32Array([-0.5 + arm_swing * 0.3, 0.15, -1.0, 0.0])
	var fore := pl.swing_side > 0
	var W := PackedFloat32Array([-1.9, -1.25, -1.1, -0.65] if fore else [-1.45, 1.35, -1.6, 0.6])
	var F := PackedFloat32Array([-1.45, 1.2, -0.2, 0.65] if fore else [-1.4, -1.3, -0.15, -0.65])
	if s < 0.0:
		return G
	if s < 0.3:
		return _mix(G, W, smoothstep(0.0, 1.0, s / 0.3))
	if s < 0.5:
		return _mix(W, F, 1.0 - pow(1.0 - (s - 0.3) / 0.2, 3.0))
	return _mix(F, G, smoothstep(0.0, 1.0, (s - 0.5) / 0.5))


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in a.size():
		out.append(a[i] + (b[i] - a[i]) * k)
	return out


## Facing while alive; once dead, over onto the ground about the feet, the way he was knocked. Knocked
## down (Second Rising: Player.downed), over the same way, and up again when it's over.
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


## Which way he goes over: the way he was knocked, else backwards.
static func _fall_axis(pl: Player) -> Vector3:
	var d := Vector3(pl.vel.x, 0, pl.vel.z)
	d = d.normalized() if d.length() > 0.2 else -Vector3(sin(pl.facing), 0, cos(pl.facing))
	return Vector3.UP.cross(d).normalized()


## The string's nocking point pulled back by d (0..1), wobbling after a release.
func _set_draw(d: float, ready: bool, dt: float) -> void:
	vib = maxf(0.0, vib - dt * 3.0)
	var wobble := sin(vib * 90.0) * 0.08 * vib if vib > 0.0 else 0.0
	var mid_y := float(bow_meta.get("restY", 0.24)) + d * 0.5 + wobble
	if nocked:
		nocked.visible = ready
		nocked.transform = _nock_rest
		nocked.position.y = mid_y + float(bow_meta.get("nockY", -0.9))
	_draw_string(mid_y)


## Where the string sits in his drawing fingers: the right fist, in the bow's frame.
func drawing_hand() -> Vector3:
	var fist := (P["armLR"] as Node3D).global_transform * Vector3(0, -HAND_AT, 0)
	return bow.global_transform.affine_inverse() * fist if bow else fist


## On the clips: the string's nocking point pulled from its rest to the drawing hand by `draw_vis` (all the
## way: in his fingers), wobbling after a release; the arrow from there through its rest on the bow, its head
## past the bow (lengthened if he draws past the arrow's own length: the clips' anchor is at his cheek).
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
	hand.y = maxf(hand.y, rest_mid.y)   # (never pushed forward of its rest)
	nock = rest_mid + (hand - rest_mid).limit_length(PULL_MAX) * draw_vis + Vector3(0, wobble, 0)
	_draw_string_through(nock)
	if nocked == null:
		return
	nocked.visible = _arrow_on and bow.visible
	if not nocked.visible:
		return
	var to_rest := ARROW_REST - nock
	var z := to_rest.normalized()            # the arrow's +z: from its nock to its head
	var x := (Vector3.RIGHT - z * z.dot(Vector3.RIGHT)).normalized()
	var head_back := -float(bow_meta.get("nockY", -0.9))   # its head this far ahead of the string
	var s := maxf(1.0, (to_rest.length() + HEAD_PAST) / head_back)
	nocked.transform = Transform3D(Basis(x, z.cross(x), z * s), nock + z * head_back * s)


func _draw_string(mid_y: float) -> void:
	if bow_meta.is_empty():
		return
	var a: Array = bow_meta.tips[0]
	var c: Array = bow_meta.tips[1]
	_draw_string_through(Vector3((a[0] + c[0]) * 0.5, mid_y, (a[2] + c[2]) * 0.5))


## The string from tip to tip through `mid` (the bow's frame).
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


## Where an arrow leaves the bow, in world space.
func bow_tip() -> Vector3:
	if not bow:
		return global_position + Vector3(0, 1.2, 0)
	var t: Array = bow_meta.get("tip", [0, -0.12, 0])
	return bow.global_transform * Vector3(t[0], t[1], t[2])
