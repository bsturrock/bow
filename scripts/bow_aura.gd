class_name BowAura
extends Node3D
## What the Odditron's powers do to the bow's looks. A child of a bow model (its frame: the limbs along z, tips
## at z ±0.66 and y 0.24 where the string is, the grip at the origin). Simple now (user, 2026-12-03: "simplify
## the bow effect visuals a bit? no motes, same bow model just glowing bright, colored by effect. particles
## coming off would be cool"): the bow itself glowing in its power's colour (its own meshes again in light,
## breathing; with more than one, pulsing from one colour to the next), each power's own breath of particles off the limbs (EMBER embers rising, RIME frost falling,
## LIVEWIRE sparks, ...), and a little light on him. (The veins, gyroscope rings, motes and tip crystals went.)

const TIP := Vector3(0, 0.24, 0.66)
const SPIN := [1.7, -2.3, 2.9]

var fx: Fx                      # particles (null: none)
var perks: Array = []
var colors: Array = []          # Color per perk
var _veins: Array = []          # ShaderMaterial per perk
var _rings: Array = []          # [node, axis, speed]
var _motes: Array = []          # [node, perk i, phase, radius, speed]
var _halo: Node3D
var _tips: Array = []
var _light: OmniLight3D
var _shapes := Shapes.new()
var _t := 0.0
var _emit := 0.0
var belly := -0.03              # the grip's belly, y (set from the bow's own mesh)
var rng := RandomNumberGenerator.new()   # its looks roll anew with each name (user: "can also be kind of random")
var style := 0                  # the halo: 0 broken arcs, 1 a sunburst of spikes, 2 two rings of beads turning against each other


func _init() -> void:
	name = "BowAura"


func _exit_tree() -> void:
	_shapes.free_root()


func setup(fx_: Fx) -> BowAura:
	fx = fx_
	return self


## The powers it shows (Bow perks, oldest first): rebuilt from scratch. `seed_`: its looks (the bow's name's
## hash: the same bow looks the same till it's powered again).
func set_perks(ids: Array, seed_ := 0) -> void:
	perks = ids.duplicate()
	rng.seed = seed_
	style = rng.randi_range(0, 2)
	colors = perks.map(func(id: String) -> Color: return Color(String(Bow.PERKS[id].color)))
	for c in get_children():
		c.queue_free()
	_veins = []
	_rings = []
	_motes = []
	_tips = []
	_halo = null
	_light = null
	visible = not perks.is_empty()
	if perks.is_empty():
		return
	_measure()
	_build_shell()
	_light = OmniLight3D.new()
	_light.light_color = _mix()
	_light.light_energy = 1.8
	_light.light_specular = 0.0
	_light.omni_range = 2.6
	_light.shadow_enabled = false
	add_child(_light)


## The bow's own belly at the grip, from its mesh, so the veins lie on the limbs.
func _measure() -> void:
	var p := get_parent() as Node3D
	if p == null:
		return
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", false, false):
		if mi.mesh and mi.get_parent() == p:
			# in the aura's own frame: the slung bow's mesh lies another way (Game._bow_look turns the aura to it)
			belly = minf(belly, (transform.affine_inverse() * mi.transform * mi.mesh.get_aabb()).position.y)
	belly = clampf(belly, -0.08, 0.0)


const CYCLE := 1.6             # s on each power's colour (held, then eased into the next)


## The glow's colour now: its one power's, or stepping round them all.
func _now_color() -> Color:
	if colors.size() <= 1:
		return _mix()
	var u := _t / CYCLE
	var i := int(u) % colors.size()
	var f := smoothstep(0.55, 1.0, u - floorf(u))
	return (colors[i] as Color).lerp(colors[(i + 1) % colors.size()], f)


func _mix() -> Color:
	var c := Color(0, 0, 0)
	for k: Color in colors:
		c += k
	return c / maxf(1.0, colors.size())


## A point on a limb: s 0 the grip, 1 the tip; `side` +1 / -1 the limb; `x` across it.
func _limb(s: float, side: float, x := 0.0) -> Vector3:
	var y := lerpf(belly, TIP.y, s * s)
	return Vector3(x, y - 0.012, side * TIP.z * s)


static func _add(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(c.r, c.g, c.b, a)
	return m


func _mesh(st: SurfaceTool, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := _shapes.mesh(st, mat, parent if parent else self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_vein(i: int) -> void:
	var x := (i - (perks.size() - 1) / 2.0) * 0.016
	var st := Shapes.begin()
	for side: float in [-1.0, 1.0]:
		var n := 10
		for k in n:
			_shapes.tube(st, _limb(float(k) / n, side, x), _limb(float(k + 1) / n, side, x), 0.02, Color.WHITE, 6)
	var c: Color = colors[i]
	var m := _shapes.glow_mat(c.to_html(false), c.to_html(false), 4.5)
	_mesh(st, m)
	_veins.append(m)


func _build_ring(i: int) -> void:
	var tilt := Node3D.new()
	tilt.rotation = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6)) if i > 0 else Vector3.ZERO
	add_child(tilt)
	var spinner := Node3D.new()
	tilt.add_child(spinner)
	var r := 0.085 + 0.03 * i
	var st := Shapes.begin()
	_shapes.ring(st, Vector3.ZERO, Vector3.BACK, r, r + 0.016, 0.012, Color.WHITE, 24)
	for k in 3:   # beads on it
		var a := TAU * k / 3.0
		_shapes.ob(st, Vector3(cos(a), sin(a), 0) * (r + 0.004), Vector3(0.032, 0.032, 0.032), Vector3(0.6, 0.6, a), "#ffffff")
	_mesh(st, _add(colors[i], 0.85), spinner)
	_rings.append([spinner, Vector3.BACK, float(SPIN[i % 3]) * rng.randf_range(0.7, 1.4)])


func _build_motes(i: int) -> void:
	var c: Color = colors[i]
	for k in rng.randi_range(3, 6):
		var st := Shapes.begin()
		_shapes.ob(st, Vector3.ZERO, Vector3(0.045, 0.045, 0.045), Vector3(0.6, 0.6, 0.0), "#ffffff")
		var mi := _mesh(st, _add(c, 0.95))
		_motes.append([mi, i, rng.randf() * TAU, rng.randf_range(0.28, 0.5), rng.randf_range(0.7, 1.8) * (1.0 if rng.randf() < 0.7 else -1.0)])


func _build_tips() -> void:
	var c: Color = colors[-1]
	for side: float in [-1.0, 1.0]:
		var node := Node3D.new()
		node.position = Vector3(0, TIP.y, side * (TIP.z + 0.03))
		add_child(node)
		var st := Shapes.begin()
		_shapes.ob(st, Vector3.ZERO, Vector3(0.06, 0.06, 0.11), Vector3(0.785, 0.0, 0.785), "#ffffff")
		_mesh(st, _shapes.glow_mat(c.to_html(false), c.to_html(false), 4.0), node)
		_tips.append(node)


## A halo standing round the whole bow, in the bow's plane: broken arcs (two more for each power held), each
## in one of its colours, turning slowly; a thin whole ring inside them.
## The bow itself aglow: its own meshes again, a shade bigger, in light (its powers' colours mixed), breathing.
var _shell: Array = []          # StandardMaterial3D


func _build_shell() -> void:
	_shell = []
	var p := get_parent() as Node3D
	if p == null:
		return
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", false, false):
		if mi.mesh == null or mi.get_parent() != p:
			continue
		for k in 3:   # a tight bright skin, a wider one, a soft bloom
			var g := MeshInstance3D.new()
			g.mesh = mi.mesh
			var c := _mix().lightened(0.35) if k == 0 else _mix()
			var a: float = [0.95, 0.5, 0.2][k]
			var m := _add(c, a)
			g.material_override = m
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var grow: float = [1.03, 1.12, 1.3][k]
			# the copy sits on the mesh as it is in the parent, whichever way the aura itself is turned
			g.transform = transform.affine_inverse() * mi.transform * Transform3D(Basis().scaled(Vector3(grow, grow, 1.02)), Vector3.ZERO)
			add_child(g)
			_shell.append([m, a, k])


## A glow over another thing's meshes (the nocked arrow): its own meshes again, a shade bigger, in light.
## Replaces any glow it had; no colours: none.
static func glow_over(target: Node3D, colors: Array) -> void:
	var old := target.get_node_or_null("PowerGlow")
	if old:
		target.remove_child(old)
		old.queue_free()
	if colors.is_empty():
		return
	var mix := Color(0, 0, 0)
	for c: Color in colors:
		mix += c
	mix /= colors.size()
	var holder := Node3D.new()
	holder.name = "PowerGlow"
	for mi: MeshInstance3D in target.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var g := MeshInstance3D.new()
		g.mesh = mi.mesh
		g.material_override = _add(mix.lightened(0.2), 0.5)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.transform = target.global_transform.affine_inverse() * mi.global_transform * Transform3D(Basis().scaled(Vector3.ONE * 1.15), Vector3.ZERO) if target.is_inside_tree() else mi.transform
		holder.add_child(g)
	target.add_child(holder)


func _build_halo() -> void:
	_halo = Node3D.new()
	_halo.position = Vector3(0, 0.12, 0)
	add_child(_halo)
	var arcs := 2 + 2 * perks.size()
	var r := rng.randf_range(0.76, 0.9)
	if style == 1:
		# a sunburst: spikes out from the bow, long and short, in its colours
		var n := 16 + 4 * perks.size()
		for k in n:
			var a := TAU * k / n
			var l := (0.22 if k % 2 == 0 else 0.12) * rng.randf_range(0.8, 1.2)
			var st := Shapes.begin()
			_shapes.ob(st, Vector3(0, sin(a), cos(a)) * (r - 0.1 + l / 2.0), Vector3(0.02, 0.028, l), Vector3(-a, 0, 0), "#ffffff")
			_mesh(st, _add(colors[k % colors.size()], 0.6), _halo)
		return
	if style == 2:
		# two rings of beads, turning against each other (the inner one is the halo's child)
		for ring in 2:
			var holder := _halo if ring == 0 else Node3D.new()
			if ring == 1:
				_halo.add_child(holder)
				_rings.append([holder, Vector3.RIGHT, -0.9])
			var rr := r - 0.12 * ring
			var n := 18 + 6 * perks.size() - 6 * ring
			var st := Shapes.begin()
			for k in n:
				var a := TAU * k / n
				_shapes.ob(st, Vector3(0, sin(a), cos(a)) * rr, Vector3(0.04, 0.04, 0.04), Vector3(-a, 0.785, 0.785), "#ffffff")
			_mesh(st, _add(colors[ring % colors.size()], 0.8), holder)
		return
	for k in arcs:
		var st := Shapes.begin()
		var a0 := TAU * k / arcs
		var span := TAU / arcs * 0.62
		var n := 6
		for j in n:
			var a := a0 + span * (j + 0.5) / n
			_shapes.ob(st, Vector3(0, sin(a), cos(a)) * r, Vector3(0.024, 0.03, TAU * r / arcs * 0.62 / n + 0.006), Vector3(-a, 0, 0), "#ffffff")
		_mesh(st, _add(colors[k % colors.size()], 0.7), _halo)
	var st2 := Shapes.begin()
	_shapes.ring(st2, Vector3.ZERO, Vector3.RIGHT, r - 0.07, r - 0.058, 0.008, Color.WHITE, 48)
	_mesh(st2, _add(_mix(), 0.35), _halo)


func _process(dt: float) -> void:
	if perks.is_empty() or not is_visible_in_tree():
		return
	_t += dt
	# pulses running from the grip out to the tips
	for i in _veins.size():
		(_veins[i] as ShaderMaterial).set_shader_parameter("emissive_intensity", 3.5 + 2.5 * maxf(0.0, sin(_t * 4.0 - i * 2.1)))
	for r: Array in _rings:
		(r[0] as Node3D).rotate(r[1], float(r[2]) * dt)
	for m: Array in _motes:
		var a: float = float(m[2]) + _t * float(m[4])
		var rr: float = m[3]
		(m[0] as Node3D).position = Vector3(sin(a * 1.3) * 0.12, 0.12 + sin(a) * rr * 0.55, cos(a) * rr * 1.6)
		(m[0] as Node3D).rotate_y(dt * 3.0)
	if _halo:
		_halo.rotate_x(dt * 0.35)
	# more than one power: the glow pulses from one's colour to the next (user, 2026-12-03: "multiple buffs, the
	# bow pulses between colors?"), each held a moment, then a breath across to the next
	var now := _now_color()
	for sh: Array in _shell:
		var m: StandardMaterial3D = sh[0]
		var c := now.lightened(0.35) if int(sh[2]) == 0 else now
		m.albedo_color = Color(c.r, c.g, c.b, float(sh[1]) * (0.75 + 0.25 * sin(_t * 3.0)))
	for t: Node3D in _tips:
		t.rotate_z(dt * 2.0)
		t.scale = Vector3.ONE * (1.0 + 0.15 * sin(_t * 5.0))
	if _light:
		_light.light_energy = 1.6 + 0.5 * sin(_t * 3.0)
		_light.light_color = now
	_particles(dt)


## Each power's own breath off the limbs, in the world.
func _particles(dt: float) -> void:
	if fx == null:
		return
	_emit += dt * 34.0
	while _emit >= 1.0:
		_emit -= 1.0
		var i := randi() % perks.size()
		var id: String = perks[i]
		var c: Color = colors[i]
		var p := global_transform * _limb(randf(), -1.0 if randf() < 0.5 else 1.0)
		match id:
			"ember":
				fx.spawn(p, Vector3(randf_range(-0.2, 0.2), randf_range(0.5, 1.1), randf_range(-0.2, 0.2)), randf_range(0.035, 0.07),
					randf_range(0.4, 0.9), Color("#ffb040") if randf() < 0.5 else c, 0.0, 0.9)
			"rime":
				fx.spawn(p, Vector3(randf_range(-0.15, 0.15), randf_range(-0.3, 0.05), randf_range(-0.15, 0.15)), randf_range(0.035, 0.06),
					randf_range(0.6, 1.2), Color("#e8fbff") if randf() < 0.5 else c, 0.0, 1.0)
			"livewire":
				fx.spawn(p, Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 1.2), randf_range(-1.2, 1.2)), randf_range(0.03, 0.05),
					randf_range(0.1, 0.22), Color("#e0f0ff") if randf() < 0.4 else c, 0.0, 3.0)
			"powder":
				if randf() < 0.3:
					fx.spawn(p, Vector3(0, randf_range(0.2, 0.5), 0), randf_range(0.05, 0.09), randf_range(0.6, 1.0), Color(0.3, 0.28, 0.27, 0.6), 0.0, 1.0)
				else:
					fx.spawn(p, Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.9), randf_range(-0.6, 0.6)), randf_range(0.03, 0.05),
						randf_range(0.2, 0.45), c, 0.0, 2.0)
			"acid":
				fx.spawn(p, Vector3(randf_range(-0.05, 0.05), randf_range(-0.6, -0.2), randf_range(-0.05, 0.05)), randf_range(0.03, 0.05),
					randf_range(0.4, 0.8), Color("#c8ff5a") if randf() < 0.4 else c, 1.5, 1.0)
			"homing":
				# motes drawn in to the bow, as if it were looking for something
				var inward := (global_transform.origin - p).normalized()
				fx.spawn(p - inward * 0.25, inward * randf_range(0.6, 1.1), randf_range(0.03, 0.05), 0.25, c, 0.0, 0.5)
			"ricochet":
				fx.spawn(p, Vector3(randf_range(-0.8, 0.8), randf_range(0.6, 1.4), randf_range(-0.8, 0.8)), randf_range(0.025, 0.045),
					randf_range(0.3, 0.6), Color("#d8fff2") if randf() < 0.4 else c, 5.0, 0.5)
			"reaper":
				if randf() < 0.4:
					fx.spawn(p, Vector3(randf_range(-0.1, 0.1), randf_range(0.15, 0.4), randf_range(-0.1, 0.1)), randf_range(0.05, 0.09),
						randf_range(0.6, 1.1), Color(0.12, 0.02, 0.04, 0.7), 0.0, 1.0)
				else:
					fx.spawn(p, Vector3(randf_range(-0.2, 0.2), randf_range(0.2, 0.6), randf_range(-0.2, 0.2)), randf_range(0.03, 0.05),
						randf_range(0.5, 0.9), c, 0.0, 1.0)
			"graviton":
				# motes pulled down and in, as if the bow were heavier than it is
				var down := (global_transform.origin - p).normalized() * 0.4 + Vector3(0, -1.0, 0)
				fx.spawn(p, down * randf_range(0.5, 1.0), randf_range(0.03, 0.06), randf_range(0.3, 0.6), Color("#d9d2ff") if randf() < 0.3 else c, 0.0, 0.5)
			"gambler":
				# coins flipped off the limbs: gold glints spun up and dropping, now and then its green
				fx.spawn(p, Vector3(randf_range(-0.3, 0.3), randf_range(0.8, 1.4), randf_range(-0.3, 0.3)), randf_range(0.03, 0.05),
					randf_range(0.4, 0.7), Color("#ffd36b") if randf() < 0.6 else c, 5.0, 0.5)
			"lance":
				var along := (global_transform.basis * Vector3(0, -1, 0)).normalized()
				fx.spawn(p, along * randf_range(0.8, 1.6), randf_range(0.03, 0.05), randf_range(0.2, 0.4), c, 0.0, 1.5)
			_:
				fx.spawn(p, Vector3(randf_range(-0.25, 0.25), randf_range(0.1, 0.5), randf_range(-0.25, 0.25)), randf_range(0.035, 0.06),
					randf_range(0.5, 1.0), c, 0.0, 1.0)
