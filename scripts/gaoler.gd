class_name Gaoler
extends RefCounted
## The gaoler (user, 2026-12-03): the man who kept the penitents' cells under the chapel ("Do not open the cells
## after dark": his register, in the lift house). He pulled the cog out of the lift's winch so nobody went down
## to them, and he still has it. Turned, he walks only when he's called: the round after his hand bell's rung
## in the lift house (HandBell, Horde.gaoler_called), rising
## on his old beat round the lift house, the chapel and the graveyard (the map's `lift.gaoler`), every one of
## them till the cog's been taken off him (Lift.held). Killed, it drops where he falls (Lift.drop).
##
## Picked out of a crowd by ear and by eye: the ring of keys on his belt jangles as he walks (Game, JANGLE_*),
## and a lit lantern hangs at his hip (the one moving light in the night round); a dark hood, a leather jerkin.
## He doesn't hunt (user, 2026-12-04): he walks his beat (Zombie.patrol: the lift house, through the chapel,
## round the graveyard), never swings, isn't counted in the wave, and at its end, still up, sinks away (keeping
## the cog) till a round he walks again. Finding him is the work, not killing him.

const LIGHT := Color("#ffb860")
const LEATHER := "#3b2a1c"
const HOOD := "#1f1d1b"
const IRON := "#3a3936"
const BRASS := "#8a7444"
## His keys as he walks (user, 2026-12-04: "sporadic key jingling as well not constant"): a shake now and then,
## the gaps long and uneven, and sometimes a second hard on the first.
const JANGLE_EVERY := [2.5, 7.5]     # s between shakes
const JANGLE_AGAIN := 0.3            # the chance of another right after one (0.25 - 0.6 s)


static func dress(z: Zombie) -> void:
	var shapes := Shapes.new()
	var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
	var head := z.mesh_of("head")
	var torso := z.mesh_of("torso")
	if head:
		var h: Vector3 = z.half[z.parts.find("head")]
		var st := Shapes.begin()
		# a hood: over the crown and down the back and sides, the face left open
		shapes.ob(st, Vector3(0, h.y * 0.35, -h.z * 0.15), h * 2.0 * Vector3(1.25, 0.85, 1.1), Vector3.ZERO, HOOD)
		shapes.ob(st, Vector3(0, -h.y * 0.45, -h.z * 0.95), h * 2.0 * Vector3(1.2, 0.7, 0.22), Vector3(0.2, 0, 0), HOOD)
		for s: float in [-1.0, 1.0]:
			shapes.ob(st, Vector3(s * h.x * 1.1, -h.y * 0.1, h.z * 0.1), Vector3(0.03, h.y * 1.7, h.z * 1.9), Vector3.ZERO, HOOD)
		_hang(shapes, st, mat, head, "Gaoler_hood")
	if torso:
		var h: Vector3 = z.half[z.parts.find("torso")]
		var st := Shapes.begin()
		# the jerkin, laced up the front, and a broad belt
		shapes.ob(st, Vector3(0, -h.y * 0.05, 0), h * 2.0 * Vector3(1.12, 0.98, 1.16), Vector3.ZERO, LEATHER)
		for k in 4:
			shapes.ob(st, Vector3(0, h.y * (0.6 - 0.35 * k), h.z * 1.17), Vector3(h.x * 0.5, 0.012, 0.012), Vector3(0, 0, 0.5 * (1 - 2 * (k % 2))), "#1a120c")
		shapes.ob(st, Vector3(0, -h.y * 0.85, 0), h * 2.0 * Vector3(1.18, 0.12, 1.22), Vector3.ZERO, "#21170f")
		shapes.ob(st, Vector3(0, -h.y * 0.85, h.z * 1.23), Vector3(0.08, 0.07, 0.02), Vector3.ZERO, BRASS)
		# the ring of keys at his right hip: a hoop, five keys hanging off it at odd angles
		var kr := Vector3(h.x * 1.05, -h.y * 1.0, h.z * 0.4)
		shapes.ring(st, kr, Vector3.RIGHT, 0.055, 0.07, 0.012, Color(IRON), 14)
		for k in 5:
			var a := -0.9 + 0.45 * k
			var tip := kr + Vector3(0.02, -0.07 - 0.1 * cos(a), 0.1 * sin(a))
			shapes.tube(st, kr + Vector3(0.02, -0.06, 0.06 * sin(a)), tip, 0.008, Color(IRON).lightened(0.1 * (k % 2)), 5)
			shapes.ob(st, tip, Vector3(0.012, 0.03, 0.022), Vector3(a, 0, 0), IRON)
		_hang(shapes, st, mat, torso, "Gaoler_jerkin")
		# a hooded lantern on a hook at his left hip, lit
		var lan := Node3D.new()
		lan.name = "Gaoler_lantern"
		lan.position = Vector3(-h.x * 1.2, -h.y * 1.15, h.z * 0.3)
		lan.scale = Vector3.ONE * 1.7   # (read at the game's distance, not up close)
		torso.add_child(lan)
		var ls := Shapes.begin()
		shapes.ob(ls, Vector3(0, 0.06, 0), Vector3(0.12, 0.02, 0.12), Vector3.ZERO, IRON)
		shapes.ob(ls, Vector3(0, 0.1, 0), Vector3(0.08, 0.05, 0.08), Vector3.ZERO, IRON)
		shapes.ob(ls, Vector3(0, -0.12, 0), Vector3(0.13, 0.02, 0.13), Vector3.ZERO, IRON)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			shapes.ob(ls, Vector3(c.x * 0.055, -0.03, c.y * 0.055), Vector3(0.015, 0.17, 0.015), Vector3.ZERO, IRON)
		shapes.tube(ls, Vector3(0, 0.12, 0), Vector3(0, 0.2, 0), 0.01, Color(IRON), 5)
		var lm := shapes.mesh(ls, mat, lan)
		lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gs := Shapes.begin()
		shapes.ob(gs, Vector3(0, -0.03, 0), Vector3(0.1, 0.15, 0.1), Vector3.ZERO, "#ffffff")
		var gm := shapes.mesh(gs, shapes.glow_mat("#6a4a20", "#ffb860", 2.2), lan)
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.name = "Gaoler_light"
		light.light_color = LIGHT
		light.light_energy = 2.4
		light.omni_range = 7.5
		light.omni_attenuation = 1.6
		light.position = Vector3(0, -0.03, 0)
		lan.add_child(light)


static func _hang(shapes: Shapes, st: SurfaceTool, mat: Material, on: Node3D, name_: String) -> void:
	var node := Node3D.new()
	node.name = name_
	on.add_child(node)
	var mi := shapes.mesh(st, mat, node)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
