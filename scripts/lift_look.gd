class_name LiftLook
extends Node3D
## What of the lift moves or comes and goes (Lift drives it; MapBuilder._lift built the winch's frame and the
## beam): the platform (a deck of planks in an iron frame, the lever, a lantern on a post, chains from its
## corners to a ring and one chain on up), the winch's drum and its gear, the cog (once fitted) and the chain
## (once fitted), the shafts (the lift house's, down from its floor; the Undercroft's, up from its ceiling,
## only while riding), the parts where they lie, and the sealed door's seams, barely alight.

const WOOD := "#5a4030"
const WOOD_DARK := "#3e2a1c"
const IRON := "#2a2b2f"
const IRON_LIT := "#4a4c52"
const STONE := "#3a3632"
const STONE_DARK := "#2c2926"
const CHAIN := "#5a5650"
const SEAM := "#6ae8ff"
const RING_Y := 2.6             # the chains from the corners meet this far over the deck
const SHAFT_T := 0.3

var lift: Lift
var q := {}                     # MapBuilder.quest.lift
var shapes := Shapes.new()
var platform: Node3D
var top_chain: MeshInstance3D   # ring to pulley: a unit-tall bar stretched (Y) to fit
var drum: Node3D
var cog: Node3D
var drum_chain: MeshInstance3D  # drum to pulley, once fitted
var shaft_up: Node3D            # the lift house's, below its floor
var shaft_down: Node3D          # the Undercroft's, above its ceiling
var items := {}                 # part id -> Node3D where it lies
var known := {}                 # part id -> he knows its room (Game, each frame): hidden till then
var door_mat: ShaderMaterial
var lantern: OmniLight3D
var _t := 0.0
var _spin := 0.0


func setup(lift_: Lift) -> LiftLook:
	lift = lift_
	q = lift.data
	if q.is_empty():
		return self
	shapes.mm._role = MapMeshes.ROLE_BUILT   # shown in rooms he's not been in yet: it comes down into one
	_build_platform()
	_build_winch()
	_build_shafts()
	_build_items()
	_build_door()
	shapes.free_root()
	apply()
	return self


func _vc() -> ShaderMaterial:
	return Grey.mat("#ffffff", "", true)


# ------------------------------------------------------------------ building
func _build_platform() -> void:
	platform = Node3D.new()
	add_child(platform)
	var h := float(q.half) - 0.04
	var st := Shapes.begin()
	# the deck: planks across, an iron frame round, a cross brace under
	var n := 9
	for k in n:
		var x := -h + (2.0 * h) * (k + 0.5) / n
		shapes.ob(st, Vector3(x, 0.0, 0), Vector3(2.0 * h / n - 0.03, 0.1, 2.0 * h - 0.12), Vector3.ZERO, WOOD if k % 3 else WOOD_DARK)
	for s: float in [-1.0, 1.0]:
		shapes.ob(st, Vector3(s * (h - 0.05), 0.03, 0), Vector3(0.1, 0.14, 2.0 * h), Vector3.ZERO, IRON)
		shapes.ob(st, Vector3(0, 0.03, s * (h - 0.05)), Vector3(2.0 * h, 0.14, 0.1), Vector3.ZERO, IRON)
	shapes.ob(st, Vector3(0, -0.12, 0), Vector3(2.0 * h * 1.35, 0.1, 0.12), Vector3(0, PI / 4.0, 0), IRON)
	shapes.ob(st, Vector3(0, -0.12, 0), Vector3(2.0 * h * 1.35, 0.1, 0.12), Vector3(0, -PI / 4.0, 0), IRON)
	# corner chains up to the ring, the ring
	var ring := Vector3(0, RING_Y, 0)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var c := Vector3(cx * (h - 0.08), 0.1, cz * (h - 0.08))
			shapes.tube(st, c, ring, 0.022, Color(CHAIN), 5)
			shapes.ob(st, c, Vector3(0.12, 0.12, 0.12), Vector3.ZERO, IRON)
	shapes.ring(st, ring, Vector3.UP, 0.08, 0.14, 0.05, Color(IRON_LIT), 12)
	# the lever: a post on the deck's west side and its handle
	var lp := Vector3(-h + 0.35, 0.0, -h + 0.35)
	shapes.ob(st, lp + Vector3(0, 0.5, 0), Vector3(0.12, 1.0, 0.12), Vector3.ZERO, IRON)
	shapes.ob(st, lp + Vector3(0.12, 0.95, 0), Vector3(0.05, 0.6, 0.05), Vector3(0, 0, -0.5), IRON_LIT)
	shapes.ob(st, lp + Vector3(0.26, 1.22, 0), Vector3(0.1, 0.1, 0.1), Vector3.ZERO, "#7a2a20")
	# the lantern's post, opposite corner
	var tp := Vector3(h - 0.3, 0.0, h - 0.3)
	shapes.ob(st, tp + Vector3(0, 0.8, 0), Vector3(0.08, 1.6, 0.08), Vector3.ZERO, IRON)
	shapes.ob(st, tp + Vector3(-0.12, 1.6, 0), Vector3(0.28, 0.05, 0.05), Vector3.ZERO, IRON)
	shapes.ob(st, tp + Vector3(-0.24, 1.42, 0), Vector3(0.14, 0.2, 0.14), Vector3.ZERO, "#3a3226")
	shapes.mesh(st, _vc(), platform)
	var glow := Shapes.begin()
	shapes.ob(glow, tp + Vector3(-0.24, 1.42, 0), Vector3(0.09, 0.15, 0.09), Vector3.ZERO, "#ffffff")
	shapes.mesh(glow, Grey.glow("#ffb45a"), platform)
	lantern = OmniLight3D.new()
	lantern.position = tp + Vector3(-0.24, 1.42, 0)
	lantern.light_color = Color("#ffb45a")
	lantern.light_energy = 1.6
	lantern.omni_range = 6.0
	lantern.omni_attenuation = 1.4
	lantern.light_specular = 0.0
	platform.add_child(lantern)
	# the chain from the ring up to the pulley (or the top of the shaft): stretched to fit each frame
	st = Shapes.begin()
	shapes.ob(st, Vector3(0, 0.5, 0), Vector3(0.05, 1.0, 0.025), Vector3(0, PI / 4.0, 0), CHAIN)
	shapes.ob(st, Vector3(0, 0.5, 0), Vector3(0.025, 1.0, 0.05), Vector3(0, PI / 4.0, 0), IRON_LIT)
	top_chain = shapes.mesh(st, _vc(), self)


func _build_winch() -> void:
	var dc: Vector3 = q.drum
	drum = Node3D.new()
	drum.position = dc
	add_child(drum)
	var len := float(q.winch[3]) - float(q.winch[1]) - 0.8
	var st := Shapes.begin()
	shapes.tube(st, Vector3(0, 0, -len / 2.0), Vector3(0, 0, len / 2.0), 0.32, Color(WOOD), 12)
	for k in 7:   # iron bands and chain wrapped round it
		var z := -len / 2.0 + len * (k + 0.5) / 7.0
		shapes.ring(st, Vector3(0, 0, z), Vector3(0, 0, 1), 0.3, 0.36, 0.08, Color(IRON if k % 2 else CHAIN), 14)
	shapes.tube(st, Vector3(0, 0, -len / 2.0 - 0.3), Vector3(0, 0, len / 2.0 + 0.3), 0.05, Color(IRON), 8)   # the axle
	shapes.mesh(st, _vc(), drum)
	var gear_n := Node3D.new()   # the big wheel on its north end, turning with it
	gear_n.position = Vector3(0, 0, -len / 2.0 - 0.15)
	drum.add_child(gear_n)
	st = Shapes.begin()
	shapes.gear(st, 0.62, Vector3(0, 0, 1), Color(IRON_LIT), 18)
	shapes.mesh(st, _vc(), gear_n)
	# the cog (the part): on the bracket's shaft, meshing with the big wheel; a crank handle on it
	cog = Node3D.new()
	cog.position = dc + Vector3(-0.55, -0.1, -len / 2.0 - 0.15)
	add_child(cog)
	st = Shapes.begin()
	shapes.gear(st, 0.24, Vector3(0, 0, 1), Color("#6a6458"), 9)
	shapes.mesh(st, _vc(), cog)
	# the chain from the drum's top up over the pulley
	var pul: Vector3 = q.pulley
	var a := dc + Vector3(0, 0.36, 0)
	st = Shapes.begin()
	shapes.tube(st, a, pul + Vector3(0.12, 0, 0), 0.025, Color(CHAIN), 5)
	shapes.ring(st, pul, Vector3(0, 0, 1), 0.04, 0.16, 0.06, Color(IRON_LIT), 14)   # the pulley wheel
	drum_chain = shapes.mesh(st, _vc(), self)


## The shafts: four stone walls round the platform's way, the lift house's from its floor down, the
## Undercroft's from its ceiling up, the same height apart as the ride's depth so the switch half way is unseen.
func _build_shafts() -> void:
	var h := float(q.half) + SHAFT_T / 2.0
	var dep := lift.depth()
	var c := float(q.ceiling)
	shaft_up = _shaft(q.top, c - dep, 0.0, h)     # its foot level with the other's, a depth apart
	shaft_down = _shaft(q.bottom, c, dep, h)


func _shaft(c: Vector3, y0: float, y1: float, h: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x, 0, c.z)
	add_child(n)
	var st := Shapes.begin()
	var t := SHAFT_T
	for s: float in [-1.0, 1.0]:
		shapes.ob(st, Vector3(s * h, (y0 + y1) / 2.0, 0), Vector3(t, y1 - y0, 2.0 * h + t), Vector3.ZERO, STONE)
		shapes.ob(st, Vector3(0, (y0 + y1) / 2.0, s * h), Vector3(2.0 * h - t, y1 - y0, t), Vector3.ZERO, STONE)
	# courses: darker bands every 0.9 m, and the guide rails the platform runs in
	var y := y0 + 0.45
	while y < y1:
		for s: float in [-1.0, 1.0]:
			shapes.ob(st, Vector3(s * (h - t / 2.0 - 0.005), y, 0), Vector3(0.01, 0.06, 2.0 * h - t), Vector3.ZERO, STONE_DARK)
			shapes.ob(st, Vector3(0, y, s * (h - t / 2.0 - 0.005)), Vector3(2.0 * h - t, 0.06, 0.01), Vector3.ZERO, STONE_DARK)
		y += 0.9
	for s: float in [-1.0, 1.0]:
		shapes.ob(st, Vector3(s * (h - t / 2.0 - 0.06), (y0 + y1) / 2.0, 0), Vector3(0.1, y1 - y0, 0.14), Vector3.ZERO, WOOD_DARK)
	shapes.mesh(st, _vc(), n)
	return n


func _build_items() -> void:
	for id: String in q.parts:
		var n := Node3D.new()
		n.position = q.parts[id].at
		add_child(n)
		var st := Shapes.begin()
		match id:
			"cog":
				var g := Node3D.new()
				g.position = Vector3(0, 0.04, 0)
				g.rotation = Vector3(0, 0.4, 0)
				n.add_child(g)
				shapes.gear(st, 0.24, Vector3.UP, Color("#6a6458"), 9)
				shapes.mesh(st, _vc(), g)
				st = null
			"chain":
				# a coil of chain on the floor, the loose end trailing
				for k in 3:
					shapes.ring(st, Vector3(0, 0.03 + 0.05 * k, 0), Vector3.UP, 0.18 - 0.03 * k, 0.24 - 0.03 * k, 0.05, Color(CHAIN).darkened(0.1 * k), 16)
				shapes.tube(st, Vector3(0.22, 0.03, 0), Vector3(0.7, 0.02, 0.25), 0.022, Color(CHAIN), 5)
		if st:
			shapes.mesh(st, _vc(), n)
		items[id] = n
		known[id] = true


func _build_door() -> void:
	var dd: Dictionary = q.get("door", {})
	if dd.is_empty():
		return
	door_mat = shapes.glow_mat("#20323a", SEAM, 0.0)
	var n := Node3D.new()
	n.position = dd.at
	add_child(n)
	var st := Shapes.begin()
	var hh := float(dd.h)
	var hw := float(dd.width) / 2.0
	var x := 0.47
	shapes.ob(st, Vector3(x, hh / 2.0, 0), Vector3(0.02, hh - 0.2, 0.035), Vector3.ZERO, "#ffffff")   # the seam where the leaves meet
	for y: float in [0.45, hh - 0.45]:
		shapes.ob(st, Vector3(x, y, 0), Vector3(0.02, 0.03, 2.0 * hw - 0.3), Vector3.ZERO, "#ffffff")
	shapes.ring(st, Vector3(x, hh * 0.58, 0), Vector3(1, 0, 0), 0.36, 0.41, 0.02, Color.WHITE, 24)   # a broken circle round the meeting
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		shapes.ob(st, Vector3(x, hh * 0.58 + sin(a) * 0.62, cos(a) * 0.62), Vector3(0.02, 0.05, 0.12), Vector3(a, 0, 0), "#ffffff")
	shapes.mesh(st, door_mat, n)


# ------------------------------------------------------------------ each frame
func update(dt: float) -> void:
	if q.is_empty():
		return
	_t += dt
	if lift.riding():
		_spin = move_toward(_spin, 2.2 * (1.0 if lift.going == "down" else -1.0), dt * 3.0)
	else:
		_spin = move_toward(_spin, 0.0, dt * 4.0)
	drum.rotate_z(_spin * dt)
	cog.rotate_z(-_spin * dt * 2.6)
	if door_mat:   # no power: a faint slow breath in the seams
		door_mat.set_shader_parameter("emissive_intensity", 0.12 + 0.1 * (0.5 + 0.5 * sin(_t * 0.7)))
	apply()


## Place it all for the lift's state now.
func apply() -> void:
	var p := lift.at()
	platform.position = p
	var fixed := lift.fixed()
	cog.visible = lift.parts.get("cog", "") == "fitted"
	drum_chain.visible = lift.parts.get("chain", "") == "fitted"
	# the chain from the ring: to the pulley up top; below, to the ceiling at rest, or on up the shaft (cut away)
	var from := p + Vector3(0, RING_Y, 0)
	var to: float
	if lift.frame() == "up":
		to = (q.pulley as Vector3).y
	else:
		to = float(q.ceiling) + (lift.depth() if lift.upper_shaft() else 0.0)
	top_chain.visible = lift.parts.get("chain", "") == "fitted" and to > from.y + 0.05
	top_chain.position = from
	top_chain.scale = Vector3(1, maxf(0.01, to - from.y), 1)
	shaft_down.visible = lift.upper_shaft()
	lantern.visible = fixed or lift.level == "down"
	for id: String in items:
		(items[id] as Node3D).visible = lift.parts[id] == "lying" and bool(known.get(id, true))
