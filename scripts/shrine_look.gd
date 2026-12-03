class_name ShrineLook
extends Node3D
## What the shrine's quest looks and sounds like as it goes (Shrine drives it): the machine in the altar's
## face (its wheel in two rings, gears, the socket and the cell in it, the three symbols), the candles'
## flames and the light they throw, the hum; the cell on the shed's bench, pulsing; the bells swinging and
## the church's rope; the third bell's energy arcing to the shrine; the machine at work and the light
## taking him. Static stone is MapBuilder's; this is what moves or lights.

const BRASS := "#a8843a"
const BRONZE := "#7a5a2a"
const DARK := "#2a241c"
const GLOW := "#6ae8ff"         # the machine's cold light
const CANDLE := "#ffb24a"
const SPIN := { "dormant": 0.0, "powered": 0.22, "waking": 0.5, "awake": 0.35, "use": 5.0 }   # rad/s, the outer ring
const SYM_LIT := 2.2            # a symbol's glow lit, answered, and flaring
const SYM_ANSWERED := 4.5
const SYM_FLARE := 9.0
const MEDALLION := 0.37         # m: the altarpiece's medallions the symbols light on
const SYM_HALF := 0.27          # m: a symbol's half size on one
const HUM_R := 22.0

var q := {}                     # MapBuilder.quest
var fx: Fx
var effects: Effects            # lightning (null: none)
var sfx: Sfx
var hunter := Vector3.ZERO      # where he is (Game, each frame): the hum, the engulf
var state := "dormant"
var using := false
var dial: Node3D
var outer: Node3D
var inner: Node3D
var gears: Array = []           # [node, ratio]
var cell: MeshInstance3D        # in the socket
var cell_mat: ShaderMaterial
var shed_cell: Node3D           # on the shed's bench
var shed_mat: ShaderMaterial
var shed_light: OmniLight3D
var shed_known := false         # he knows the shed's room (Game, each frame): till then no cell, no glow (user)
var _shed_taken := false
var symbols: Array = []         # [node, mat, glow now, glow wanted]
var flames: Array = []          # [node, lit at (s into power-on, -1 never), base scale]
var candle_light: OmniLight3D
var machine_light: OmniLight3D
var hum: AudioStreamPlayer3D
var bells := {}                 # symbol -> { node, t (s since rung, -1 still), rope? }
var spin := 0.0
var power_t := -1.0             # s since the cell went in
var flight := {}                # the third bell's energy in flight: { from, to, t, dur, ball, light }
var engulf_t := -1.0
var beam: MeshInstance3D
var beam_mat: StandardMaterial3D
var _t := 0.0
var _bolt_t := 0.0
var _pulse_t := 2.0
var _pulse_gap := 2.0
var mm := MapMeshes.new()


func setup(quest: Dictionary, order: Array, fx_: Fx, effects_: Effects, sfx_: Sfx) -> ShrineLook:
	q = quest
	fx = fx_
	effects = effects_
	sfx = sfx_
	if q.has("shrine"):
		_build_machine(order)
		_build_flames()
	if q.has("shed"):
		_build_shed_cell()
	for sym: String in q.get("bells", {}):
		_build_bell(sym, q.bells[sym])
	_build_beam()
	return self


func _exit_tree() -> void:
	if is_instance_valid(mm.root):
		mm.root.free()   # MapMeshes makes a root it never needs here


# ------------------------------------------------------------------ building
func _glow_mat(color: String, emissive: String, k: float) -> ShaderMaterial:
	return BhMat.make(BhMat.info({ "color": color, "emissive": emissive, "emissiveIntensity": k }), true, false, true, [])


func _mesh(st: SurfaceTool, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _ob(st: SurfaceTool, at: Vector3, size: Vector3, rot: Vector3, col: String) -> void:
	mm._obox(st, { "at": [at.x, at.y, at.z], "size": [size.x, size.y, size.z], "rot": [rot.x, rot.y, rot.z], "color": col })


## A round bar from p0 to p1, capped.
func _tube(st: SurfaceTool, p0: Vector3, p1: Vector3, r: float, col: Color, n := 10) -> void:
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	for i in n:
		var d0 := u * cos(TAU * i / n) + v * sin(TAU * i / n)
		var d1 := u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)
		mm._quad_toward(st, d0 + d1, col.darkened(0.12), p0 + d0 * r, p0 + d1 * r, p1 + d1 * r, p1 + d0 * r)
		mm._tri_toward(st, ax, col, p1, p1 + d0 * r, p1 + d1 * r)
		mm._tri_toward(st, -ax, col.darkened(0.25), p0, p0 + d1 * r, p0 + d0 * r)


## A flat ring about axis `ax` through `c`: r0 to r1, `thick` deep.
func _ring(st: SurfaceTool, c: Vector3, ax: Vector3, r0: float, r1: float, thick: float, col: Color, n := 28) -> void:
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var f := c + ax * thick / 2.0
	var b := c - ax * thick / 2.0
	for i in n:
		var d0 := u * cos(TAU * i / n) + v * sin(TAU * i / n)
		var d1 := u * cos(TAU * (i + 1) / n) + v * sin(TAU * (i + 1) / n)
		mm._quad_toward(st, ax, col, f + d0 * r0, f + d1 * r0, f + d1 * r1, f + d0 * r1)
		mm._quad_toward(st, -ax, col.darkened(0.3), b + d0 * r0, b + d0 * r1, b + d1 * r1, b + d1 * r0)
		mm._quad_toward(st, d0 + d1, col.darkened(0.12), f + d0 * r1, f + d1 * r1, b + d1 * r1, b + d0 * r1)
		if r0 > 0.001:
			mm._quad_toward(st, -(d0 + d1), col.darkened(0.35), f + d0 * r0, b + d0 * r0, b + d1 * r0, f + d1 * r0)


## A surface turned about the vertical through `base` from a profile [[r, y], ...], each step's outside
## facing away from the axis (or down, inside a bell).
func _lathe(st: SurfaceTool, base: Vector3, prof: Array, col: Color, n := 14) -> void:
	for k in prof.size() - 1:
		var r0: float = prof[k][0]
		var y0: float = prof[k][1]
		var r1: float = prof[k + 1][0]
		var y1: float = prof[k + 1][1]
		for i in n:
			var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
			var want := (d0 + d1) * 0.5 * (y1 - y0) - Vector3.UP * (r1 - r0)
			if want.length() < 1e-5:
				continue
			var shade := col.darkened(0.1 * (0.5 + 0.5 * sin(TAU * i / n * 2.0)))
			mm._quad_toward(st, want, shade, base + d0 * r0 + Vector3(0, y0, 0), base + d1 * r0 + Vector3(0, y0, 0),
				base + d1 * r1 + Vector3(0, y1, 0), base + d0 * r1 + Vector3(0, y1, 0))


## A gear about axis `ax`: a ring with teeth round it.
func _gear(st: SurfaceTool, r: float, ax: Vector3, col: Color, teeth: int) -> void:
	_ring(st, Vector3.ZERO, ax, r * 0.35, r * 0.82, 0.05, col, teeth * 2)
	_ring(st, Vector3.ZERO, ax, 0.0, r * 0.2, 0.08, col.darkened(0.2), 10)
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	for k in teeth:
		var a := TAU * k / teeth
		var d := u * cos(a) + v * sin(a)
		var y := d
		var z := ax
		var x := y.cross(z)
		_ob(st, d * r * 0.88, Vector3(r * 0.16, r * 0.22, 0.05), Basis(x, y, z).get_euler(), col.to_html(false))
	for k in 3:   # spokes
		var a := TAU * k / 3.0 + 0.3
		var d := u * cos(a) + v * sin(a)
		_ob(st, d * r * 0.27, Vector3(0.03, r * 0.5, 0.04), Basis(d.cross(ax), d, ax).get_euler(), col.darkened(0.15).to_html(false))


func _build_machine(order: Array) -> void:
	var sh: Dictionary = q.shrine
	var dpos: Vector3 = sh.dial
	var ax := Vector3.RIGHT   # out of the face
	var brass := Color(BRASS)
	# the wheel: a dark back, two rings turning against each other, the hub and its socket
	dial = Node3D.new()
	dial.position = dpos
	add_child(dial)
	var st := _st()
	_ring(st, Vector3(0.012, 0, 0), ax, 0.0, 0.68, 0.025, Color(DARK), 32)
	_ring(st, Vector3(0.03, 0, 0), ax, 0.12, 0.2, 0.05, brass, 16)
	_ring(st, Vector3(0.028, 0, 0), ax, 0.0, 0.12, 0.02, Color("#0c0b0a"), 12)   # the socket, empty
	_mesh(st, Grey.mat("#ffffff", "", true), dial)
	outer = Node3D.new()
	dial.add_child(outer)
	st = _st()
	_ring(st, Vector3(0.04, 0, 0), ax, 0.5, 0.64, 0.05, brass, 36)
	for k in 12:   # notches round it, every third long
		var a := TAU * k / 12.0
		var d := Vector3(0, cos(a), sin(a))
		var l := 0.1 if k % 3 == 0 else 0.05
		_ob(st, Vector3(0.07, 0, 0) + d * (0.57), Vector3(0.012, l, 0.02), Basis(Vector3.RIGHT, a).get_euler(), "#5a4420")
	_mesh(st, Grey.mat("#ffffff", "", true), outer)
	inner = Node3D.new()
	dial.add_child(inner)
	st = _st()
	_ring(st, Vector3(0.05, 0, 0), ax, 0.27, 0.44, 0.045, Color(BRONZE), 30)
	for k in 3:
		var a := TAU * k / 3.0
		var d := Vector3(0, cos(a), sin(a))
		_ob(st, Vector3(0.05, 0, 0) + d * 0.235, Vector3(0.03, 0.08, 0.04), Basis(Vector3.RIGHT, a).get_euler(), BRONZE)
		_ob(st, Vector3(0.08, 0, 0) + d * 0.355, Vector3(0.01, 0.05, 0.05), Basis(Vector3.RIGHT, a + 0.785).get_euler(), "#c8a24a")
	_mesh(st, Grey.mat("#ffffff", "", true), inner)
	# the cell, in the socket once it's back: hidden till then
	st = _st()
	_tube(st, Vector3(0.0, 0, 0), Vector3(0.2, 0, 0), 0.085, Color("#ffffff"), 12)
	cell_mat = _glow_mat("#9fe8f0", GLOW, 0.0)
	cell = _mesh(st, cell_mat, dial)
	cell.visible = false
	st = _st()
	for x: float in [0.05, 0.15]:
		_ring(st, Vector3(x, 0, 0), ax, 0.08, 0.1, 0.025, Color("#8a8c92"), 12)
	_mesh(st, Grey.mat("#ffffff", "", true), cell).visible = true
	# gears at the face's corners, meshed with the outer ring, and a big one on the south face
	var c: Vector2 = sh.at
	for g: Array in [[Vector3(0, -0.62, 0.86), 0.24, 9], [Vector3(0, -0.62, -0.86), 0.24, 9], [Vector3(0, 0.62, 0.84), 0.17, 7],
			[Vector3(0, 0.62, -0.84), 0.17, 7]]:
		var gn := Node3D.new()
		gn.position = dpos + (g[0] as Vector3) + Vector3(0.03, 0, 0)
		add_child(gn)
		st = _st()
		_gear(st, float(g[1]), ax, brass.darkened(0.1), int(g[2]))
		_mesh(st, Grey.mat("#ffffff", "", true), gn)
		gears.append([gn, -0.64 / float(g[1]), ax])
	var side := Node3D.new()
	side.position = Vector3(c.x - 0.35, 1.45, c.y + 1.15 + 0.03)
	add_child(side)
	st = _st()
	_gear(st, 0.34, Vector3.BACK, brass.darkened(0.2), 12)
	_mesh(st, Grey.mat("#ffffff", "", true), side)
	gears.append([side, 0.5, Vector3.BACK])
	# the altarpiece's three medallions, blank bronze until it has power, then each lit with its symbol, in the
	# shrine's order, left to right as he faces it
	var plates: Array = sh.plates
	for i in plates.size():
		var p: Vector3 = plates[i]
		var disc := Node3D.new()
		disc.position = p
		add_child(disc)
		st = _st()
		_ring(st, Vector3(0.015, 0, 0), ax, 0.0, MEDALLION - 0.04, 0.03, Color("#2a2620"), 24)
		_ring(st, Vector3(0.03, 0, 0), ax, MEDALLION - 0.05, MEDALLION, 0.05, brass.darkened(0.15), 24)
		_mesh(st, Grey.mat("#ffffff", "", true), disc)
		st = _st()
		for s: Dictionary in Glyphs.strokes(String(order[i]), Vector3(0.035, 0, 0), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, SYM_HALF,
				0.06, 0.03):
			_ob(st, s.at, s.size, s.rot, "#3a5a60")
		var node := Node3D.new()
		node.position = p
		add_child(node)
		var mat := _glow_mat("#6a9aa0", GLOW, 0.0)
		_mesh(st, mat, node)
		node.visible = false
		symbols.append([node, mat, 0.0, 0.0])
	machine_light = _light(sh.light, Color(GLOW), 7.0)
	candle_light = _light(Vector3(c.x + 1.2, 1.2, c.y), Color("#ffb060"), 9.0)
	hum = AudioStreamPlayer3D.new()
	hum.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	hum.panning_strength = 0.6
	hum.position = dpos
	add_child(hum)


func _light(at: Vector3, col: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = 0.0
	l.light_specular = 0.0
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.visible = false
	add_child(l)
	return l


func _build_flames() -> void:
	var st := _st()
	mm._cone(st, 0.0, 0.0, 1.0, 0.0, 2.6, Color.WHITE, 5)
	var outer_m := st.commit()
	st = _st()
	mm._cone(st, 0.0, 0.0, 0.55, 0.0, 1.7, Color.WHITE, 5)
	var core_m := st.commit()
	var order: Array = range((q.shrine.candles as Array).size())
	order.shuffle()
	for i in q.shrine.candles.size():
		var cd: Array = q.shrine.candles[i]
		var r: float = cd[1]
		var node := Node3D.new()
		node.position = cd[0]
		add_child(node)
		for part: Array in [[outer_m, CANDLE], [core_m, "#fff1b0"]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = Grey.glow(String(part[1]))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
		var s := maxf(0.035, r * 0.7)
		node.scale = Vector3(s, s, s)
		node.visible = false
		flames.append([node, 0.35 + 0.11 * float(order.find(i)), s])


func _build_shed_cell() -> void:
	var at: Vector3 = q.shed.cell
	shed_cell = Node3D.new()
	shed_cell.position = at + Vector3(0, 0.13, 0)
	add_child(shed_cell)
	var st := _st()
	_tube(st, Vector3(0, 0, -0.22), Vector3(0, 0, 0.22), 0.12, Color.WHITE, 12)
	shed_mat = _glow_mat("#8a9aa0", GLOW, 0.0)
	_mesh(st, shed_mat, shed_cell)
	st = _st()
	for z: float in [-0.22, -0.08, 0.08, 0.22]:
		_ring(st, Vector3(0, 0, z), Vector3.BACK, 0.11, 0.14, 0.04, Color("#8a8c92"), 12)
	for z: float in [-0.27, 0.27]:
		_ring(st, Vector3(0, 0, z), Vector3.BACK, 0.0, 0.07, 0.07, Color("#5a5c62"), 8)
	_mesh(st, Grey.mat("#ffffff", "", true), shed_cell)
	shed_cell.rotation.y = PI / 2.0 + 0.25   # lying along the bench
	shed_light = _light(at + Vector3(0, 0.6, 0.6), Color(GLOW), 6.0)
	# hidden till he knows the room: its glow lit the ground through the walls, and showed over them as
	# they dropped, before he'd been in (user, 2026-12-02)
	shed_cell.visible = false
	shed_light.visible = false


func _build_bell(sym: String, b: Dictionary) -> void:
	var rec := { "t": -1.0, "style": b.style }
	if b.style == "rope":
		var rope := Node3D.new()
		rope.position = b.rope
		add_child(rope)
		var st := _st()
		_tube(st, Vector3(0, 0.95, 0), Vector3(0, 5.4, 0), 0.025, Color("#8a7a5a"), 6)
		for k in 4:   # the sally, striped
			_tube(st, Vector3(0, 1.3 + k * 0.13, 0), Vector3(0, 1.42 + k * 0.13, 0), 0.055, Color("#9a3a2a" if k % 2 == 0 else "#d8cba8"), 8)
		_mesh(st, Grey.mat("#ffffff", "", true), rope)
		rec.node = rope
	else:
		var pivot := Node3D.new()
		pivot.position = b.hang
		add_child(pivot)
		var st := _st()
		var k := 0.82
		var prof := [[0.0, 0.7], [0.18, 0.6], [0.24, 0.3], [0.3, 0.0], [0.36, 0.0], [0.34, 0.06], [0.25, 0.35], [0.22, 0.62],
			[0.17, 0.78], [0.06, 0.84], [0.0, 0.85]]
		var scaled: Array = prof.map(func(p: Array) -> Array: return [float(p[0]) * k, float(p[1]) * k])
		_lathe(st, Vector3(0, -0.95, 0), scaled, Color(BRONZE), 14)
		_ring(st, Vector3(0, -0.2, 0), Vector3.BACK, 0.04, 0.09, 0.04, Color("#3a3b40"), 10)   # the crown's loop
		_tube(st, Vector3(0, -0.6, 0), Vector3(0, -0.92, 0), 0.02, Color("#3a3b40"), 6)        # the clapper
		_tube(st, Vector3(0, -0.92, 0), Vector3(0, -0.98, 0), 0.055, Color("#3a3b40"), 8)
		_mesh(st, Grey.mat("#ffffff", "", true), pivot)
		rec.node = pivot
	bells[sym] = rec


func _build_beam() -> void:
	beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.75
	cm.bottom_radius = 0.95
	cm.height = 14.0
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	beam_mat = StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.no_depth_test = false
	beam_mat.disable_fog = true
	beam_mat.albedo_color = Color(0.55, 0.95, 1.0, 0.0)
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	add_child(beam)


# ------------------------------------------------------------------ what Shrine tells it
func power_on(_order: Array) -> void:
	state = "powered"
	power_t = 0.0
	cell.visible = true
	cell.position.x = -0.25   # slides into the socket
	machine_light.visible = true
	candle_light.visible = true


func cell_taken() -> void:
	_shed_taken = true
	if shed_cell:
		shed_cell.visible = false
		shed_light.visible = false


## The shrine answered bell n (1..3, right), or 0: wrong, every symbol drops back.
func answered(n: int) -> void:
	if n == 0:
		for s: Array in symbols:
			s[2] = 0.0   # snuffed for a beat
			s[3] = SYM_LIT
		_sparks(4)
		return
	if n - 1 < symbols.size():
		symbols[n - 1][2] = SYM_FLARE
		symbols[n - 1][3] = SYM_ANSWERED
	if fx:
		fx.flash(machine_light.position, Color(GLOW), 3.0, 0.6, 9.0)
	_sparks(2)


func ring(sym: String) -> void:
	if bells.has(sym):
		bells[sym].t = 0.0


## The third bell's energy: up from the bell, over the sky, down into the shrine in `dur` s.
func arc(from: Vector3, to: Vector3, dur: float) -> void:
	state = "waking"
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	ball.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#e8fcff")
	m.disable_fog = true
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var l := _light(from, Color(GLOW), 12.0)
	l.visible = true
	l.light_energy = 6.0
	flight = { "from": from, "to": to, "t": 0.0, "dur": dur, "ball": ball, "light": l,
		"h": 22.0 + Vector2(to.x - from.x, to.z - from.z).length() * 0.3 }
	if fx:
		fx.burst(from, 60, { "speed": 7.0, "up": 6.0, "colors": "holy", "size": [0.05, 0.14], "life": [0.4, 1.2], "drag": 1.5 })
		fx.flash(from, Color(GLOW), 8.0, 0.8, 14.0)
	if effects:
		for k in 4:
			effects.bolt(from, from + Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 6.0), randf_range(-1.5, 1.5)), 0.35)


func wake(_order: Array) -> void:
	state = "awake"
	power_t = maxf(power_t, 99.0)   # everything on, at once if from the debug panel
	cell.visible = true
	cell.position.x = 0.0
	machine_light.visible = true
	candle_light.visible = true
	for s: Array in symbols:
		s[2] = SYM_FLARE
		s[3] = SYM_ANSWERED
	cell_taken()
	if fx:
		var p: Vector3 = q.shrine.dial
		fx.flash(p, Color(GLOW), 10.0, 1.2, 16.0)
		fx.burst(p + Vector3(0.6, 0, 0), 120, { "speed": 9.0, "up": 5.0, "colors": "holy", "size": [0.05, 0.16], "life": [0.5, 1.5], "drag": 1.2 })
	_sparks(6)
	if not flight.is_empty():
		_end_arc()


func use_start() -> void:
	using = true


func use_end() -> void:
	using = false
	engulf_t = -1.0
	beam.visible = false


func engulf() -> void:
	engulf_t = 0.0
	beam.visible = true
	if fx:
		fx.flash(hunter + Vector3(0, 1.0, 0), Color(GLOW), 9.0, 1.0, 10.0)


# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	_t += dt
	if q.has("shrine"):
		_machine(dt)
	_shed(dt)
	_bells(dt)
	if not flight.is_empty():
		_arc(dt)
	if engulf_t >= 0.0:
		_engulf(dt)


func _machine(dt: float) -> void:
	var want: float = SPIN.use if using else float(SPIN.get(state, 0.0))
	if power_t >= 0.0 and power_t < 0.6:
		want = 0.0   # the cell's still going in
	spin = move_toward(spin, want, dt * (2.5 if using else 0.25))
	outer.rotate_x(spin * dt)
	inner.rotate_x(-spin * 1.7 * dt)
	for g: Array in gears:
		(g[0] as Node3D).rotate(g[2] as Vector3, spin * float(g[1]) * dt)
	if power_t < 0.0:
		return
	power_t += dt
	cell.position.x = move_toward(cell.position.x, 0.0, dt * 0.5)
	var on := clampf((power_t - 0.4) / 2.0, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_t * (9.0 if using else 2.2))
	cell_mat.set_shader_parameter("emissive_intensity", on * (1.4 + 1.2 * pulse + (3.0 if using else 0.0)))
	for i in flames.size():
		var f: Array = flames[i]
		var node: Node3D = f[0]
		if not node.visible and power_t >= float(f[1]):
			node.visible = true
			if fx:
				fx.burst(node.position + Vector3(0, 0.05, 0), 6, { "speed": 1.0, "up": 1.0, "colors": "spark", "size": [0.02, 0.05], "life": [0.2, 0.5] })
			if sfx and i % 4 == 0:
				sfx.play("candle_light", node.position)
		if node.visible:
			var s: float = f[2]
			node.scale = Vector3(s, s * (0.85 + 0.3 * absf(sin(_t * 11.0 + i * 1.7) * sin(_t * 7.3 + i))), s)
	var lit := clampf((power_t - 0.4) / 2.2, 0.0, 1.0)
	candle_light.light_energy = lit * (1.4 + 0.25 * sin(_t * 13.0) * sin(_t * 7.0))
	var mk := (2.5 + 1.5 * randf()) if using else (0.6 + 0.6 * float(state == "awake")) * (0.8 + 0.2 * pulse)
	machine_light.light_energy = move_toward(machine_light.light_energy, on * mk, dt * 6.0)
	for i in symbols.size():
		var s: Array = symbols[i]
		var node: Node3D = s[0]
		if power_t >= 1.2 + 0.45 * i and not node.visible:
			node.visible = true
			s[2] = SYM_FLARE
			s[3] = maxf(float(s[3]), SYM_LIT)
		s[2] = move_toward(float(s[2]), float(s[3]), dt * 4.0)
		var flick := 1.0 + (0.25 * randf() if using else 0.0)
		(s[1] as ShaderMaterial).set_shader_parameter("emissive_intensity", float(s[2]) * flick)
	# the hum: in with the power, fading with distance from him
	if hum.stream == null and sfx and not (sfx.streams.get("shrine_hum", []) as Array).is_empty():
		hum.stream = sfx.streams.shrine_hum[0]
		var w := hum.stream as AudioStreamWAV
		if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:   # the take's crossfaded end to start, to loop
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
	if hum.stream:
		var d := hum.global_position.distance_to(hunter)
		var vol := on * clampf(1.0 - (d - 2.0) / (HUM_R - 2.0), 0.0, 1.0)
		if vol > 0.01 and not hum.playing:
			hum.play()
		elif vol <= 0.01 and hum.playing:
			hum.stop()
		hum.volume_db = float(Sfx.CUES.shrine_hum.db) + linear_to_db(maxf(vol, 0.001)) + (6.0 if using else 0.0)
		hum.pitch_scale = 1.0 + (spin / float(SPIN.use)) * 0.6
	# now and then a spark crawls over the face; at work, lightning plays over it
	_bolt_t -= dt
	if _bolt_t <= 0.0 and (state == "awake" or using):
		_bolt_t = randf_range(0.06, 0.16) if using else randf_range(2.0, 4.5)
		_sparks(1 if not using else 2)


## Lightning between points of the machine's face.
func _sparks(n: int) -> void:
	if not effects or not q.has("shrine"):
		return
	var d: Vector3 = q.shrine.dial
	for k in n:
		var a := d + Vector3(0.12, randf_range(-0.65, 0.65), randf_range(-0.95, 0.95))
		var b := d + Vector3(0.12, randf_range(-0.65, 0.85), randf_range(-0.95, 0.95))
		if using and randf() < 0.4:
			b = d + Vector3(randf_range(0.6, 1.4), randf_range(-0.8, 1.2), randf_range(-1.6, 1.6))
		effects.bolt(a, b, 0.18, randf() < 0.5)


func _shed(dt: float) -> void:
	if shed_cell == null or _shed_taken:
		return
	shed_cell.visible = shed_known
	shed_light.visible = shed_known
	if not shed_known:
		return
	# now and then it pulses, a different colour each time
	_pulse_t -= dt
	if _pulse_t <= 0.0:
		_pulse_t = randf_range(2.5, 5.0)
		_pulse_gap = _pulse_t
		var cols := ["#6ae8ff", "#b07aff", "#ffb24a", "#7aff9a"]
		var c := Color(String(cols[randi() % cols.size()]))
		shed_mat.set_shader_parameter("emissive", c)
		shed_light.light_color = c
		if sfx and shed_cell.global_position.distance_to(hunter) < 14.0:
			sfx.play("cell_pulse", shed_cell.global_position)
	# each pulse swells and fades over its first 0.9 s, then it's dim till the next
	var since := _pulse_gap - _pulse_t
	var glow := sin(clampf(since / 0.9, 0.0, 1.0) * PI)
	shed_mat.set_shader_parameter("emissive_intensity", 0.7 + 3.2 * glow)
	shed_light.light_energy = 0.35 + 2.6 * glow


func _bells(dt: float) -> void:
	for sym: String in bells:
		var b: Dictionary = bells[sym]
		var t: float = b.t
		if t < 0.0:
			continue
		t += dt
		b.t = t
		var node: Node3D = b.node
		if b.style == "rope":
			node.position.y = -0.35 * sin(clampf(t / 0.7, 0.0, 1.0) * PI)
			if t > 0.8:
				b.t = -1.0
		else:
			node.rotation.x = 0.45 * sin(t * 5.2) * exp(-t * 0.9)
			if t > 5.0:
				node.rotation.x = 0.0
				b.t = -1.0


func _arc(dt: float) -> void:
	flight.t = float(flight.t) + dt
	var k := clampf(float(flight.t) / float(flight.dur), 0.0, 1.0)
	var from: Vector3 = flight.from
	var to: Vector3 = flight.to
	var p := from.lerp(to, k) + Vector3.UP * 4.0 * float(flight.h) * k * (1.0 - k)
	var ball: MeshInstance3D = flight.ball
	var last := ball.position
	ball.position = p
	ball.scale = Vector3.ONE * (0.9 + 0.3 * sin(_t * 30.0))
	(flight.light as OmniLight3D).position = p
	if fx and k > 0.0:
		var steps := 4
		for i in steps:
			var w := last.lerp(p, float(i) / steps)
			var cols := fx.palette("holy")
			fx.spawn(w + Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), randf_range(-0.15, 0.15)), Vector3(randf_range(-0.6, 0.6),
				randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), randf_range(0.08, 0.2), randf_range(0.4, 0.9), cols[randi() % cols.size()], 0.0, 1.0)
	if effects and randf() < dt * 8.0:
		effects.bolt(p, p + Vector3(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2), randf_range(-1.2, 1.2)), 0.12, false)
	if k >= 1.0:
		_end_arc()


func _end_arc() -> void:
	(flight.ball as Node).queue_free()
	(flight.light as Node).queue_free()
	flight = {}


func _engulf(dt: float) -> void:
	engulf_t += dt
	var k := engulf_t / Shrine.ENGULF_T
	beam.position = hunter + Vector3(0, 6.0, 0)
	var a := sin(clampf(k, 0.0, 1.0) * PI)
	beam_mat.albedo_color.a = 0.55 * a
	beam.scale = Vector3(1.0 - 0.5 * k, 1.0, 1.0 - 0.5 * k)
	var d: Vector3 = q.shrine.dial
	if effects and k < 0.7 and randf() < dt * 30.0:
		effects.bolt(d + Vector3(0.15, randf_range(-0.4, 0.4), randf_range(-0.5, 0.5)), hunter + Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.7), randf_range(-0.3, 0.3)), 0.16, true)
	if fx:
		var cols := fx.palette("holy")
		for i in 3:
			var ang := randf() * TAU
			var r := randf_range(0.5, 1.0) * (1.0 - 0.6 * k)
			fx.spawn(hunter + Vector3(cos(ang) * r, randf_range(0.0, 0.4), sin(ang) * r), Vector3(-cos(ang) * 0.6, randf_range(2.5, 5.0), -sin(ang) * 0.6),
				randf_range(0.05, 0.12), randf_range(0.4, 0.9), cols[randi() % cols.size()], 0.0, 0.8)
	if k >= 1.0:
		engulf_t = -1.0
		beam.visible = false
