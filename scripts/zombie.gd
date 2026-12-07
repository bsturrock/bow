class_name Zombie
extends Node3D
## One zombie (port of the web Zombie, entities.js): claws out of the ground, paths to the hunter
## (flow field beyond 3 m or out of sight, straight at him close up), swipes when in reach, staggers
## when hit. Walkers, brutes and hulks move with the baked Mixamo clips — the walk advances by the
## distance actually travelled over the planted foot's sweep speed, so that foot stays put, and the
## hips settle so the lower sole is on the ground — and joggers and runners with the web game's
## procedural stride-matched gait. The lurching and limping clips are slow by nature: walkers that
## get one are capped at what it can cover (about 0.85 m/s); the hunched shuffle goes faster. Every zombie attacks with a clip; the blow lands on the clip's
## hit frame, so stepping out of reach during the wind-up dodges it.
## Killed, every part still on it goes limp as one ragdoll. A limb can come off while it lives (the
## limb becomes its own ragdoll); a zombie that loses a leg drops and crawls on its hands, slower, and
## bites from closer.

const RISE := 1.5
const LEG := 0.93               # hip pivot to sole at scale 1
const RADIUS := 0.36
const ATTACK_EVERY := 1.0
const WINDUP := 0.45            # swing start -> blow lands
const DODGE := 0.5              # the blow still lands this far past reach
# how fast each walk may play, and how much wider its stride may swing before that (the lurch and
# the limp are lopsided: widening them makes the planted foot skate)
const WALKS := { "walk_a": [2.4, 1.0], "walk_b": [2.4, 1.0], "walk_c": [2.0, 1.35], "edmund_walk": [1.6, 1.0], "boss_walk": [2.0, 1.0], "boss_run": [2.0, 1.0] }
const LIFT := 0.02              # soles rest this far above the ground
const LEAP_R := 7.5             # m: a lake alien springs at him from within this (it closes mostly in leaps)
const LEAP_T := 0.6             # s in the air
const LEAP_SPEED := 9.0         # m/s across the ground in a leap
const LEAP_UP := 0.9            # m: the top of the arc
const SPLAY := 1.15             # rad its legs stand out from its body (a water spider's)
const EMERGE_T := 0.85          # s: out of the water in one bound onto the shore
# crawlers (spec): slower, lower, bite from closer, same damage
const CRAWL_SPEED := { "knight": 0.9, "walker": 0.9, "brute": 0.95, "hulk": 1.0, "jogger": 1.2, "runner": 1.4 }
const BITE := 1.1
const DOWN_T := 0.4             # seconds to drop to the ground once a leg goes
const CRAWL_STRIDE := 0.55      # m per pull of the arms (scale 1)
# hp multiplies the wave's base health. dmg: a blow: the commons kill in 3 (100 hp) or 4 (Hallowed Flesh, 150),
# the big ones in 2 or 3, the hulk in 2 either way
const VARIANTS := {
	"walker": { "speed": [0.85, 1.35], "hp": 1.0, "dmg": 40.0, "scale": [0.9, 1.05], "lean": 0.2, "arms": -1.35,
		"walks": ["walk_a", "walk_b", "walk_c"], "attacks": ["attack_a", "attack_b"] },
	"jogger": { "speed": [2.0, 2.6], "hp": 1.0, "dmg": 45.0, "scale": [0.92, 1.05], "lean": 0.32, "arms": -1.1,
		"walks": [], "attacks": ["attack_a"] },
	"runner": { "speed": [3.8, 4.6], "hp": 0.8, "dmg": 45.0, "scale": [0.88, 1.0], "lean": 0.5, "arms": null,
		"walks": [], "attacks": ["attack_a"] },
	"brute": { "speed": [1.2, 1.6], "hp": 3.0, "dmg": 55.0, "scale": [1.3, 1.36], "lean": 0.25, "arms": -1.2,
		"walks": ["walk_c"], "attacks": ["attack_b"] },
	# a knight: a big one in full plate (Armor), slow and heavy-handed
	"knight": { "speed": [1.0, 1.3], "hp": 3.0, "dmg": 65.0, "scale": [1.28, 1.34], "lean": 0.18, "arms": -1.2,
		"walks": ["walk_c"], "attacks": ["attack_b"] },
	# the lake round's lake aliens: on all fours on the zombie's own skeleton (so arrows and ragdolls work as ever),
	# their own body (_alien_look), leaping at him (LEAP_*)
	"lurker": { "speed": [2.2, 2.8], "hp": 0.45, "dmg": 20.0, "scale": [1.2, 1.32], "lean": 0.0, "arms": null,
		"walks": [], "attacks": [], "quad": true },
	# the gaoler (Gaoler): a walker in hood and jerkin, lantern and keys, the lift's cog on him
	"gaoler": { "speed": [0.95, 1.3], "hp": 1.5, "dmg": 40.0, "scale": [1.06, 1.1], "lean": 0.15, "arms": -1.3,
		"walks": ["walk_a", "walk_b"], "attacks": ["attack_a", "attack_b"] },
	# Brother Edmund (Edmund): alive in his cage, and the boss he becomes (his moves are Edmund's; these give his
	# clips, his lean, his blow)
	"edmund": { "speed": [0.5, 0.5], "hp": 1.0, "dmg": 0.0, "scale": [1.0, 1.0], "lean": 0.1, "arms": null,
		"walks": ["edmund_walk"], "attacks": ["edmund_drink"] },   # (his own: the user's drunken walk, and the ale drunk)
	"edmund_boss": { "speed": [1.1, 1.1], "hp": 1.0, "dmg": 90.0, "scale": [3.0, 3.0], "lean": 0.3, "arms": -0.9,
		"walks": ["boss_walk"], "attacks": ["boss_swipe"] },   # (the user's Mixamo mutant: Edmund plays the rest)
	"hulk": { "speed": [1.6, 2.0], "hp": 7.0, "dmg": 80.0, "scale": [1.62, 1.7], "lean": 0.3, "arms": -0.9,
		"walks": ["walk_c"], "attacks": ["attack_b"] },
}

var variant := "walker"
var V: Dictionary
var body_scale := 1.0
var speed := 1.0
var dmg := 10.0
## line of sight (Sight): how much it's drawn (1 whole, 0 not at all; -1 not decided yet), whether the
## hunter sees it, its last sight line and when it's next looked at, and its meshes and what's in them
var seen := -1.0
var seen_want := false
var seen_los := false
var look_t := 0.0
var geo: Array = []
var dmg_in := 1.0               # the share of any blow it takes (Edmund, fed by the pylons: a tenth)
var heavy := false              # too big to shove, throw, freeze or take apart (Edmund)
var driver: Object              # something else moves it (Edmund): its `drive(z, dt, ctx)` instead of the hunt
var hp := 100.0:
	set(v):
		if v < hp:   # a blow, wherever it came from (Combat, Effects): scaled by dmg_in, told to its driver
			var raw := hp - v
			v = hp - raw * dmg_in
			if driver and driver.has_method("on_damage"):
				driver.on_damage(self, raw)
		hp = v
var max_hp := 100.0
var alive := true
var lost := 0.0                 # seconds spent far from the hunter (Horde recycles)
## A beat walked instead of the hunt (the gaoler, who never aggroes, just
## patrols): its points in turn, a field to each (patrol_nav), a pause at each; never a swing at him. Not
## counted in the wave (Horde). `fade_out` at a wave's end: it sinks into the ground and is gone.
var resident := ""              # an area it keeps to and isn't counted in the waves for (the smith, upstairs at the inn)
var dormant := false            # a resident with the hunter away: it stands where it is (Game)
var patrol: Array = []          # Vector2 points, walked in a loop
var patrol_i := 0
var patrol_nav: Nav
var patrol_wait := 0.0
const FADE_T := 2.5             # s to sink away
var fade_t := -1.0              # s into fading, -1 not
var radius := RADIUS
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var step := Vector2.ZERO        # real displacement this frame (drives the legs)
var facing := 0.0
var t := 0.0
var seed_ := 0.0
var rise := 0.0
var stagger := 0.0
var air: Ragdoll                # thrown (a gravity wave): limp in the air till it lands, then up again (launch)
var air_t := 0.0
var _air_parts: Array = []      # [index, name, mesh, its parent, its local transform]: to put it back together
var attack_t := 0.6
var steer_dir := Vector2(0, 1)
var steer_t := 0.0
var los := false
var dist := 99.0

var look: Node3D
var parts := PackedStringArray()
var piv: Array[Node3D] = []
var meshes: Array[MeshInstance3D] = []
var half: Array[Vector3] = []
var clips: ZombieClips
var walk := ""                  # walk clip, "" = procedural gait
var walk_speed := 0.3           # m/s the walk clip covers at rate 1 for this body (average)
var stride := 1.0
var attack := ""
var atk := -1.0                 # clip time into the attack, -1 = not attacking
var atk_len := 1.0
var atk_hit := 0.5
var atk_rate := 1.0
var atk_done := false
var clip_t := 0.0
var w_move := 0.0
var w_atk := 0.0
var q: Array[Quaternion] = []
var q_tmp: Array[Quaternion] = []
var q_idle: Array[Quaternion] = []
var hip_idle := Vector3(0, 0.95, 0)
var idx := {}                   # part name -> index
var sockets: Array[Vector3] = [] # hip sockets (legUL, legUR) in torso space
var knee := Vector3(0, -0.44, 0)
var shin := Vector3(0, -0.49, 0)
var phase := 0.0
var sw := 0.0
var duty := 0.62
var last_drop := 0.0
var corpses: Corpses            # where its ragdoll goes when it dies (Horde sets it)
var corpse: Ragdoll             # its body once it's down
var defs_by := {}               # part name -> rig def (size, mass, cone, twist, flags)
var off := {}                   # part name -> true once it has come off (severed or destroyed)
var crawler := false
var quad := false               # on all fours (the lake aliens)
var leap_t := -1.0              # s into a leap, -1 not leaping
var leap_cd := 1.0              # s before it can leap again
var leap_dir := Vector2.ZERO
var hop := 0.0                  # m off the ground (a leap, the bound out of the water)
var quad_phase := 0.0
var emerge := {}                # { from, to } the bound out of the water, t its s
var emerge_t := -1.0
var crawl_k := 0.0              # 0 standing.. 1 down on the ground
var crawl_phase := 0.0
var _stand_q: Array[Quaternion] = []
# bow perk statuses (Effects keeps them): seconds left, and their bookkeeping
var burn := 0.0
var burn_dps := 0.0
var burn_tick := 0.0
var spread_t := 0.0
var flame_t := 0.0
var chill := 0.0                # chilled: it wades (Effects.CHILL_SLOW)
var frozen := 0.0               # frozen solid: a statue until it thaws
var shock := 0.0                # locked up by lightning: it twitches
var acid := 0.0                 # corroding (ACID): seconds left
var acid_dps := 0.0
var acid_tick := 0.0
var void_mark := 0.0            # marked (VOID): s left; it bursts when it dies (Effects)
var void_dmg := 0.0             # the arrow's damage it was marked with
var void_hole := false          # VOID's major: it collapses into a black hole
var melting := false            # it dies melting (ACID's roll): no body left, a hissing puddle
var armor := {}                 # part -> { kind, hp, max, node, mat, rest } (Armor)
var armor_fell: Array = []      # pieces come off since Game last looked: { part, at, kind }
var crust: Array = []           # ice on the body (children of its part meshes)


## The 8 zombie looks from zombies.glb, detached and ready to duplicate (materials when `slice`).
static func load_looks(slice: Slice) -> Array:
	var src := Slice.load_glb(Slice.DIR + "zombies.glb")
	if slice:
		slice.dress(src)
	# glTF import makes names unique across the file (P_torso2...): strip the suffix per look
	for n in src.find_children("*", "", true, false):
		var nm := String(n.name)
		if nm.begins_with("P_") or nm.begins_with("M_"):
			n.name = nm.rstrip("0123456789")
	var out: Array = []
	for z in src.find_children("Z*", "", true, false):
		z.get_parent().remove_child(z)
		for n in z.find_children("*", "", true, false):
			n.owner = z
		out.append(z)
	src.free()
	return out


static func _e(x: float, y: float, z: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, x) * Quaternion(Vector3.UP, y) * Quaternion(Vector3.BACK, z)


func setup(look_: Node3D, defs: Array, clips_: ZombieClips, variant_: String, base_hp: float, at: Vector3,
		rising := false, face_to := Vector3.ZERO) -> Zombie:
	variant = variant_
	V = VARIANTS[variant]
	body_scale = randf_range(V.scale[0], V.scale[1])
	speed = randf_range(V.speed[0], V.speed[1])
	dmg = V.dmg
	hp = base_hp * float(V.hp)
	max_hp = hp
	radius = RADIUS * body_scale
	seed_ = randf() * 10.0
	phase = randf() * 6.0
	clips = clips_
	look = look_
	look.position = Vector3.ZERO
	look.scale = Vector3.ONE * body_scale
	add_child(look)
	parts = clips.parts
	var sizes := {}
	for d: Dictionary in defs:
		defs_by[d.name] = d
		sizes[d.name] = Vector3(d.size[0], d.size[1], d.size[2])
		if d.name == "legUL" or d.name == "legUR":
			sockets.append(Vector3(d.joint[0], d.joint[1], d.joint[2]))
		if d.name == "legLL":
			knee = Vector3(d.joint[0], d.joint[1], d.joint[2])
			shin = Vector3(0, float(d.offset[1]) - float(d.size[1]) * 0.5, 0)
	for i in parts.size():
		var p := parts[i]
		idx[p] = i
		var n: Node3D = look.find_child("P_" + p, true, false)
		n.rotation_order = EULER_ORDER_XYZ
		piv.append(n)
		meshes.append(look.find_child("M_" + p, true, false) as MeshInstance3D)
		half.append(sizes.get(p, Vector3.ONE * 0.2) * 0.5)
	q.resize(parts.size())
	q_tmp.resize(parts.size())
	q_idle.resize(parts.size())
	pick_clips()
	quad = bool(V.get("quad", false))
	if quad:
		atk_len = 0.45
		atk_hit = 0.2
		atk_rate = 1.0
		leap_cd = randf_range(0.5, 1.5)
		_alien_look()
		light_eyes(Horde.LAKE_EYES)   # (however it came: the lake round, a debug spawn)
	pos = at
	if face_to != at:
		facing = atan2(face_to.x - at.x, face_to.z - at.z)
	if rising:
		rise = RISE
		pos.y = -1.9 * body_scale
	_animate(0.0)
	_sync()
	return self


var eyes: Array = []            # its lit eyes' nodes (light_eyes): the points and their halos
static var _dead_eye: Material
const EYE_MATS := ["BH328"]     # the look models' own eyes (zombies.glb: two small red unlit meshes on the head)


## Its eyes go out (dead, or its head off): the model's red eyes and any lit ones (light_eyes) dull to grey, the
## halos gone (user, 2026-12-05).
func dull_eyes() -> void:
	if _dead_eye == null:
		_dead_eye = BhMat.make(BhMat.info({ "color": "#5c5b56" }), true, false, true, [])
	var head := mesh_of("torso" if quad else "head")
	if head:
		for c: Node in head.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			var src: Material = mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			if src and EYE_MATS.has(src.resource_name):
				mi.material_override = _dead_eye
	for e: Variant in eyes:
		if not is_instance_valid(e):
			continue
		var mi := e as MeshInstance3D
		if mi.mesh is QuadMesh:
			mi.visible = false
		else:
			mi.material_override = _dead_eye
	eyes.clear()


## Eyes alight (the lake round, Horde): two hot points of `c` on the face, through a helm's slit if it wears
## one, and a soft halo round each.
func light_eyes(c: Color) -> void:
	var head := mesh_of("torso" if quad else "head")   # (a lake alien's eyes are on its body, over the maw)
	if head == null:
		return
	var h: Vector3 = half[idx.torso if quad else idx.head]
	var helm := armor.has("head") if "armor" in self else false
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(c.r * 3.0, c.g * 3.0, c.b * 3.0)
	hot.disable_fog = true
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.disable_fog = true
	halo.albedo_color = Color(c.r, c.g, c.b, 0.45)
	var dot := BoxMesh.new()
	dot.size = Vector3(0.04, 0.028, 0.012)
	var glow := QuadMesh.new()
	glow.size = Vector2(0.16, 0.16)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * h.x * 0.4, h.y * (0.25 if helm else 0.2), h.z * (1.27 if helm else 1.02))
		if quad:   # over the maw, wide set
			at = Vector3(s * h.x * 0.5, h.y * 0.95, -h.z * 0.75)   # over the maw, on its back
		var e := MeshInstance3D.new()
		e.mesh = dot
		e.material_override = hot
		eyes.append(e)
		e.position = at
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(e)
		var g := MeshInstance3D.new()
		g.mesh = glow
		g.material_override = halo
		eyes.append(g)
		g.position = at + Vector3(0, 0, 0.02)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(g)


## Dead: its body is a ragdoll now and this node can go.
func gone() -> bool:
	return not alive or fade_t >= FADE_T


## Sink away (the gaoler, at a wave's end): gone once it's under.
func fade_out() -> void:
	if fade_t < 0.0:
		fade_t = 0.0


## Walk to point `i` of the beat next; one a shut gate cuts off is skipped (none reachable: stand).
func patrol_to(i: int) -> void:
	for k in patrol.size():
		patrol_i = (i + k) % patrol.size()
		var p: Vector2 = patrol[patrol_i]
		if patrol_nav == null:
			return
		patrol_nav.update(p.x, p.y)
		if patrol_nav.dist_at(pos.x, pos.z) < Nav.FAR:
			return


func _update_patrol(dt: float, grid: WorldGrid) -> void:
	dist = 99.0
	los = false
	stagger = maxf(0.0, stagger - dt)
	var p: Vector2 = patrol[patrol_i]
	var to := p - Vector2(pos.x, pos.z)
	var sp := 0.0
	var d := Vector2.ZERO
	if patrol_wait > 0.0:
		patrol_wait -= dt
		facing += sin(t * 0.9 + seed_) * dt * 0.6   # looking about
	elif to.length() < 1.0:
		patrol_wait = randf_range(1.5, 4.0)
		patrol_to(patrol_i + 1)
	else:
		d = to.normalized()
		if patrol_nav and patrol_nav.dist_at(pos.x, pos.z) < Nav.FAR:
			var n := patrol_nav.dir_to(pos.x, pos.z)
			if n != Vector2.ZERO:
				d = n
		steer_t -= dt
		if steer_t <= 0.0:
			steer_t = 0.2 + randf() * 0.1
			steer_dir = grid.steer(pos, d.x, d.y, radius, 1.4)
		d = steer_dir
		var cold := Effects.CHILL_SLOW if chill > 0.0 else 1.0
		sp = speed * 0.8 * cold * (0.1 if stagger > 0.0 else 1.0)
	_move_toward(d.x, d.y, sp, 6.0, dt, grid)
	if sp > 0.0:
		facing = lerp_angle(facing, atan2(d.x, d.y), 1.0 - exp(-dt * 4.0))
	atk = -1.0
	_animate(dt)
	_sync()


## ctx: { player: Player, grid: WorldGrid, nav: Nav (or null), others: Array of Zombie,
##        hurt_player: Callable(dmg: float, src: Zombie) }
func update(dt: float, ctx: Dictionary) -> void:
	t += dt
	var grid: WorldGrid = ctx.grid
	if not alive:
		return
	if emerge_t >= 0.0:
		_update_emerge(dt)
		return
	if rise > 0.0:
		_update_rise(dt)
		return
	if air:
		air_t += dt
		var torso: Dictionary = air.by_name.get("torso", {}) if is_instance_valid(air) else {}
		if torso.is_empty() or not is_instance_valid(torso.body):
			_land(grid)
			return
		var b: RigidBody3D = torso.body
		pos = Vector3(b.global_position.x, 0, b.global_position.z)   # where it is, for the horde and the voices
		step = Vector2.ZERO
		if (air_t > 0.8 and b.linear_velocity.length() < 1.0 and b.global_position.y < 0.7) or air_t > 3.5:
			_land(grid)
		return
	if frozen > 0.0:
		return  # frozen solid: a statue until it thaws (Effects counts it down)
	if fade_t >= 0.0:
		fade_t += dt
		var k := clampf(fade_t / FADE_T, 0.0, 1.0)
		pos.y = -2.0 * k * k
		var lamp := find_child("Gaoler_light", true, false) as OmniLight3D
		if lamp:
			lamp.light_energy = 2.4 * (1.0 - k)
		_sync()
		return
	if not patrol.is_empty():
		_update_patrol(dt, grid)
		return
	if driver:
		driver.drive(self, dt, ctx)
		return
	if dormant:   # (a resident, the hunter gone out of its building: it waits)
		step = Vector2.ZERO
		_animate(dt)
		_sync()
		return
	var pl: Player = ctx.player
	var tx: float
	var tz: float
	if pl.alive:
		tx = pl.pos.x - pos.x
		tz = pl.pos.z - pos.z
		dist = maxf(sqrt(tx * tx + tz * tz), 1e-4)
		tx /= dist
		tz /= dist
	else:
		tx = sin(seed_ + t * 0.2)
		tz = cos(seed_ + t * 0.2)
		dist = 99.0
	steer_t -= dt
	if steer_t <= 0.0:
		steer_t = 0.2 + randf() * 0.1
		# close up, a wall between us means go round by the door, and no swiping through it
		los = pl.alive and dist < 4.0 and not grid.wall_between(pos.x, pos.z, pl.pos.x, pl.pos.z)
		if dist > 2.2 or not los:
			var d := Vector2(tx, tz)
			var nav: Nav = ctx.get("nav")
			if pl.alive and (dist > 3.0 or not los) and nav:
				var n := nav.dir_to(pos.x, pos.z)
				if n != Vector2.ZERO:
					d = n
			steer_dir = grid.steer(pos, d.x, d.y, radius, 1.4)
		else:
			steer_dir = Vector2(tx, tz)
	var dx := steer_dir.x
	var dz := steer_dir.y
	for o: Zombie in ctx.others:
		if o == self or not o.alive or o.rise > 0.0:
			continue
		var ox := pos.x - o.pos.x
		var oz := pos.z - o.pos.z
		var d2 := ox * ox + oz * oz
		var m := radius + o.radius + 0.15
		if d2 < m * m and d2 > 1e-6:
			var d := sqrt(d2)
			dx += ox / d * (m - d) * 3.0
			dz += oz / d * (m - d) * 3.0
	var reach := BITE if crawler else 1.15 * body_scale
	if crawler:
		crawl_k = minf(1.0, crawl_k + dt / DOWN_T)
	stagger = maxf(0.0, stagger - dt)
	var cold := Effects.CHILL_SLOW if chill > 0.0 else 1.0
	var sp := speed * cold * (0.1 if stagger > 0.0 or (crawler and crawl_k < 1.0) else 1.0) * (0.0 if dist < reach * 0.85 else 1.0)
	var accel := 6.0
	if quad:
		leap_cd -= dt
		if leap_t < 0.0 and leap_cd <= 0.0 and pl.alive and dist > 1.8 and dist < LEAP_R and stagger <= 0.0 \
				and not grid.wall_between(pos.x, pos.z, pl.pos.x, pl.pos.z):
			leap_t = 0.0
			leap_dir = Vector2(tx, tz)
		if leap_t >= 0.0:
			leap_t += dt
			hop = sin(clampf(leap_t / LEAP_T, 0.0, 1.0) * PI) * LEAP_UP
			if leap_t >= LEAP_T:
				leap_t = -1.0
				hop = 0.0
				leap_cd = randf_range(0.9, 1.7)
			else:
				dx = leap_dir.x
				dz = leap_dir.y
				sp = LEAP_SPEED
				accel = 30.0
	_move_toward(dx, dz, sp, accel, dt, grid)
	var f := steer_dir if dist > 4.0 else Vector2(tx, tz)
	facing = lerp_angle(facing, atan2(f.x, f.y), 1.0 - exp(-dt * 6.0))

	# swipe: the timer runs while in reach and in sight; the blow lands on the clip's hit frame
	if pl.alive and dist < reach + 0.25 and stagger <= 0.0 and los and (not crawler or crawl_k >= 1.0):
		attack_t -= dt
		if attack_t <= 0.0 and atk < 0.0:
			attack_t = ATTACK_EVERY
			atk = 0.0
			atk_done = false
	else:
		attack_t = minf(attack_t + dt, 0.5)
	if atk >= 0.0:
		atk += dt * atk_rate
		if not atk_done and atk >= atk_hit:
			atk_done = true
			if pl.alive and dist < reach + DODGE and los:
				ctx.hurt_player.call(dmg, self)
		if atk >= atk_len:
			atk = -1.0
	_animate(dt)
	_sync()


func _move_toward(dx: float, dz: float, sp: float, accel: float, dt: float, grid: WorldGrid) -> void:
	var a := 1.0 - exp(-dt * accel)
	var p0 := pos
	vel.x += (dx * sp - vel.x) * a
	vel.z += (dz * sp - vel.z) * a
	pos.x += vel.x * dt
	pos.z += vel.z * dt
	pos = grid.resolve(pos, radius)
	# real displacement (after collision) drives the legs, so walking into a wall doesn't moonwalk
	step = Vector2(pos.x - p0.x, pos.z - p0.z)


## Hit and still standing: stagger and get shoved; a hit during the wind-up spoils the swing.
func hurt(dir: Vector3, power: float) -> void:
	if heavy:   # a flinch, no more
		return
	stagger = 0.25 + 0.45 * power
	vel += Vector3(dir.x, 0, dir.z) * (2.0 + 5.0 * power)
	if atk >= 0.0 and not atk_done:
		atk = -1.0


## Thrown by a gravity wave (Heaven's Wrath, Second Rising): every part still on it goes limp as a ragdoll
## flying off at `v`, tumbling; once it lands it stands up again where it fell (update), dazed. Not while
## rising, frozen or already in the air. Not a corpse: arrows pass it in the air.
func launch(v: Vector3, spin := 6.0) -> bool:
	if not alive or air or rise > 0.0 or frozen > 0.0 or heavy:
		return false
	pos.y = maxf(pos.y, 0.0)
	_sync()
	_air_parts = []
	var parts_in: Array = []
	for nm: String in _subtree("torso"):
		var i: int = idx[nm]
		var m := meshes[i]
		if m == null or not is_instance_valid(m):
			continue
		_air_parts.append([i, nm, m, m.get_parent(), m.transform])
		parts_in.append({ "name": nm, "def": defs_by[nm], "mesh": m, "joint": piv[i].global_position,
			"parent": str(defs_by[nm].get("parent", "")) })
		meshes[i] = null
	if parts_in.is_empty():
		return false
	air = Ragdoll.new()
	get_parent().add_child(air)
	air.build(parts_in, body_scale, v)
	var torso: Dictionary = air.by_name.get("torso", {})
	if not torso.is_empty():
		var side := Vector3(v.x, 0, v.z).cross(Vector3.UP).normalized()
		(torso.body as RigidBody3D).angular_velocity = side * -spin
	air_t = 0.0
	atk = -1.0
	stagger = 0.0
	return true


## Landed: its parts back on it where the ragdoll's torso lies, standing again, hunched and dazed a moment.
func _land(grid: WorldGrid) -> void:
	var at := pos
	var torso: Dictionary = air.by_name.get("torso", {}) if air else {}
	if not torso.is_empty() and is_instance_valid(torso.body):
		at = (torso.body as Node3D).global_position
	for a: Array in _air_parts:
		var m: MeshInstance3D = a[2]
		var par: Node = a[3]
		if is_instance_valid(m) and is_instance_valid(par):
			m.reparent(par, false)
			m.transform = a[4]
			meshes[int(a[0])] = m
	_air_parts = []
	if air and is_instance_valid(air):
		air.queue_free()
	air = null
	pos = grid.resolve(Vector3(at.x, 0, at.z), radius) if grid else Vector3(at.x, 0, at.z)
	vel = Vector3.ZERO
	stagger = 1.3   # hunched, getting its feet
	_sync()


## Down: every part still on it goes limp as one ragdoll carrying its momentum (Combat adds the shove).
## Killed in the air, the ragdoll it's flying as is its corpse.
func die(_dir: Vector3, _power: float) -> Ragdoll:
	alive = false
	atk = -1.0
	dull_eyes()
	if air:
		corpse = air
		air = null
		_air_parts = []
		if corpses and is_instance_valid(corpse):
			corpse.on_pool = corpses.on_pool
			corpses.list.append(corpse)
		return corpse
	pos.y = maxf(pos.y, 0.0)  # never make ragdoll bodies under the ground plane
	_sync()
	corpse = _ragdoll(_subtree("torso"), Vector3(vel.x, 0, vel.z))
	return corpse


## A limb comes off while it lives: `part` and everything below it become a ragdoll flung off with its
## momentum; losing a leg drops it into a crawler. Null if that part can't come off (or already has).
func sever(part: String) -> Ragdoll:
	if not alive or off.has(part) or not defs_by.has(part) or not defs_by[part].get("limb", false):
		return null
	pos.y = maxf(pos.y, 0.0)
	_sync()
	if _subtree(part).has("torso" if quad else "head"):
		dull_eyes()
	var rd := _ragdoll(_subtree(part), Vector3(vel.x, 0, vel.z))
	if defs_by[part].get("leg", false) and not crawler:
		crawler = true
		crawl_k = 0.0
		speed = float(CRAWL_SPEED.get(variant, 0.9))
		# the bite is its own move: a lunge from the ground, landing halfway through
		attack = ""
		atk = -1.0
		atk_len = 0.7
		atk_hit = 0.35
		atk_rate = 1.0
		attack_t = 0.6
	return rd


## Where a part hangs off its parent, in the world.
func joint_world(part: String) -> Vector3:
	return piv[idx[part]].global_position


func mesh_of(part: String) -> MeshInstance3D:
	var m := meshes[idx[part]]
	return m if m and is_instance_valid(m) else null


## `root` and every part below it that is still attached, parent first.
func _subtree(root: String) -> Array:
	var out: Array = []
	if off.has(root):
		return out
	out.append(root)
	var k := 0
	while k < out.size():
		for p in parts:
			if not off.has(p) and not out.has(p) and str(defs_by[p].get("parent", "")) == out[k]:
				out.append(p)
		k += 1
	return out


func _ragdoll(names: Array, v: Vector3) -> Ragdoll:
	var parts_in: Array = []
	for nm: String in names:
		var i: int = idx[nm]
		var m := meshes[i]
		if m == null or not is_instance_valid(m):
			continue
		parts_in.append({ "name": nm, "def": defs_by[nm], "mesh": m, "joint": piv[i].global_position,
			"parent": str(defs_by[nm].get("parent", "")) })
		meshes[i] = null
		off[nm] = true
	if parts_in.is_empty():
		return null
	if corpses:
		return corpses.make(parts_in, body_scale, v)
	var rd := Ragdoll.new()
	get_parent().add_child(rd)
	return rd.build(parts_in, body_scale, v)


func _update_rise(dt: float) -> void:
	rise = maxf(0.0, rise - dt)
	step = Vector2.ZERO
	var k := 1.0 - rise / RISE
	pos.y = -1.9 * body_scale * (1.0 - k) * (1.0 - k)
	for i in parts.size():
		q[i] = q_idle[i]
	var claw := sin(t * 9.0 + seed_) * 0.35
	q[idx.armUL] = _e(-2.7 + claw, 0, 0.3)
	q[idx.armUR] = _e(-2.7 - claw, 0, -0.3)
	q[idx.armLL] = _e(-0.3, 0, 0)
	q[idx.armLR] = _e(-0.3, 0, 0)
	q[idx.torso] = _e(0.5 * (1.0 - k), 0, 0)
	_apply(hip_idle)
	_sync()


func _sync() -> void:
	position = pos
	rotation.y = facing


## Its walk and attack clips, by its variant (V): set up with it, and again when it becomes something else (Edmund
## turned).
func pick_clips() -> void:
	var walks: Array = V.walks.filter(func(w: String) -> bool: return clips.has(w))
	if not walks.is_empty():
		walk = walks[randi() % walks.size()]
		walk_speed = maxf(0.05, float(clips.info(walk).speed)) * body_scale
		var lim: Array = WALKS.get(walk, [2.0, 1.0])
		speed = minf(speed, walk_speed * lim[0] * lim[1])
		stride = clampf(speed / (walk_speed * lim[0]), 1.0, lim[1])
		clip_t = randf() * float(clips.info(walk).length)
	var attacks: Array = V.attacks.filter(func(a: String) -> bool: return clips.has(a))
	if not attacks.is_empty():
		attack = attacks[randi() % attacks.size()]
		var info := clips.info(attack)
		atk_len = info.length
		atk_hit = info.hit
		atk_rate = atk_hit / WINDUP
		hip_idle = clips.sample_into(attack, 0.0, 1.0, q_idle)   # the clip's guard stance
	else:
		for i in parts.size():
			q_idle[i] = Quaternion.IDENTITY


func _animate(dt: float) -> void:
	var along := step.x * sin(facing) + step.y * cos(facing)
	var sp := step.length() / dt if dt > 0.0 else 0.0
	if quad:
		_apply(_quad(dt, along, sp))
		return
	var hip: Vector3
	if walk != "":
		hip = _walk_clip(dt, along, sp)
	else:
		hip = _walk_procedural(dt, along, sp)
	w_atk += ((1.0 if atk >= 0.0 else 0.0) - w_atk) * (1.0 - exp(-dt * 14.0))
	if attack != "" and w_atk > 0.002:
		var h2 := clips.sample_into(attack, atk if atk >= 0.0 else atk_len, 1.0, q_tmp)
		for i in parts.size():
			q[i] = q[i].slerp(q_tmp[i], w_atk)
		hip = hip.lerp(h2, w_atk)
	if stagger > 0.0 and not crawler:
		q[idx.torso] = Quaternion(Vector3.RIGHT, -stagger * 0.9) * q[idx.torso]
	if shock > 0.0:
		q[idx.torso] = q[idx.torso] * _e(0, 0, randf_range(-0.18, 0.18))
		q[idx.head] = q[idx.head] * _e(randf_range(-0.3, 0.3), 0, 0)
	if walk != "":
		hip.y = _stand_height()
	if crawler:
		_stand_q.assign(q)
		var hc := _crawl(along)
		var k := crawl_k * crawl_k * (3.0 - 2.0 * crawl_k)
		if k < 1.0:
			for i in parts.size():
				q[i] = _stand_q[i].slerp(q[i], k)
			hc = hip.lerp(hc, k)
		hip = hc
	_apply(hip)


## The lake alien on all fours: body level and low, the back legs (its legs) and the front (its arms) planted
## under it like a spider's, trotting in diagonal pairs, the head thrust out on its neck; the bite snaps the
## maw forward; in a leap the limbs stretch out fore and aft.
func _quad(dt: float, along: float, sp: float) -> Vector3:
	quad_phase += along * TAU / (1.1 * body_scale)
	var s := sin(quad_phase)
	var c := cos(quad_phase)
	var moving := clampf(sp / 1.5, 0.0, 1.0)
	var air_k := sin(clampf(leap_t / LEAP_T, 0.0, 1.0) * PI) if leap_t >= 0.0 else 0.0
	var bite := sin(clampf(atk / atk_len, 0.0, 1.0) * PI) if atk >= 0.0 else 0.0
	var hurt := stagger * 0.6
	var sw := 0.42 * moving * (1.0 - air_k)
	q[idx.torso] = _e(1.45 - hurt - bite * 0.2, s * 0.05 * moving, c * 0.06 * moving)
	q[idx.head] = _e(-1.25 + bite * 0.35 + sin(t * 2.3 + seed_) * 0.08, sin(t * 1.1 + seed_) * 0.2, 0)
	# diagonal pairs: front left with back right
	# splayed out wide like a water spider's, the knees up over the body, the feet far out (SPLAY)
	q[idx.armUL] = _e(-1.5 + s * sw - air_k * 0.7 - bite * 0.3, 0, SPLAY)
	q[idx.armLL] = _e(-1.2 - maxf(0.0, -s) * 0.5 * moving, 0, -0.9)
	q[idx.armUR] = _e(-1.5 - s * sw - air_k * 0.7 - bite * 0.3, 0, -SPLAY)
	q[idx.armLR] = _e(-1.2 - maxf(0.0, s) * 0.5 * moving, 0, 0.9)
	q[idx.legUL] = _e(-1.6 - s * sw + air_k * 0.6, 0, -SPLAY)
	q[idx.legLL] = _e(1.2 + maxf(0.0, s) * 0.5 * moving, 0, 0.9)
	q[idx.legUR] = _e(-1.6 + s * sw + air_k * 0.6, 0, SPLAY)
	q[idx.legLR] = _e(1.2 + maxf(0.0, -s) * 0.5 * moving, 0, -0.9)
	var h := _stand_height()
	return Vector3(0, h + absf(s) * 0.03 * moving + hop, 0)


## Out of the lake: under the water at `from`, one bound onto the shore at `to` (Horde).
func emerge_from(from: Vector3, to: Vector3) -> void:
	emerge = { "from": from, "to": to }
	emerge_t = 0.0
	pos = from
	facing = atan2(to.x - from.x, to.z - from.z)
	_sync()


func _update_emerge(dt: float) -> void:
	emerge_t += dt
	var k := clampf(emerge_t / EMERGE_T, 0.0, 1.0)
	var a: Vector3 = emerge.from
	var b: Vector3 = emerge.to
	var e := k * k * (3.0 - 2.0 * k)
	pos = Vector3(lerpf(a.x, b.x, e), 0.0, lerpf(a.z, b.z, e))
	hop = a.y * (1.0 - k) + sin(k * PI) * 1.5
	leap_t = k * LEAP_T * 0.9   # stretched out, as in a leap
	step = Vector2.ZERO
	_apply(_quad(dt, 0.0, 0.0))
	if k >= 1.0:
		emerge_t = -1.0
		leap_t = -1.0
		hop = 0.0
		pos = b
	_sync()


const ALIEN_PINK := "#c4687e"
const ALIEN_DEEP := "#6a2f4e"
const ALIEN_MOSS := "#9c9a4c"
const ALIEN_BONE := "#e2d6bc"
static var _alien_cache := {}   # part -> ArrayMesh


## Its own body over the zombie's parts, each the size of the part it replaces (so the hits are where it
## looks): a hunched pink body under moss-green plates and spikes along its back, a maw of teeth, long
## angular limbs pink below and moss above, claws.
func _alien_look() -> void:
	for i in parts.size():
		var m := meshes[i]
		if m == null:
			continue
		var p: String = parts[i]
		if not _alien_cache.has(p):
			_alien_cache[p] = _alien_part(p, half[i])
		# its hit boxes as big as its body (the cursor and arrows find what they see)
		if p == "torso":
			half[i] = half[i] * Vector3(0.8, 0.8, 0.95)
		elif p == "head":
			half[i] = Vector3.ONE * 0.001   # (it has none: nothing there to hit)
		m.mesh = _alien_cache[p]
		m.material_override = Grey.mat("#ffffff", "", true)
	for n in look.find_children("*", "MeshInstance3D", true, false):
		if not meshes.has(n):
			(n as MeshInstance3D).mesh = null   # (not hidden: a body part may hang under it)


## A water spider on four legs: a small hunched body under moss plates, a small head all maw, and four long
## thin legs, pink below, banded moss above, a splayed pad at each foot.
static func _alien_part(p: String, h: Vector3) -> ArrayMesh:
	var sh := Shapes.new()
	var st := Shapes.begin()
	match p:
		"torso":   # front (+z) is its belly once it's down on all fours; its back (-z) faces the sky
			sh.ob(st, Vector3(0, h.y * 0.1, -h.z * 0.1), h * 2.0 * Vector3(0.75, 0.75, 0.85), Vector3.ZERO, ALIEN_PINK)
			sh.ob(st, Vector3(0, h.y * 0.1, h.z * 0.45), h * 2.0 * Vector3(0.55, 0.6, 0.4), Vector3.ZERO, ALIEN_DEEP)
			for k in 3:   # plates down its back, a spike off each
				var y := h.y * (0.55 - k * 0.45)
				sh.ob(st, Vector3(0, y, -h.z * 0.95), Vector3(h.x * 1.7 - k * 0.04, h.y * 0.5, h.z * 0.6), Vector3(0.35, 0, 0), ALIEN_MOSS)
				sh.ob(st, Vector3(0, y, -h.z * 1.45), Vector3(0.05, 0.05, 0.16), Vector3(0.6, 0, 0), ALIEN_MOSS)
			# no head: the maw is in the body's front end (+y, the way it goes once it's down), ringed with
			# teeth
			var mo := h.y * 0.86
			sh.ob(st, Vector3(0, mo, -h.z * 0.05), Vector3(h.x * 1.0, 0.04, h.z * 1.0), Vector3.ZERO, "#2a1018")
			for k in 9:
				var a := TAU * k / 9.0
				var at := Vector3(cos(a) * h.x * 0.55, mo + 0.04, -h.z * 0.05 + sin(a) * h.z * 0.55)
				sh.ob(st, at, Vector3(0.03, 0.1 + 0.05 * maxf(0.0, sin(a)), 0.03), Vector3(-sin(a) * 0.5, 0, cos(a) * 0.5), ALIEN_BONE)
		"head":
			sh.free_root()
			return ArrayMesh.new()
		_:
			var lower := p.ends_with("LL") or p.ends_with("LR")
			var w := h * 2.0 * Vector3(0.38, 1.0, 0.38)
			if lower:   # tapering to the foot, its pad splayed flat on the water
				sh.ob(st, Vector3(0, h.y * 0.35, 0), Vector3(w.x, h.y * 0.7, w.z), Vector3.ZERO, ALIEN_PINK)
				sh.ob(st, Vector3(0, -h.y * 0.4, 0), Vector3(w.x * 0.6, h.y * 0.9, w.z * 0.6), Vector3.ZERO, ALIEN_DEEP)
				for k in 3:
					sh.ob(st, Vector3((k - 1) * 0.05, -h.y * 0.95, 0.02), Vector3(0.025, 0.03, 0.13), Vector3(0, (k - 1) * 0.5, 0), ALIEN_DEEP)
			else:   # banded: pink, a moss band, a knob of a joint
				sh.ob(st, Vector3.ZERO, w, Vector3.ZERO, ALIEN_PINK)
				sh.ob(st, Vector3(0, h.y * 0.2, 0), w * Vector3(1.25, 0.3, 1.25), Vector3.ZERO, ALIEN_MOSS)
				sh.ob(st, Vector3(0, -h.y * 0.95, 0), Vector3(w.x * 1.35, w.x * 1.35, w.z * 1.35), Vector3.ZERO, ALIEN_DEEP)
	var mesh := st.commit()
	sh.free_root()
	return mesh


## Belly down, head up, hauling itself along hand over hand, the legs (or what's left) dragging; the
## bite rears the chest up and lunges.
func _crawl(along: float) -> Vector3:
	crawl_phase += along * TAU / (CRAWL_STRIDE * body_scale)
	var s := sin(crawl_phase)
	var c := cos(crawl_phase)
	var bite := sin(clampf(atk / atk_len, 0.0, 1.0) * PI) if atk >= 0.0 else 0.0
	var hurt := stagger * 0.8
	q[idx.torso] = _e(1.38 - bite * 0.4 - hurt, s * 0.07, c * 0.08)
	q[idx.head] = _e(-1.05 + bite * 0.45 + sin(t * 1.3 + seed_) * 0.1, sin(t * 0.7 + seed_) * 0.25, 0)
	q[idx.armUL] = _e(-2.45 + s * 0.45 - bite * 0.35, 0, 0.3)
	q[idx.armLL] = _e(-0.35 - maxf(0.0, -s) * 0.7, 0, 0)
	q[idx.armUR] = _e(-2.45 - s * 0.45 - bite * 0.35, 0, -0.3)
	q[idx.armLR] = _e(-0.35 - maxf(0.0, s) * 0.7, 0, 0)
	q[idx.legUL] = _e(-0.05 + c * 0.12, 0, 0.12)
	q[idx.legLL] = _e(0.4 + maxf(0.0, c) * 0.35, 0, 0)
	q[idx.legUR] = _e(-0.05 - c * 0.12, 0, -0.12)
	q[idx.legLR] = _e(0.4 + maxf(0.0, -c) * 0.35, 0, 0)
	return Vector3(0, 0.2 + absf(s) * 0.03 + bite * 0.12, 0)


## Hip height that puts the lower sole of the current pose on the ground (blends and wider strides
## would otherwise float or sink the feet).
func _stand_height() -> float:
	var T := q[idx.torso]
	var a := T * (sockets[0] + q[idx.legUL] * (knee + q[idx.legLL] * shin))
	var b := T * (sockets[1] + q[idx.legUR] * (knee + q[idx.legLR] * shin))
	return LIFT - minf(a.y, b.y)


func _walk_clip(dt: float, along: float, sp: float) -> Vector3:
	clip_t += along / (maxf(0.05, clips.foot_speed(walk, clip_t)) * body_scale * stride)
	w_move += (clampf(sp / 0.35, 0.0, 1.0) - w_move) * (1.0 - exp(-dt * 6.0))
	var hip := clips.sample_into(walk, clip_t, stride, q_tmp)
	for i in parts.size():
		q[i] = q_idle[i].slerp(q_tmp[i], w_move)
	return hip_idle.lerp(hip, w_move)


## The web zombie's procedural pose (joggers and runners): stride-matched legs, lurching torso,
## lolling head, arms out (runners pump them).
func _walk_procedural(dt: float, along: float, sp: float) -> Vector3:
	var runner := variant == "runner"
	var L := LEG * body_scale
	var lean: float = float(V.lean) - stagger * 0.9
	var legs := _gait(along, sp, L, 0.85 if runner else 0.6, (0.15 if runner else 0.2) / body_scale, dt, lean)
	var drop: float = legs[4]
	var roll := sin(phase) * (0.05 + sw * 0.18) + sin(t * 0.6 + seed_) * 0.04
	q[idx.torso] = _e(lean, 0, roll)
	q[idx.legUL] = _e(legs[0], 0, -roll)
	q[idx.legLL] = _e(legs[1], 0, 0)
	q[idx.legUR] = _e(legs[2], 0, -roll)
	q[idx.legLR] = _e(legs[3], 0, 0)
	q[idx.head] = _e(-0.15 + sin(t * 0.9 + seed_) * 0.15, sin(t * 0.7) * 0.2, sin(t * 1.3 + seed_) * 0.3)
	var base: float = V.arms if V.arms != null else -0.6
	var al := base + sin(phase * 0.5 + seed_) * 0.15
	var ar := base + sin(phase * 0.5 + seed_ + 2.0) * 0.15
	if runner:
		al = -sin(phase) * 0.9 - 0.3
		ar = sin(phase) * 0.9 - 0.3
	q[idx.armUL] = _e(al, 0, 0.15)
	q[idx.armUR] = _e(ar, 0, -0.15)
	q[idx.armLL] = _e(-0.25, 0, 0)
	q[idx.armLR] = _e(-0.25, 0, 0)
	return Vector3(0, 0.95 - drop / body_scale, 0)


## Web Actor.gait: each leg's planted foot sweeps from +A to -A under the hip during stance, then a
## smoothstep swing with a knee lift; the cycle advances by real distance, so nothing slides.
## Returns [legUL x, legLL x, legUR x, legLR x, hip drop].
func _gait(along: float, sp: float, L: float, max_sw: float, sw_per_speed: float, dt: float, lean: float) -> Array:
	var target := minf(max_sw, 0.12 + sp * sw_per_speed) if sp > 0.15 else 0.0
	sw += (target - sw) * (1.0 - exp(-dt * 9.0))
	var A := L * sin(sw)
	var d := clampf(0.62 - (sp - 2.8) * 0.07, 0.38, 0.62)
	duty += (d - duty) * (1.0 - exp(-dt * 4.0))
	phase += (along * TAU * duty) / (2.0 * maxf(A, 0.05))
	var out := [0.0, 0.0, 0.0, 0.0, 0.0]
	var hip := 0.0
	for side in 2:
		var tt := fposmod(phase / TAU + 0.5 * side, 1.0)
		var x := 0.0
		var lift := 0.0
		if tt < duty:
			x = A - (2.0 * A * tt) / duty
		else:
			var k := (tt - duty) / (1.0 - duty)
			x = -A + 2.0 * A * k * k * (3.0 - 2.0 * k)
			lift = sin(PI * k)
		var ang := asin(clampf(x / L, -0.95, 0.95))
		out[side * 2] = -ang - lean - lift * sw * 0.55
		out[side * 2 + 1] = lift * sw * 1.9
		if tt < duty:
			hip = maxf(hip, sqrt(L * L - x * x))
	var drop := L - hip if hip > 0.0 else last_drop * exp(-dt * 6.0)
	last_drop = drop
	out[4] = drop
	return out


func _apply(hip: Vector3) -> void:
	for i in parts.size():
		piv[i].quaternion = q[i]
	piv[idx.torso].position = hip


## First body part a segment touches: { t (0..1), point, normal, part } or {}.
func ray(p0: Vector3, p1: Vector3) -> Dictionary:
	return Hitbox.ray_parts(meshes, half, Array(parts), p0, p1)
