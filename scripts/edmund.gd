class_name Edmund
extends Node3D
## Brother Edmund (spec docs/superpowers/specs/2026-12-06-edmund-lab-design.md): alive in his cage in Anselm's
## laboratory, and what he becomes. He's a Zombie on the zombie's own skeleton and clips (so arrows, hits and his
## ragdoll work as ever) whose moves are this script's (Zombie.driver).
##
## Modes: "caged" (pacing the long cage drunk, the user's drunken walk (Zombie "edmund_walk"); given the ale he drinks
## it (the user's Drinking clip, the bottle in his left hand: `drink`), and steadied comes to the bars to talk), "out" (the cage down: he walks out and stands, talking), "turning"
## (the font pours itself into him: he grows to SCALE x, his eyes light), "boss" (Edmund, the Unfeeling), "dead".
##
## The boss moves on the user's Mixamo "Creature NPC Pack" (Zombie clips boss_*): the mutant's walk, run (his charge),
## breathing idle, swipe, jump (his leap, and the crouch of his rift), flexing (his roar).
##
## The boss: slow to begin with (SPEEDS), bigger than a hulk, heavy (no shove, throw, freeze or severing). Moves:
## a swipe in reach; the rift (fists into the floor, a crack of light out toward the hunter, a warning, then it
## erupts); the charge (a roar, then a run in a line: into the hunter knocks him flat, into a wall or pier stuns
## him, into a lit pylon overloads it and stuns him longer); the throw (a slab torn up and hurled, a ring where it
## lands); the leap (user, 2026-12-07: "jump attack => charge, jump => aoe around nearby edmund ... when player is close
## to him, with a cooldown"): close in, he crouches, leaps at the hunter, and lands in a ring of shock round him. At 60% he roars and his eyes light the lake's cyan; at 30% the font floods the floor's
## channels (Lab.flood). Each phase he's faster (SPEEDS) and quicker to his moves; from the second his eyes are lit. While any pylon is up (Lab.fed) he takes FED_TAKE of every blow
## and heals; with none up he's in pain (`pain`: down on his knees, then hurt like anything else).
##
## Charged into one of the specimen tanks on the west wall, he smashes it: its green goo over him, a GOO_DMG share of
## his health whether the pylons feed him or not (Game: "goo"), and he's stunned GOO_STUN s, dripping.
##
## `events` ({ kind }): "turning", "boss", "say" { line }, "goo" { k }.

const SCALE := 3.0
const TURN_T := 4.5
const OUT_WAIT := 10.6          # s he stands talking before it takes him (his line)
const SPEEDS := [1.1, 1.45, 1.7]   # by phase: he comes on faster as he goes
const REACH := 3.3
const SWIPE_DMG := 90.0
const RIFT_WIND := 1.1          # (the old crouch's; the jump attack's own timing is RIFT_*_AT)
const RIFT_HOP := 3.0           # m he hops toward the hunter in the jump attack
const RIFT_OFF_AT := 0.55       # s into the jump attack clip: off the floor...
const RIFT_LAND_AT := 1.6       # ...down, his fists into it: the line erupts
const RIFT_RATE := [0.8, 0.9, 1.0]   # the clip's speed by phase (slow enough to read)
const RIFT_WAVE := 22.0         # m/s the eruption runs out along the line from his fists
const RIFT_STEP := 0.55         # m between its pillars of light
const RIFT_GLOW_T := 2.4        # s the cracks glow on after, fading
const RIFT_LEN := 14.0
const RIFT_W := 0.8
const RIFT_DMG := 55.0
const CHARGE_WIND := 1.7          # s of his flex before the run
const CHARGE_SPEED := 9.0
const CHARGE_T := 1.8
const CHARGE_DMG := 70.0
const THROW_WIND := 0.8
const THROW_FLIGHT := 1.1
const THROW_R := 2.4
const THROW_DMG := 45.0
const FED_TAKE := 0.1
const REGEN := 0.005            # of his health a second, for each pylon up
const KNEEL_T := 2.2
const STUN_WALL := 1.5
const STUN_PYLON := 3.0
const ROAR_T := 1.8
const LEAP_NEAR := 4.8          # m: the hunter this close, he may leap (in place: the shock's round him)
const LEAP_CD := 11.0           # s between leaps (less as the phases go)
const LEAP_R := 4.6             # m round him: the shock
const LEAP_DMG := 65.0
const LEAP_UP := 3.2            # m at the top of the leap
const LEAP_OFF := 1.25          # s into the jump clip: his feet leave the floor...
const LEAP_LAND := 1.9          # ...and come down
const LEAP_END := 2.7           # s: he's up and on again
const LEAP_RATE := [0.6, 0.38, 1.0]   # the clip's speed crouching, in the air, after: time to get out of the ring
const SWIPE_RATE := 1.45        # the swipe clip's speed (its blow 0.9 s in)
const GOO_STUN := 3.0           # s stunned, a tank smashed over him (user, 2026-12-07)
const GOO_DMG := 0.08           # of his health, the pylons or no (Game deals it)
const SHOCK_T := 0.45           # s the shockwave takes to reach the ring's edge
const CYAN := Color("#5ff2e0")
const HABIT := "#3a2a22"
const HABIT_DARK := "#2a1e18"
const CORD := "#b8a880"
const PACE_SPEED := 0.55        # m/s, end to end of his cage
const PACE_PAUSE := [0.6, 2.4]  # s he stands at an end, swaying, before he turns back
const PACE_SWAY := 0.35         # m his line wanders either side

var z: Zombie
var lab: Lab
var mode := "caged"
var st := "chase"
var st_t := 0.0
var st_len := 0.0
var phase := 1
var cds := { "swipe": 0.0, "rift": 4.0, "charge": 7.0, "throw": 5.0, "leap": 6.0 }
var dir := Vector2.ZERO
var events: Array = []
var hurt_player := Callable()   # (dmg, src) Game's
var knock := Callable()         # (dir: Vector3, speed) shove the hunter
var shake := Callable()         # (amount)
var sfx: Sfx
var fx: Fx
var _home := Vector3.ZERO
var _out_to := Vector3.ZERO
var _t := 0.0
var _bark_t := 0.0
var _act := ""                  # what a roar does at its height: "tanks", "flood"
var _marks: Array = []
var _mark_mat: StandardMaterial3D
var _rift: Array = []           # [a, b] (x z) of the rift being wound up
var _slab: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _slab_from := Vector3.ZERO
var _slab_to := Vector3.ZERO
var _slab_t := -1.0
var _leap_ring: MeshInstance3D
var _leap_t := 0.0              # s into the jump clip (it runs at its own speeds: LEAP_RATE)
var _shock: MeshInstance3D      # the shockwave, out from where he lands
var _shock_mat: StandardMaterial3D
var _shock_t := -1.0
var _shell: Array = []          # the pylons' shell on him: a glowing copy of each part (user, 2026-12-07)
var _shell_mat: ShaderMaterial
var _shell_k := 0.0
var _goo_t := 0.0
var _vein_mat: StandardMaterial3D   # the light's veins in him: they go dark with the shell (user: pylons down, no cyan)
var _vein_light: OmniLight3D               # s of the goo still dripping off him
const SHELL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;
uniform vec3 col : source_color = vec3(0.37, 0.95, 0.88);
uniform float k = 1.0;
void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float pulse = 0.8 + 0.2 * sin(TIME * 6.0 + FRAGCOORD.y * 0.02);
	ALBEDO = col * 1.6;
	ALPHA = clamp((0.12 + pow(rim, 1.6) * 0.9) * k * pulse, 0.0, 1.0);
}
"""
var _rift_from := Vector3.ZERO
var _wave := -1.0               # m the eruption's run along the line (-1: none)
var _wave_hit := false
var _wave_done := 0             # pillars raised so far
var _glow_t := -1.0             # s since it erupted (the cracks fading)
var _pillars: Array = []        # [MeshInstance3D, mat, t] (t -1: free)
var _rift_to := Vector3.ZERO
var last_pos := Vector3.ZERO    # where he was last (his body's gone to its ragdoll: the Penitent drops here)
var _rot := 0                   # how far turned he's been dressed (_zombify: 1 sleeves, 2 habit, 3 rot)
var _hunch := 0.0               # rad his back's bent forward (turned)
var steady := false             # the ale's in him: no more pacing, he comes to the bars to talk
var drink_t := -1.0             # s into the ale, -1 not drinking
var _pace_end := 1.0            # the end of the cage he's making for (+1 east, -1 west)
var _pause := 0.0
var _bottle: Node3D


## Edmund as a Zombie in his cage, facing out (not in the horde's list: arrows don't find him till he's the boss).
static func make(horde: Horde, at: Vector3, face: Vector3) -> Zombie:
	var nz := Zombie.new()
	nz.corpses = horde.corpses
	horde.add_child(nz)
	nz.setup((horde.looks[0] as Node3D).duplicate(), horde.defs, horde.clips, "edmund", 100.0, at, false, face)
	nz.resident = "X"
	dress(nz)
	return nz


func setup(z_: Zombie, lab_: Lab) -> Edmund:
	z = z_
	lab = lab_
	z.driver = self
	_home = z.pos
	_mark_mat = Lab._glow(CYAN, 2.0, 0.7)
	var torso := z.mesh_of("torso")
	if torso:   # a soft light on him in his cage, so he's seen in the dark of it (gone when he turns)
		var l := OmniLight3D.new()
		l.name = "Edmund_caged_light"
		l.light_color = Color("#ffe6c8")
		l.light_energy = 0.9
		l.omni_range = 2.6
		l.position = Vector3(0, 0.6, 0.6)
		torso.add_child(l)
	_ring_mat = Lab._glow(Color("#ffd0a0"), 1.6, 0.6)
	var sb := BoxMesh.new()
	sb.size = Vector3(1.0, 0.38, 0.75)
	_slab = MeshInstance3D.new()
	_slab.mesh = sb
	_slab.material_override = Grey.mat("#4a4743")
	_slab.visible = false
	add_child(_slab)
	var tm := TorusMesh.new()
	tm.inner_radius = THROW_R - 0.1
	tm.outer_radius = THROW_R
	_ring = MeshInstance3D.new()
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.visible = false
	add_child(_ring)
	var lt := TorusMesh.new()
	lt.inner_radius = LEAP_R - 0.12
	lt.outer_radius = LEAP_R
	_leap_ring = MeshInstance3D.new()
	_leap_ring.mesh = lt
	_leap_ring.material_override = _ring_mat
	_leap_ring.visible = false
	add_child(_leap_ring)
	var sw := TorusMesh.new()
	sw.inner_radius = 0.86
	sw.outer_radius = 1.0
	sw.rings = 48
	_shock_mat = Lab._glow(Color("#ffe2b0"), 2.2, 0.8)
	_shock = MeshInstance3D.new()
	_shock.mesh = sw
	_shock.material_override = _shock_mat
	_shock.visible = false
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shock)
	for k in 28:   # the eruption's pillars of light (a pool)
		var pm := BoxMesh.new()
		pm.size = Vector3(0.5, 1.0, 0.5)
		var pmat := Lab._glow(CYAN, 2.4, 0.75)
		var pi := MeshInstance3D.new()
		pi.mesh = pm
		pi.material_override = pmat
		pi.visible = false
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pi)
		_pillars.append([pi, pmat, -1.0])
	for k in 20:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 0.03, 0.22)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = _mark_mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_marks.append(mi)
	return self


## His habit: a robe over him, the scapular down its front, a cord with three knots, the hood down his back; the
## tonsure; his eyes a living man's, dark (the dead's red put out).
static func dress(nz: Zombie) -> void:
	_living(nz)
	var shapes := Shapes.new()
	var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
	var torso := nz.mesh_of("torso")
	if torso:
		var h: Vector3 = nz.half[nz.parts.find("torso")]
		var st := Shapes.begin()
		shapes.ob(st, Vector3(0, 0, 0), h * 2.0 * Vector3(1.14, 1.02, 1.16), Vector3.ZERO, HABIT)
		shapes.ob(st, Vector3(0, -h.y * 0.2, h.z * 1.18), Vector3(h.x * 0.9, h.y * 1.9, 0.02), Vector3.ZERO, HABIT_DARK)
		shapes.ob(st, Vector3(0, -h.y * 1.55, 0), h * 2.0 * Vector3(1.2, 0.75, 1.2), Vector3.ZERO, HABIT)   # the skirt, to the knee
		shapes.ob(st, Vector3(0, -h.y * 0.85, 0), h * 2.0 * Vector3(1.2, 0.06, 1.22), Vector3.ZERO, CORD)
		for k in 3:
			shapes.ob(st, Vector3(h.x * 0.35, -h.y * (1.0 + 0.3 * k), h.z * 1.25), Vector3(0.03, 0.03, 0.03), Vector3.ZERO, CORD)
		shapes.ob(st, Vector3(0, h.y * 1.0, -h.z * 0.95), Vector3(h.x * 1.4, h.y * 0.5, h.z * 0.5), Vector3(0.3, 0, 0), HABIT_DARK)   # the hood, down
		Gaoler._hang(shapes, st, mat, torso, "Edmund_habit")
	for arm: String in ["armUL", "armUR"]:
		var m := nz.mesh_of(arm)
		if m:
			var h: Vector3 = nz.half[nz.parts.find(arm)]
			var st := Shapes.begin()
			shapes.ob(st, Vector3(0, h.y * 0.1, 0), h * 2.0 * Vector3(1.25, 0.95, 1.25), Vector3.ZERO, HABIT)   # sleeves
			Gaoler._hang(shapes, st, mat, m, "Edmund_sleeve")
	var head := nz.mesh_of("head")
	if head:
		var h: Vector3 = nz.half[nz.parts.find("head")]
		var st := Shapes.begin()
		for s: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:   # the ring of hair round the tonsure
			shapes.ob(st, Vector3(s.x * h.x * 0.98, h.y * 0.35, s.y * h.z * 0.98), Vector3(h.x * (0.4 if s.x != 0.0 else 2.0), h.y * 0.35, h.z * (2.0 if s.x != 0.0 else 0.4)),
				Vector3.ZERO, "#4a3a2a")
		Gaoler._hang(shapes, st, mat, head, "Edmund_tonsure")
		var alive := BhMat.make(BhMat.info({ "color": "#241a14" }), true, false, true, [])
		for c: Node in head.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			var src: Material = mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			if src and Zombie.EYE_MATS.has(src.resource_name):
				mi.material_override = alive
	shapes.free_root()


## A living man under the habit, not a dead one (user, 2026-12-07: "brother edmund shouldn't look like a zombie
## until he transitions"): the look's dead colours (its grey-green skin, its blood and rags) painted over, pale
## skin on his head and hands, his habit's brown on the rest, hose on his shins; the eyes are dressed after. The
## dead colours come back as he turns (`_rot_skin`).
const LIVING := { "head": "#c8a68c", "armLL": "#c3a088", "armLR": "#c3a088", "armUL": HABIT, "armUR": HABIT,
	"torso": HABIT, "legUL": HABIT, "legUR": HABIT, "legLL": "#2a221c", "legLR": "#2a221c" }


static func _living(nz: Zombie) -> void:
	var painted: Array = []
	for part: String in LIVING:
		var m := nz.mesh_of(part)
		if m == null:
			continue
		var mat := BhMat.make(BhMat.info({ "color": LIVING[part] }), true, false, true, [])
		for mi: MeshInstance3D in [m] + m.find_children("*", "MeshInstance3D", true, false):
			var src: Material = mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			if src and Zombie.EYE_MATS.has(src.resource_name):
				continue
			painted.append([mi, mi.material_override])
			mi.material_override = mat
	nz.set_meta("edmund_living", painted)


## Turning: the dead colours come back through him.
func _rot_skin() -> void:
	if not z.has_meta("edmund_living"):
		return
	for e: Array in z.get_meta("edmund_living"):
		if is_instance_valid(e[0]):
			(e[0] as MeshInstance3D).material_override = e[1]
	z.remove_meta("edmund_living")


## The light in him (turned): veins of it down his chest and arms, his eyes lit.
func _veins() -> void:
	var glow := Lab._glow(CYAN, 1.6)
	_vein_mat = glow
	for part: String in ["torso", "armUL", "armUR", "armLL", "armLR"]:
		var m := z.mesh_of(part)
		if m == null:
			continue
		var h: Vector3 = z.half[z.parts.find(part)]
		for k in 3:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.02, h.y * randf_range(0.8, 1.6), 0.02)
			mi.mesh = bm
			mi.material_override = glow
			mi.position = Vector3(randf_range(-h.x, h.x) * 0.7, randf_range(-h.y, h.y) * 0.4, h.z * 1.2)
			mi.rotation.z = randf_range(-0.5, 0.5)
			m.add_child(mi)
	var torso := z.mesh_of("torso")
	if torso:   # the light in him lights him: always seen, wherever he is in the room
		var l := OmniLight3D.new()
		l.name = "Edmund_light"
		l.light_color = CYAN
		l.light_energy = 1.2
		l.omni_range = 3.0   # (in his own scale: about 9 m)
		l.position = Vector3(0, 0, 0.5)
		torso.add_child(l)
		_vein_light = l


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


func _say(line: String) -> void:
	events.append({ "kind": "say", "line": line })


func _shake(k: float) -> void:
	if shake.is_valid():
		shake.call(k)


## The cage down: he walks out toward the font (`to`) and stands.
func release(to: Vector3) -> void:
	mode = "out"
	_out_to = to
	st_t = 0.0


## The ale handed through the bars: he drinks it down (the clip as Zombie's attack pose), the bottle in his left
## hand; done, he drops it at his feet.
func drink() -> void:
	if mode != "caged" or drink_t >= 0.0:
		return
	drink_t = 0.0
	steady = true
	z.step = Vector2.ZERO
	if _bottle == null:
		var m := z.mesh_of("armLL")
		if m:
			var h: Vector3 = z.half[z.parts.find("armLL")]
			_bottle = Node3D.new()
			_bottle.position = Vector3(0, -h.y * 1.15, h.z * 0.4)
			m.add_child(_bottle)
			var shapes := Shapes.new()
			var st := Shapes.begin()
			shapes.ob(st, Vector3(0, 0, 0), Vector3(0.075, 0.2, 0.075), Vector3.ZERO, "#1e2a1c")   # dark glass
			shapes.ob(st, Vector3(0, 0.14, 0), Vector3(0.03, 0.08, 0.03), Vector3.ZERO, "#1e2a1c")
			shapes.ob(st, Vector3(0, 0.0, 0.039), Vector3(0.05, 0.07, 0.002), Vector3.ZERO, "#c8a040")   # the lantern on its label
			shapes.mesh(st, BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, []), _bottle)
			shapes.free_root()
	if _bottle:
		_bottle.visible = true


## The bottle, empty, dropped where he stands.
func _drop_bottle() -> void:
	if _bottle == null:
		return
	var at := _bottle.global_position
	_bottle.get_parent().remove_child(_bottle)
	add_child(_bottle)
	_bottle.global_position = Vector3(at.x, 0.04, at.z)
	_bottle.rotation = Vector3(0, randf() * TAU, PI / 2.0)
	_sound("hit_wood", at)


## He's out of time: the font takes him (Game gives his health as a boss).
func turn(hp: float) -> void:
	mode = "turning"
	st_t = 0.0
	z.max_hp = hp
	z.hp = hp
	z.heavy = true
	z.V = Zombie.VARIANTS.edmund_boss
	z.atk = -1.0
	z.pick_clips()   # (the mutant's walk and swipe: Zombie.VARIANTS.edmund_boss)
	var cl := z.find_child("Edmund_caged_light", true, false)
	if cl:
		cl.queue_free()   # (a monster's walk and blows now: his own were a man's)
	events.append({ "kind": "turning" })
	_sound("shrine_wake", z.pos)


## All the pylons down (Lab): he feels it. Down on his knees a moment.
func pain() -> void:
	if mode != "boss":
		return
	_start("kneel", KNEEL_T)
	_say("edmund_pain")
	_hide_marks()


func on_damage(_z: Zombie, _raw: float) -> void:
	if mode == "boss" and lab and lab.fed() > 0:
		if fx:
			fx.flash(z.pos + Vector3(0, 2.4, 0), CYAN, 2.5, 0.2, 5.0)
		if _bark_t <= 0.0:
			_bark_t = 14.0
			_say("edmund_nopain")


func _start(s: String, len_ := 0.0) -> void:
	st = s
	st_t = 0.0
	st_len = len_


## Where his chest is (the beams go there).
## The pylons' shell: while any beam feeds him a cyan glow round every part of him (a slightly bigger copy of each,
## brightest at its edges, pulsing); it fades in with the beams and drops away when they're all down.
func _goo_frame(dt: float) -> void:
	if _goo_t <= 0.0:
		return
	_goo_t -= dt
	if fx and randf() < dt * 30.0:
		var at := chest() + Vector3(randf_range(-0.7, 0.7), randf_range(-0.6, 0.9), randf_range(-0.7, 0.7)) * z.body_scale * 0.5
		fx.spawn(at, Vector3(randf_range(-0.3, 0.3), -0.5, randf_range(-0.3, 0.3)), randf_range(0.05, 0.11), randf_range(0.6, 1.1),
			Color("#7fd06a") if randf() < 0.7 else Color("#c8f080"), 9.0, 0.6)


func _shell_frame(dt: float) -> void:
	var fed := lab != null and lab.fed() > 0 and mode in ["out", "turning", "boss"]
	_shell_k = move_toward(_shell_k, 1.0 if fed else 0.0, dt * (3.0 if fed else 6.0))
	if _shell_k > 0.0 and _shell.is_empty():
		_shell_mat = ShaderMaterial.new()
		_shell_mat.shader = Shader.new()
		_shell_mat.shader.code = SHELL_SHADER
		for part: String in z.parts:
			var m := z.mesh_of(part)
			if m == null or m.mesh == null:
				continue
			var sh := MeshInstance3D.new()
			sh.name = "Edmund_shell"
			sh.mesh = m.mesh
			sh.material_override = _shell_mat
			sh.scale = Vector3.ONE * 1.16
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.add_child(sh)
			_shell.append(sh)
	if _shell_mat:
		_shell_mat.set_shader_parameter("k", _shell_k)
	if _vein_mat:   # the veins: lit with the beams, dead grey-green without
		_vein_mat.albedo_color = Color("#20302c").lerp(Color(CYAN.r * 1.6, CYAN.g * 1.6, CYAN.b * 1.6), _shell_k)
	if _vein_light and is_instance_valid(_vein_light):   # (dimmed, not out: he's still to be seen)
		_vein_light.light_color = Color("#a8c8b8").lerp(CYAN, _shell_k)
		_vein_light.light_energy = lerpf(0.5, 1.2, _shell_k)
	for sh: Variant in _shell:
		if is_instance_valid(sh):
			(sh as MeshInstance3D).visible = _shell_k > 0.01


## (Where his torso is drawn this frame: the mutant's clips lean and crouch him off the line over his feet, user.)
func chest() -> Vector3:
	var t := z.mesh_of("torso")
	if t and t.is_inside_tree():
		return t.global_position
	return z.pos + Vector3(0, 1.25 * z.body_scale, 0)


func drive(nz: Zombie, dt: float, ctx: Dictionary) -> void:
	_t += dt
	_shell_frame(dt)
	_goo_frame(dt)
	last_pos = nz.pos
	_bark_t -= dt
	var pl: Player = ctx.player
	match mode:
		"caged":
			_caged(dt, pl)
		"out":
			_out(dt, pl, ctx.grid)
		"turning":
			_turning(dt)
		"dead":
			_hunch = 0.0
		"boss":
			if nz.dormant:
				nz.step = Vector2.ZERO
			else:
				_boss(dt, pl, ctx.grid)
	_slab_frame(dt, pl)
	_shock_frame(dt)
	_wave_frame(dt, pl)
	nz._animate(dt)
	if _hunch > 0.0:   # bent forward over himself, his head thrust out to see
		var tp: Node3D = nz.piv[nz.idx.torso]
		tp.quaternion = Quaternion(Vector3.RIGHT, _hunch) * tp.quaternion
		var hp: Node3D = nz.piv[nz.idx.head]
		hp.quaternion = Quaternion(Vector3.RIGHT, -_hunch * 0.6) * hp.quaternion
	nz._sync()


## In his cage. Raving (before the ale): pacing it end to end, drunk, his line wandering, standing a moment at each
## end swaying before he turns back, the hunter or no hunter. Drinking: still, the clip. Steadied: at the bars
## nearest the hunter, facing him; the hunter gone from the room, he paces again (slower).
func _caged(dt: float, pl: Player) -> void:
	var half: Vector2 = lab.data.get("cage_half", Vector2(1.2, 1.2)) if lab else Vector2(1.2, 1.2)
	var to := pl.pos - z.pos
	if drink_t >= 0.0:
		drink_t += dt
		z.step = Vector2.ZERO
		if Vector2(to.x, to.z).length() < 12.0:
			z.facing = lerp_angle(z.facing, atan2(to.x, to.z), 1.0 - exp(-dt * 2.0))
		z.atk = drink_t
		if drink_t >= z.atk_len:
			drink_t = -1.0
			z.atk = -1.0
			_drop_bottle()
		return
	if steady and lab and lab._in_room(pl.pos):
		var want := Vector3(clampf(pl.pos.x, _home.x - half.x + 0.7, _home.x + half.x - 0.7), 0, _home.z + half.y - 0.65)
		_step_to(want, PACE_SPEED, dt)
		if Vector2(want.x - z.pos.x, want.z - z.pos.z).length() < 0.15:
			z.facing = lerp_angle(z.facing, atan2(to.x, to.z), 1.0 - exp(-dt * 3.0))
		return
	if _pause > 0.0:
		_pause -= dt
		z.step = Vector2.ZERO
		z.facing += sin(_t * 1.7) * dt * 0.6   # swaying where he stands
		if _pause <= 0.0:
			_pace_end = -_pace_end
		return
	var end_x := _home.x + _pace_end * (half.x - 0.75)
	var want := Vector3(end_x, 0, _home.z + sin(_t * 0.9) * PACE_SWAY + sin(_t * 2.3) * 0.12)
	_step_to(want, PACE_SPEED * (0.7 if steady else 1.0) * (0.85 + 0.25 * sin(_t * 1.3)), dt)
	if absf(z.pos.x - end_x) < 0.1:
		_pause = randf_range(PACE_PAUSE[0], PACE_PAUSE[1])


## Straight to `want` at `sp` without the grid (in the cage its collider's round him); his legs follow the step.
func _step_to(want: Vector3, sp: float, dt: float) -> void:
	var d := Vector2(want.x - z.pos.x, want.z - z.pos.z)
	var n := minf(d.length(), sp * dt)
	var mv := d.normalized() * n if d.length() > 1e-4 else Vector2.ZERO
	z.pos.x += mv.x
	z.pos.z += mv.y
	z.step = mv
	if mv.length() > 1e-5:
		z.facing = lerp_angle(z.facing, atan2(mv.x, mv.y), 1.0 - exp(-dt * 4.0))


func _out(dt: float, pl: Player, grid: WorldGrid) -> void:
	st_t += dt
	var d := Vector2(_out_to.x - z.pos.x, _out_to.z - z.pos.z)
	if d.length() > 0.2:
		z._move_toward(d.normalized().x, d.normalized().y, 0.6, 4.0, dt, grid)
		z.facing = lerp_angle(z.facing, atan2(d.x, d.y), 1.0 - exp(-dt * 4.0))
	else:
		z.step = Vector2.ZERO
		var to := pl.pos - z.pos
		z.facing = lerp_angle(z.facing, atan2(to.x, to.z), 1.0 - exp(-dt * 3.0))
	if st_t > OUT_WAIT:
		events.append({ "kind": "taken" })


func _turning(dt: float) -> void:
	st_t += dt
	var k := smoothstep(0.0, TURN_T, st_t)
	_grow(lerpf(1.0, SCALE, k))
	_hunch = 0.42 * k
	_zombify(st_t / TURN_T)
	z.step = Vector2.ZERO
	z.stagger = 0.4 * (1.0 - k)
	_shake(dt * 0.6)
	if fx and randf() < dt * 30.0:
		var f: Vector3 = lab.data.font if lab else z.pos
		var from := f + Vector3(randf_range(-1.0, 1.0), 2.6, randf_range(-1.0, 1.0))
		fx.spawn(from, (chest() - from) * 1.6, randf_range(0.05, 0.1), 0.6, CYAN, 0.0, 0.5)
	if st_t >= TURN_T:
		_grow(SCALE)
		_veins()
		mode = "boss"
		_start("roar", ROAR_T)
		_act = ""
		_say("edmund_turn")
		_sound("second_rising", z.pos)
		_shake(0.6)
		events.append({ "kind": "boss" })


func _grow(s: float) -> void:
	z.body_scale = s
	z.look.scale = Vector3.ONE * s
	z.radius = Zombie.RADIUS * s


func _clear(grid: WorldGrid, a: Vector3, b: Vector3) -> bool:
	return not grid.wall_between(a.x, a.z, b.x, b.z)


func _boss(dt: float, pl: Player, grid: WorldGrid) -> void:
	for k: String in cds:
		cds[k] = float(cds[k]) - dt
	st_t += dt
	var fed := lab.fed() if lab else 0
	z.dmg_in = FED_TAKE if fed > 0 else 1.0
	if fed > 0 and z.hp < z.max_hp:
		z.hp = minf(z.max_hp, z.hp + z.max_hp * REGEN * fed * dt)
	var ratio := z.hp / z.max_hp
	if phase == 1 and ratio < 0.6 and st == "chase":
		phase = 2
		_act = "eyes"
		_start("roar", ROAR_T)
		_say("edmund_phase2")
	elif phase == 2 and ratio < 0.3 and st == "chase":
		phase = 3
		_act = "flood"
		_start("roar", ROAR_T)
		_say("edmund_phase3")
	var quick := [1.0, 0.85, 0.7][phase - 1] as float
	var to := Vector2(pl.pos.x - z.pos.x, pl.pos.z - z.pos.z)
	var d := maxf(to.length(), 1e-4)
	var tn := to / d
	var look := func(rate: float) -> void:
		z.facing = lerp_angle(z.facing, atan2(tn.x, tn.y), 1.0 - exp(-dt * rate))
	z.step = Vector2.ZERO
	if not st in ["leap", "rift_wind"]:
		z.pos.y = move_toward(z.pos.y, 0.0, dt * 0.5) if st != "kneel" else z.pos.y
	_gait("boss_run" if st in ["charge_wind", "charge"] else "boss_walk")
	if z.clips and z.clips.has("boss_idle"):   # standing, he breathes: the mutant's idle under everything
		z.hip_idle = z.clips.sample_into("boss_idle", _t, 1.0, z.q_idle)
	match st:
		"chase":
			if not pl.alive:
				return
			var clear := _clear(grid, z.pos, pl.pos)
			if d < LEAP_NEAR and float(cds.leap) <= 0.0:
				_start("leap")
				_clip("boss_jump")
				_leap_t = 0.0
				_leap_ring.position = Vector3(z.pos.x, 0.07, z.pos.z)   # where he stands: the shock's round him (shown as he comes down)
				_sound("zombie_aggro", z.pos)
			elif d < REACH and float(cds.swipe) <= 0.0:
				_start("swipe")
				_clip("boss_swipe")
			elif d > 8.0 and float(cds.charge) <= 0.0 and clear:
				_start("charge_wind", CHARGE_WIND)
				_sound("zombie_aggro", z.pos)
				_shake(0.2)
			elif d > 3.5 and d < 13.0 and float(cds.rift) <= 0.0 and clear:
				_start("rift_wind", RIFT_WIND)
				_clip("boss_jump_attack")
				_rift_from = z.pos
				var hop := RIFT_HOP
				var hp := Vector2(z.pos.x, z.pos.z)
				while hop > 0.0 and not grid.is_clear(hp.x + tn.x * hop, hp.y + tn.y * hop, z.radius * 0.6):
					hop -= 0.5
				_rift_to = z.pos + Vector3(tn.x, 0, tn.y) * maxf(hop, 0.0)
				var keep := z.pos
				z.pos = _rift_to   # (the line runs out from where he'll land)
				_wind_rift(grid, tn)
				z.pos = keep
			elif d > 5.0 and float(cds.throw) <= 0.0 and clear:
				_start("throw_wind", THROW_WIND)
				_clip("attack_b")
			else:
				var n := tn
				var s := grid.steer(z.pos, n.x, n.y, z.radius, 1.6)
				z._move_toward(s.x, s.y, float(SPEEDS[phase - 1]), 4.0, dt, grid)
				look.call(4.0)
		"swipe":
			look.call(3.0)
			z.atk += dt * SWIPE_RATE
			if not z.atk_done and z.atk >= z.atk_hit:
				z.atk_done = true
				_sound("machete_swing", z.pos)
				var fwd := Vector2(sin(z.facing), cos(z.facing))
				if d < REACH + 0.7 and fwd.dot(tn) > 0.2:
					_hurt(SWIPE_DMG)
					_shake(0.35)
			if z.atk >= z.atk_len - 0.4:   # (its tail's him standing: his idle from there)
				z.atk = -1.0
				cds.swipe = 1.6 * quick
				_start("chase")
		"rift_wind":   # the jump attack: crouch, a hop at him, fists down on landing (the line erupts), up again
			var was := z.atk
			z.atk = minf(z.atk + dt * float(RIFT_RATE[phase - 1]), z.atk_len)
			var flick := 0.4 + 0.6 * absf(sin(st_t * 16.0))
			if was < RIFT_LAND_AT:
				_mark_mat.albedo_color = Color(CYAN.r * 2.0, CYAN.g * 2.0, CYAN.b * 2.0, 0.3 + 0.6 * flick * clampf(z.atk / RIFT_LAND_AT, 0.0, 1.0))
			if z.atk < RIFT_OFF_AT:
				look.call(2.0)
			elif z.atk < RIFT_LAND_AT:
				var k := (z.atk - RIFT_OFF_AT) / (RIFT_LAND_AT - RIFT_OFF_AT)
				var at := _rift_from.lerp(_rift_to, k)
				z.pos.x = at.x
				z.pos.z = at.z
				z.pos.y = 1.6 * sin(k * PI)
			if was < RIFT_LAND_AT and z.atk >= RIFT_LAND_AT:
				z.pos = Vector3(_rift_to.x, 0.0, _rift_to.z)
				_erupt(pl)
				_shockwave(2.2)
			if z.atk < RIFT_LAND_AT and fx and not _rift.is_empty() and randf() < dt * 14.0:   # the floor rumbles along it
				var ra: Vector2 = _rift[0]
				var rb: Vector2 = _rift[1]
				var rp := ra.lerp(rb, randf())
				fx.burst(Vector3(rp.x, 0.05, rp.y), 2, { "colors": "dirt", "speed": 0.8, "up": 1.2, "size": [0.05, 0.12], "life": [0.4, 0.8], "grav": 6.0 })
			if z.atk >= z.atk_len - 0.5:   # (the clip's last half second is him standing again: from here, his idle)
				z.atk = -1.0
				cds.rift = 7.0 * quick
				_start("chase")
		"leap":   # in place: he crouches (the ring warns), springs, hangs, comes down in a shockwave round him
			var rate: float = LEAP_RATE[0] if _leap_t < LEAP_OFF else (LEAP_RATE[1] if _leap_t < LEAP_LAND else LEAP_RATE[2])
			var was := _leap_t
			_leap_t += dt * rate * [1.0, 1.08, 1.16][phase - 1]
			z.atk = minf(_leap_t, z.atk_len)
			if _leap_t < LEAP_OFF:
				look.call(3.0)
			elif _leap_t < LEAP_LAND:
				var k: float = (_leap_t - LEAP_OFF) / (LEAP_LAND - LEAP_OFF)
				z.pos.y = LEAP_UP * sin(k * PI)
				if k >= 0.5 and not _leap_ring.visible:   # past the top, coming down: the ring where he'll land (user)
					_leap_ring.visible = true
			if was < LEAP_LAND and _leap_t >= LEAP_LAND:
				z.pos.y = 0.0
				_land(pl)
			if _leap_ring.visible:
				var warn := clampf((_leap_t - LEAP_OFF) / (LEAP_LAND - LEAP_OFF) * 2.0 - 1.0, 0.0, 1.0)
				_ring_mat.albedo_color = Color(1.6, 1.25, 0.9, 0.25 + 0.6 * warn * absf(sin(st_t * (6.0 + 14.0 * warn))))
			if _leap_t >= LEAP_END:
				z.atk = -1.0
				cds.leap = LEAP_CD * quick
				cds.swipe = maxf(float(cds.swipe), 0.8)
				_start("chase")
		"charge_wind":   # his flex, his roar; then the run
			if z.attack != "boss_flex":
				_clip("boss_flex")
				_sound("zombie_aggro", z.pos)
			z.atk = minf(0.8 + st_t / CHARGE_WIND * 2.2, z.atk_len)
			if st_t < CHARGE_WIND - 0.3:
				look.call(6.0)
			if st_t >= CHARGE_WIND:
				z.atk = -1.0
				dir = Vector2(sin(z.facing), cos(z.facing))
				_start("charge", CHARGE_T)
		"charge":
			var before := Vector2(z.pos.x, z.pos.z)
			z._move_toward(dir.x, dir.y, CHARGE_SPEED, 30.0, dt, grid)
			var moved := Vector2(z.pos.x, z.pos.z).distance_to(before)
			if pl.alive and Vector2(pl.pos.x - z.pos.x, pl.pos.z - z.pos.z).length() < z.radius + 0.8:
				_hurt(CHARGE_DMG)
				if knock.is_valid():
					knock.call(Vector3(dir.x, 0, dir.y), 9.0)
				_shake(0.5)
				cds.charge = 9.0 * quick
				_start("recover", 0.8)
				return
			if lab:
				var ti := lab.tank_near(z.pos, z.radius + 0.95)
				if ti >= 0:   # into a tank: it bursts over him
					lab.smash_tank(ti)
					events.append({ "kind": "goo", "k": GOO_DMG })
					_sound("acid_hiss", z.pos)
					_stun(GOO_STUN)
					_goo_t = GOO_STUN
					return
				for i in lab.pylons.size():
					var p: Dictionary = lab.pylons[i]
					var pa: Vector3 = p.at
					if p.up and Vector2(pa.x - z.pos.x, pa.z - z.pos.z).length() < z.radius + 0.95:
						lab.overload(i, true)
						_stun(STUN_PYLON)
						return
			if st_t > 0.25 and moved < CHARGE_SPEED * dt * 0.3:
				_sound("blast_ground", z.pos + Vector3(dir.x, 1.0, dir.y))
				_stun(STUN_WALL)
				return
			if st_t >= CHARGE_T:
				cds.charge = 9.0 * quick
				_start("recover", 0.6)
		"throw_wind":
			look.call(5.0)
			z.atk = minf(z.atk + dt * z.atk_hit / THROW_WIND, z.atk_hit)
			if st_t >= THROW_WIND:
				_hurl(pl)
				cds.throw = 8.0 * quick
				_start("throw_after")
		"throw_after":   # the rest of the throw, then back to his idle
			z.atk += dt * 1.4
			if z.atk >= z.atk_len:
				z.atk = -1.0
				_start("chase")
		"stunned":
			z.stagger = 0.35
			if st_t >= st_len:
				z.stagger = 0.0
				_start("chase")
		"kneel":
			z.stagger = 0.6
			var k := st_t / st_len
			z.pos.y = -0.5 * sin(clampf(k, 0.0, 1.0) * PI) * z.body_scale / SCALE
			if st_t >= st_len:
				z.stagger = 0.0
				z.pos.y = 0.0
				_start("chase")
		"roar":
			look.call(3.0)
			if z.attack != "boss_flex":
				_clip("boss_flex")
			z.atk = minf(0.9 + st_t / ROAR_T * 2.2, z.atk_len)   # the flex's middle: arms up, his chest thrown out
			if st_t < dt * 1.5:
				_sound("zombie_aggro", z.pos)
				_shake(0.4)
			if _act != "" and st_t >= st_len * 0.5:
				if _act == "eyes":
					z.light_eyes(CYAN)
					if fx:
						fx.flash(z.pos + Vector3(0, 1.6 * z.body_scale, 0), CYAN, 5.0, 0.6, 10.0)
				elif lab:
					lab.flood()
				_act = ""
			if st_t >= st_len:
				z.atk = -1.0
				_start("chase")
		"recover":
			z.atk = -1.0
			if st_t >= st_len:
				_hide_marks()
				_start("chase")


## Pose him by clip `name` (Zombie's attack slot), from its start.
func _clip(name: String) -> void:
	if z.clips == null or not z.clips.has(name):
		return
	z.attack = name
	var info := z.clips.info(name)
	z.atk_len = info.length
	z.atk_hit = info.hit
	z.atk_rate = z.atk_hit / Zombie.WINDUP
	z.atk = 0.0
	z.atk_done = false


## His walk clip: the mutant's walk, or its run in a charge.
func _gait(name: String) -> void:
	if z.walk == name or z.clips == null or not z.clips.has(name):
		return
	z.walk = name
	z.walk_speed = maxf(0.05, float(z.clips.info(name).speed)) * z.body_scale
	z.stride = 1.0


## A shockwave out from where he stands, `r` m across in SHOCK_T: a ring of light along the floor, dust and stones
## thrown up along it.
func _shockwave(r: float) -> void:
	_shock_t = 0.0
	_shock.set_meta("r", r)
	_shock.position = Vector3(z.pos.x, 0.12, z.pos.z)
	_shock.scale = Vector3(0.3, 1.0, 0.3)
	_shock.visible = true
	if fx:
		for k in 24:
			var a := TAU * k / 24.0
			var d := Vector3(cos(a), 0, sin(a))
			fx.spawn(z.pos + d * 0.8 + Vector3(0, 0.15, 0), d * r / SHOCK_T * 0.9 + Vector3(0, 2.5, 0), randf_range(0.08, 0.16),
				randf_range(0.5, 0.8), Color("#8a8070"), 8.0, 0.6)


func _shock_frame(dt: float) -> void:
	if _shock_t < 0.0:
		return
	_shock_t += dt
	var k := clampf(_shock_t / SHOCK_T, 0.0, 1.0)
	var r := float(_shock.get_meta("r", LEAP_R))
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	_shock.scale = Vector3(r * e, 1.0, r * e)
	_shock_mat.albedo_color = Color(2.4, 2.0, 1.5, 0.85 * (1.0 - k * k))
	if k >= 1.0:
		_shock_t = -1.0
		_shock.visible = false


## Down: the shock round him. The hunter in it is hurt and thrown out of it.
func _land(pl: Player) -> void:
	_leap_ring.visible = false
	_shockwave(LEAP_R)
	_sound("blast_ground", z.pos)
	_sound("shatter", z.pos)
	_shake(0.9)
	if fx:
		for k in 16:
			var a := TAU * k / 16.0
			var p := z.pos + Vector3(cos(a), 0, sin(a)) * LEAP_R * 0.8
			fx.burst(p + Vector3(0, 0.1, 0), 4, { "colors": "stone", "speed": 3.0, "up": 4.0, "size": [0.06, 0.16], "life": [0.5, 1.0], "grav": 12.0 })
		fx.burst(z.pos, 30, { "colors": "dirt", "speed": 5.0, "up": 1.5, "size": [0.12, 0.3], "life": [0.6, 1.4], "grow": 0.6 })
		fx.flash(z.pos + Vector3(0, 0.5, 0), CYAN, 4.0, 0.4, LEAP_R * 2.0)
	var away := Vector2(pl.pos.x - z.pos.x, pl.pos.z - z.pos.z)
	if pl.alive and away.length() < LEAP_R + 0.3:
		_hurt(LEAP_DMG)
		if knock.is_valid():
			var n := away.normalized() if away.length() > 0.05 else Vector2(sin(z.facing), cos(z.facing))
			knock.call(Vector3(n.x, 0, n.y), 9.0)


func _stun(t: float) -> void:
	_shake(0.6)
	cds.charge = 9.0
	_start("stunned", t)


func _hurt(dmg: float) -> void:
	if hurt_player.is_valid():
		hurt_player.call(dmg, z)


## The rift's line, from his feet out toward the hunter (`n`), as far as the floor goes (a wall stops it): the
## marks along it lit as a warning.
func _wind_rift(grid: WorldGrid, n: Vector2) -> void:
	var a := Vector2(z.pos.x, z.pos.z) + n * 1.2
	var len_ := 0.0
	while len_ < RIFT_LEN:
		var p := a + n * (len_ + 0.5)
		if not grid.is_clear(p.x, p.y, 0.05):
			break
		len_ += 0.5
	var b := a + n * maxf(len_, 1.0)
	_rift = [a, b]
	var count := clampi(ceili(len_ / 0.7), 1, _marks.size())
	for k in _marks.size():
		var mi: MeshInstance3D = _marks[k]
		mi.visible = k < count
		if mi.visible:
			var p := a.lerp(b, (k + 0.5) / count) + Vector2(-n.y, n.x) * randf_range(-0.2, 0.2)
			mi.position = Vector3(p.x, 0.05, p.y)
			mi.rotation.y = -atan2(n.y, n.x) + randf_range(-0.5, 0.5)


## His fists land: the eruption runs out along the line from them (`_wave_frame`): a pillar of light up out of the
## floor every RIFT_STEP, stones and dust thrown up, flashes; the hunter's hurt when it reaches him. The cracks
## glow on a while after.
func _erupt(_pl: Player) -> void:
	if _rift.is_empty():
		return
	var a: Vector2 = _rift[0]
	_wave = 0.0
	_wave_hit = false
	_wave_done = 0
	_glow_t = 0.0
	_mark_mat.albedo_color = Color(3.0, 3.0, 3.0, 1.0)
	_sound("blast_ground", Vector3(a.x, 0.5, a.y))
	_sound("shatter", Vector3(a.x, 0.5, a.y))
	_shake(0.6)
	if fx:
		fx.flash(Vector3(a.x, 0.8, a.y), CYAN, 6.0, 0.5, 9.0)


## The eruption's run, the pillars rising and going, the cracks' glow.
func _wave_frame(dt: float, pl: Player) -> void:
	for pp: Array in _pillars:   # each pillar: up in a blink, then thins and goes
		if float(pp[2]) < 0.0:
			continue
		pp[2] = float(pp[2]) + dt
		var t := float(pp[2])
		var mi: MeshInstance3D = pp[0]
		var hgt := 3.6 * smoothstep(0.0, 0.12, t) * (1.0 + 0.3 * t)
		var w := 0.55 * (1.0 - smoothstep(0.15, 0.7, t)) + 0.05
		mi.scale = Vector3(w, maxf(hgt, 0.01), w)
		mi.position.y = hgt * 0.5
		(pp[1] as StandardMaterial3D).albedo_color = Color(CYAN.r * 2.6, CYAN.g * 2.6, CYAN.b * 2.6, 0.85 * (1.0 - smoothstep(0.2, 0.75, t)))
		if t > 0.75:
			pp[2] = -1.0
			mi.visible = false
	if _glow_t >= 0.0:
		_glow_t += dt
		var g := 1.0 - smoothstep(0.3, RIFT_GLOW_T, _glow_t)
		if _wave < 0.0:
			_mark_mat.albedo_color = Color(CYAN.r * (0.6 + 2.4 * g), CYAN.g * (0.6 + 2.4 * g), CYAN.b * (0.6 + 2.4 * g), 0.9 * g)
		if _glow_t >= RIFT_GLOW_T:
			_glow_t = -1.0
			_hide_marks()
	if _wave < 0.0 or _rift.is_empty():
		return
	var a: Vector2 = _rift[0]
	var b: Vector2 = _rift[1]
	var len_ := a.distance_to(b)
	var n := (b - a) / maxf(len_, 0.01)
	_wave += dt * RIFT_WAVE
	while _wave_done * RIFT_STEP <= minf(_wave, len_):
		var d := _wave_done * RIFT_STEP
		var p := a + n * d + Vector2(-n.y, n.x) * randf_range(-0.25, 0.25)
		_wave_done += 1
		_pillar(Vector3(p.x, 0, p.y))
		if fx:
			fx.burst(Vector3(p.x, 0.1, p.y), 7, { "colors": "stone", "speed": 3.0, "up": 6.0, "size": [0.06, 0.18], "life": [0.5, 1.2], "grav": 12.0 })
			fx.burst(Vector3(p.x, 0.1, p.y), 3, { "colors": "dirt", "speed": 1.5, "up": 1.0, "size": [0.15, 0.3], "life": [0.6, 1.3], "grow": 0.6 })
			for k in 3:
				fx.spawn(Vector3(p.x, 0.2, p.y), Vector3(randf_range(-1.0, 1.0), randf_range(6.0, 10.0), randf_range(-1.0, 1.0)), randf_range(0.05, 0.1),
					randf_range(0.4, 0.7), CYAN, 6.0, 1.0)
			if _wave_done % 5 == 0:
				fx.flash(Vector3(p.x, 1.0, p.y), CYAN, 3.5, 0.3, 6.0)
		if _wave_done % 6 == 0:
			_sound("blast_ground", Vector3(p.x, 0.5, p.y))
	# the hunter, when the front reaches him
	var me := Vector2(pl.pos.x, pl.pos.z)
	var q := Geometry2D.get_closest_point_to_segment(me, a, b)
	if not _wave_hit and pl.alive and q.distance_to(me) < RIFT_W + 0.3 and a.distance_to(q) <= _wave:
		_wave_hit = true
		_hurt(RIFT_DMG)
		if knock.is_valid():
			var away := (me - q).normalized() if me.distance_to(q) > 0.05 else Vector2(-n.y, n.x)
			knock.call(Vector3(away.x, 0, away.y), 6.0)
	if _wave >= len_:
		_wave = -1.0


func _pillar(at: Vector3) -> void:
	for pp: Array in _pillars:
		if float(pp[2]) < 0.0:
			pp[2] = 0.0
			var mi: MeshInstance3D = pp[0]
			mi.position = at
			mi.rotation.y = randf() * TAU
			mi.visible = true
			return


func _hide_marks() -> void:
	_wave = -1.0
	for mi: MeshInstance3D in _marks:
		mi.visible = false
	_rift = []


## A slab torn up and hurled at where the hunter will be; a ring marks where it'll land.
func _hurl(pl: Player) -> void:
	var fwd := Vector3(sin(z.facing), 0, cos(z.facing))
	_slab_from = z.pos + Vector3(0, 1.3 * z.body_scale, 0) + fwd * 0.8
	var lead := pl.pos + pl.vel * 0.6
	var flat := lead - z.pos
	flat.y = 0
	if flat.length() > 15.0:
		lead = z.pos + flat.normalized() * 15.0
	_slab_to = Vector3(lead.x, 0.2, lead.z)
	_slab_t = 0.0
	_slab.visible = true
	_ring.visible = true
	_ring.position = Vector3(_slab_to.x, 0.06, _slab_to.z)
	_sound("stone_prise", z.pos)
	if fx:
		fx.burst(z.pos + fwd * 1.2, 16, { "colors": "stone", "speed": 3.0, "up": 3.0, "size": [0.05, 0.12], "life": [0.4, 0.9], "grav": 10.0 })


func _slab_frame(dt: float, pl: Player) -> void:
	if _slab_t < 0.0:
		return
	_slab_t += dt
	var k := clampf(_slab_t / THROW_FLIGHT, 0.0, 1.0)
	_slab.position = _slab_from.lerp(_slab_to, k) + Vector3(0, 4.0 * sin(k * PI), 0)
	_slab.rotation = Vector3(_slab_t * 5.0, _slab_t * 3.0, 0)
	_ring_mat.albedo_color = Color(1.6, 1.25, 0.9, 0.3 + 0.5 * absf(sin(_slab_t * 12.0)))
	if k >= 1.0:
		_slab_t = -1.0
		_slab.visible = false
		_ring.visible = false
		_sound("blast_ground", _slab_to)
		_shake(0.4)
		if fx:
			fx.burst(_slab_to, 30, { "colors": "stone", "speed": 5.0, "up": 4.0, "size": [0.06, 0.18], "life": [0.5, 1.2], "grav": 12.0 })
			fx.burst(_slab_to, 20, { "colors": "dirt", "speed": 3.0, "up": 1.5, "size": [0.1, 0.25], "life": [0.6, 1.4], "grow": 0.5 })
		if pl.alive and Vector2(pl.pos.x - _slab_to.x, pl.pos.z - _slab_to.z).length() < THROW_R:
			_hurt(THROW_DMG)


## Turning (`k` 0..1 of TURN_T): what's left of the man goes in three tears. His sleeves (a fifth in); his habit
## off his chest, rags left at his waist, his ribs and wounds bared (under half); the rot over the rest of him, bone
## at his forearms, his hair gone in patches, his jaw hanging (seven tenths). Each with blood flying off him.
func _zombify(k: float) -> void:
	var stage := 3 if k >= 0.7 else (2 if k >= 0.45 else (1 if k >= 0.2 else 0))
	while _rot < stage:
		_rot += 1
		_tear(_rot)


func _tear(stage: int) -> void:
	var shapes := Shapes.new()
	var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
	var hang := func(part: String, nm: String, build: Callable) -> void:
		var m := z.mesh_of(part)
		if m == null:
			return
		var st := Shapes.begin()
		build.call(st, z.half[z.parts.find(part)] as Vector3)
		Gaoler._hang(shapes, st, mat, m, nm)
	var hide := func(nm: String) -> void:
		for n: Node in z.find_children(nm, "", true, false):
			(n as Node3D).visible = false
	var blood := ["#5a0a08", "#3a0604", "#6a100c"]
	var rot := ["#4a5a3a", "#3a4a2e", "#2a2a1e"]
	if stage >= 2:
		_rot_skin()
	match stage:
		1:   # the sleeves split and hang off him in strips
			hide.call("Edmund_sleeve*")
			for arm: String in ["armUL", "armUR"]:
				hang.call(arm, "Edmund_rag", func(st: SurfaceTool, h: Vector3) -> void:
					for k in 3:
						shapes.ob(st, Vector3(h.x * (0.9 - 0.9 * k), -h.y * 0.3, h.z * 0.6), Vector3(0.05, h.y * randf_range(0.8, 1.4), 0.02),
							Vector3(0, 0, randf_range(-0.3, 0.3)), HABIT)
					shapes.ob(st, Vector3(0, h.y * 0.1, h.z * 1.05), Vector3(h.x * 1.2, h.y * 0.5, 0.02), Vector3.ZERO, blood[0]))
		2:   # the habit off his chest: rags at his waist, his ribs and wounds
			hide.call("Edmund_habit*")
			hang.call("torso", "Edmund_rags", func(st: SurfaceTool, h: Vector3) -> void:
				for k in 9:   # strips round his waist, every length
					var a := TAU * k / 9.0
					shapes.ob(st, Vector3(sin(a) * h.x * 1.1, -h.y * 1.25, cos(a) * h.z * 1.1), Vector3(0.09, h.y * randf_range(0.5, 1.3), 0.025),
						Vector3(randf_range(-0.2, 0.2), a, randf_range(-0.15, 0.15)), HABIT if k % 3 else HABIT_DARK)
				shapes.ob(st, Vector3(0, -h.y * 0.85, 0), h * 2.0 * Vector3(1.18, 0.05, 1.2), Vector3.ZERO, CORD)
				shapes.ob(st, Vector3(0, h.y * 0.3, -h.z * 1.02), Vector3(h.x * 1.6, h.y * 1.2, 0.03), Vector3(0.1, 0, 0), HABIT_DARK)   # a rag still on his back
				for k in 5:   # his ribs through the split skin
					shapes.ob(st, Vector3(0, h.y * (0.55 - 0.22 * k), h.z * 1.03), Vector3(h.x * (1.3 - 0.08 * k), 0.025, 0.02), Vector3(0, 0, 0.1 * (k % 2) - 0.05), "#d8cfb8")
				shapes.ob(st, Vector3(-h.x * 0.1, h.y * 0.05, h.z * 1.01), Vector3(h.x * 1.0, h.y * 1.3, 0.015), Vector3.ZERO, blood[1])
				for k in 4:
					shapes.ob(st, Vector3(randf_range(-h.x, h.x) * 0.9, randf_range(-h.y, h.y) * 0.8, h.z * 1.04), Vector3(randf_range(0.06, 0.14), randf_range(0.05, 0.12), 0.015),
						Vector3(0, 0, randf()), blood[k % 3]))
		3:   # the rot over the rest of him; bone at his forearms; his hair in patches; his jaw hanging
			for part: String in ["armUL", "armUR", "armLL", "armLR", "legUL", "legUR", "legLL", "legLR", "torso", "head"]:
				hang.call(part, "Edmund_rot", func(st: SurfaceTool, h: Vector3) -> void:
					for k in 5:
						var side := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)][k % 4] as Vector3
						var at := Vector3(side.x * h.x * 1.03, randf_range(-h.y, h.y) * 0.8, side.z * h.z * 1.03)
						var sz := Vector3(0.015 if side.x != 0.0 else randf_range(0.05, 0.13), randf_range(0.05, 0.16), 0.015 if side.z != 0.0 else randf_range(0.05, 0.13))
						shapes.ob(st, at, sz, Vector3.ZERO, (rot + blood)[randi() % 6]))
			for arm: String in ["armLL", "armLR"]:
				hang.call(arm, "Edmund_bone", func(st: SurfaceTool, h: Vector3) -> void:
					shapes.ob(st, Vector3(h.x * 0.4, -h.y * 0.3, h.z * 1.05), Vector3(0.025, h.y * 1.1, 0.02), Vector3.ZERO, "#d8cfb8"))
			hide.call("Edmund_tonsure*")
			hang.call("head", "Edmund_face", func(st: SurfaceTool, h: Vector3) -> void:
				shapes.ob(st, Vector3(h.x * 0.98, h.y * 0.35, 0), Vector3(0.02, h.y * 0.3, h.z * 1.2), Vector3.ZERO, "#4a3a2a")   # a patch of his hair left
				shapes.ob(st, Vector3(0, -h.y * 0.55, h.z * 1.02), Vector3(h.x * 0.8, h.y * 0.35, 0.02), Vector3.ZERO, "#140606")   # the mouth, open
				shapes.ob(st, Vector3(0, -h.y * 0.95, h.z * 0.75), Vector3(h.x * 0.8, 0.04, h.z * 0.5), Vector3(0.5, 0, 0), "#5a4a3a")   # the jaw, hanging
				for s: float in [-1.0, 1.0]:   # sunken sockets
					shapes.ob(st, Vector3(s * h.x * 0.4, h.y * 0.2, h.z * 1.01), Vector3(h.x * 0.38, h.y * 0.25, 0.015), Vector3.ZERO, "#1a0c0a"))
			if z.clips and z.clips.has("walk_c"):   # the heavy gait of the big ones
				z.walk = "walk_c"
	shapes.free_root()
	_sound("splatter", chest())
	_shake(0.25)
	if fx:
		fx.burst(chest(), 26, { "colors": "blood", "speed": 5.0, "up": 2.0, "size": [0.05, 0.14], "life": [0.5, 1.2], "grav": 12.0 })
		fx.burst(chest(), 14, { "colors": "rot", "speed": 3.0, "up": 1.0, "size": [0.08, 0.2], "life": [0.6, 1.4], "grav": 8.0 })


## Gone: his things put away.
func finish() -> void:
	mode = "dead"
	_hide_marks()
	_shell_k = 0.0
	for sh: Variant in _shell:   # (his body's a ragdoll now: no glow left on it)
		if is_instance_valid(sh):
			(sh as Node).queue_free()
	_shell.clear()
	_slab.visible = false
	_ring.visible = false
	_slab_t = -1.0
