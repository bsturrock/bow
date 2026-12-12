class_name MacheteDress
extends RefCounted

const SMITHY := "smithy"
const BOG := ","
const CAMP := "S"
const IRON := "#2a2b2f"
const WOOD := "#4a3626"
const WOOD_DARK := "#3a2a1c"
const LEATHER := "#3a2418"
const BONE := ["#e6dcc2", "#d8cfb8"]
const ANTLER := ["#b8a47a", "#a8946a", "#cdbb94"]
const SOCKET := "#1c1814"
const RUST := ["#b4531c", "#c8702a", "#8a3a14", "#d08a3a"]
const RUST_STONE := ["#7a4a2a", "#8a5530", "#5a3a26"]
const RUST_REED := ["#9a5a2a", "#7a4a22", "#a8703a"]
const RUST_MUD := ["#6a3a1c", "#7a4420"]
const BOG_TOP := -0.072
const HOOK_Y := 2.78
const PATTERN_TOP := 2.47
const PATTERN_SIZE := 1.6
const PATTERN_LEN := 0.51 * PATTERN_SIZE
const PATTERN_FROM_LIP := 0.12
const PART_HALF := 0.35
const BELLOWS_HALF := Vector2(0.5, 1.025)
const BELLOWS_HINGE := 0.62
const BELLOWS_BOARD := 0.55
const ANVIL_TOP := 0.875
const ANVIL_HALF := Vector2(0.4, 0.2)
const BLADE_SIDE := 0.34
const SKULL_DROP := 0.06

var mb: MapBuilder
var rng := RandomNumberGenerator.new()


static func dress(mb_: MapBuilder) -> void:
	var d: Dictionary = mb_.layout.data.get("machete", {})
	if d.is_empty() or not mb_.quest.has("crafting") or not mb_.quest.has("smithy"):
		return
	var m := MacheteDress.new()
	m.mb = mb_
	m.rng.seed = 211
	var sm: Dictionary = mb_.quest.smithy
	var hang := MapLayout._v2(d.pattern.world)
	var hood: Array = sm.hood
	var hearth: Array = sm.bench
	var hook := Vector3(hang.x, HOOK_Y, hang.y)
	m._bracket(float(hood[2]), hook)
	var lie := Vector3(float(hearth[2]) - PATTERN_FROM_LIP, 0.9, hang.y)
	var seep: Array = MapBuilder._floats(d.iron.seep)
	m._seep(seep)
	var bc := MapLayout._v2(d.bellows.world)
	var bellows := [bc.x - BELLOWS_HALF.x, bc.y - BELLOWS_HALF.y, bc.x + BELLOWS_HALF.x, bc.y + BELLOWS_HALF.y]
	m._bellows(bc, float(hearth[1]))
	var skull := MapLayout._v2(d.antler.world)
	var base := Vector3(skull.x, 1.8 - SKULL_DROP, skull.y)
	m._skull(base)
	var anvil: Vector2 = sm.anvil
	var lay_at: Vector2 = mb_.layout.to_world(String(d.lay.in), MapLayout._v2(d.lay.at))
	var top: float = mb_.quest.crafting.at.y
	mb_.quest.machete = {
		"cord": [hook + Vector3(0, -0.03, 0), Vector3(hang.x, PATTERN_TOP, hang.y)],
		"strike": [hook + Vector3(0, -0.03, 0), Vector3(hang.x, PATTERN_TOP - PATTERN_LEN, hang.y)],
		"hang": Vector3(hang.x, PATTERN_TOP, hang.y),
		"lie": lie,
		"forge": hearth,
		"coals": sm.coals,
		"seep": seep,
		"bellows": bellows,
		"hinge": Vector3(bc.x, BELLOWS_BOARD, bc.y + BELLOWS_HINGE),
		"anvil": [anvil.x - ANVIL_HALF.x, anvil.y - ANVIL_HALF.y, anvil.x + ANVIL_HALF.x, anvil.y + ANVIL_HALF.y],
		"anvil_top": Vector3(anvil.x - BLADE_SIDE, ANVIL_TOP, anvil.y),
		"skull": base,
		"lay": Vector3(lay_at.x, top, lay_at.y),
		"lay_yaw": deg_to_rad(float(d.lay.get("yaw", 0.0))),
	}
	var parts: Dictionary = mb_.quest.crafting.parts
	var seep_c := Vector3((float(seep[0]) + float(seep[2])) / 2.0, 0.0, (float(seep[1]) + float(seep[3])) / 2.0)
	var antler_at := base + Vector3(0.14, 0.22, 0.1)
	for id: String in ["pattern", "iron", "blade", "antler"]:
		var at: Vector3 = { "pattern": lie, "iron": seep_c, "blade": mb_.quest.machete.anvil_top, "antler": antler_at }[id]
		var rect := seep if id == "iron" else [at.x - PART_HALF, at.z - PART_HALF, at.x + PART_HALF, at.z + PART_HALF]
		parts[id] = { "name": String(d[id].name), "at": at, "rect": rect, "drawn_by": "machete" }


static func bone(a: Vector3, b: Vector3, r: float) -> Array:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return [(a + b) / 2.0, Vector3(r * 2.0, a.distance_to(b), r * 2.0), Basis(x, y, x.cross(y)).get_euler()]


static func antler_root(base: Vector3, side: float) -> Vector3:
	return base + Vector3(side * 0.06, 0.05, 0.08)


static func antler_bones(base: Vector3, side: float) -> Array:
	var p0 := antler_root(base, side)
	var p1 := p0 + Vector3(side * 0.12, 0.16, 0.02)
	var p2 := p1 + Vector3(side * 0.05, 0.18, -0.01)
	var p3 := p2 + Vector3(side * -0.03, 0.14, 0.0)
	return [
		bone(p0, p1, 0.022), bone(p1, p2, 0.019), bone(p2, p3, 0.015),
		bone(p0 + Vector3(side * 0.03, 0.04, 0.0), p0 + Vector3(side * 0.05, 0.08, 0.13), 0.012),
		bone(p1, p1 + Vector3(side * -0.05, 0.1, 0.07), 0.011),
		bone(p2, p2 + Vector3(side * 0.07, 0.1, 0.02), 0.01),
		bone(p2, p2 + Vector3(side * -0.06, 0.12, 0.03), 0.01),
	]


func _ob(g: String, at: Vector3, size: Vector3, rot: Vector3, col: String) -> void:
	mb.obox(g, at, size, rot, col)


func _bracket(face: float, hook: Vector3) -> void:
	var from := face - 0.05
	_ob(SMITHY, Vector3((from + hook.x + 0.02) / 2.0, hook.y, hook.z), Vector3(hook.x + 0.02 - from, 0.03, 0.03), Vector3.ZERO, IRON)
	_ob(SMITHY, Vector3(hook.x + 0.005, hook.y - 0.035, hook.z), Vector3(0.018, 0.05, 0.018), Vector3(0, 0, 0.2), IRON)


func _seep(r: Array) -> void:
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	for k in 8:
		mb.round_piece("pad", BOG, rng.randf_range(x0 + 0.15, x1 - 0.15), rng.randf_range(z0 + 0.15, z1 - 0.1), rng.randf_range(0.14, 0.32), 0.012,
			RUST[k % RUST.size()])
		mb.pieces[-1].y0 = BOG_TOP + 0.001 * k
	for k in 6:
		var x := lerpf(x0, x1, (k + 0.5) / 6.0) + rng.randf_range(-0.1, 0.1)
		var s := rng.randf_range(0.12, 0.22)
		_ob(BOG, Vector3(x, 0.02, z1 + rng.randf_range(0.0, 0.25)), Vector3(s, s * 0.55, s * 0.8), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0.0),
			RUST_STONE[k % RUST_STONE.size()])
	for k in 12:
		var at := Vector3(rng.randf_range(x0 - 0.3, x1 + 0.3), 0.0, rng.randf_range(z0 - 0.45, z0 + 0.25))
		var h := rng.randf_range(0.7, 1.3)
		var lean := Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18))
		_ob(BOG, at + Vector3(0, BOG_TOP + h / 2.0, 0), Vector3(0.022, h, 0.022), lean, RUST_REED[k % RUST_REED.size()])
	for k in 3:
		_ob(BOG, Vector3(lerpf(x0, x1, (k + 0.5) / 3.0), 0.022, z1 + 0.35), Vector3(rng.randf_range(0.5, 0.8), 0.01, rng.randf_range(0.35, 0.55)),
			Vector3(0, rng.randf_range(-0.4, 0.4), 0), RUST_MUD[k % RUST_MUD.size()])


func _bellows(c: Vector2, hearth_face: float) -> void:
	for leg: Vector2 in [Vector2(-0.25, -0.7), Vector2(0.25, -0.7), Vector2(-0.15, 0.35), Vector2(0.15, 0.35)]:
		_ob(SMITHY, Vector3(c.x + leg.x, 0.25, c.y + leg.y), Vector3(0.06, 0.5, 0.06), Vector3.ZERO, WOOD_DARK)
	_ob(SMITHY, Vector3(c.x, BELLOWS_BOARD - 0.025, c.y - 0.25), Vector3(0.6, 0.05, 1.1), Vector3.ZERO, WOOD)
	_ob(SMITHY, Vector3(c.x, BELLOWS_BOARD - 0.03, c.y + 0.45), Vector3(0.34, 0.04, 0.4), Vector3.ZERO, WOOD)
	var nozzle_from := c.y + 0.6
	var nozzle_to := hearth_face + 0.1
	_ob(SMITHY, Vector3(c.x, BELLOWS_BOARD + 0.04, (nozzle_from + nozzle_to) / 2.0), Vector3(0.07, 0.07, nozzle_to - nozzle_from),
		Vector3.ZERO, IRON)
	mb.box([c.x - BELLOWS_HALF.x, c.y - BELLOWS_HALF.y, c.x + BELLOWS_HALF.x, c.y + BELLOWS_HALF.y], 0.9, "prop", { "surface": "wood" })


func _skull(base: Vector3) -> void:
	_ob(CAMP, base + Vector3(0, 0.0, 0.07), Vector3(0.15, 0.13, 0.14), Vector3.ZERO, BONE[0])
	_ob(CAMP, base + Vector3(0, -0.15, 0.1), Vector3(0.085, 0.2, 0.08), Vector3(-0.15, 0, 0), BONE[1])
	for s: float in [-1.0, 1.0]:
		_ob(CAMP, base + Vector3(s * 0.04, -0.02, 0.141), Vector3(0.035, 0.03, 0.012), Vector3.ZERO, SOCKET)
	_ob(CAMP, base + Vector3(0, -0.21, 0.14), Vector3(0.03, 0.05, 0.012), Vector3(-0.15, 0, 0), SOCKET)
	_ob(CAMP, base + Vector3(0, 0.03, 0.145), Vector3(0.02, 0.02, 0.012), Vector3.ZERO, IRON)
	for b: Array in antler_bones(base, -1.0):
		_ob(CAMP, b[0], b[1], b[2], ANTLER[0])
	var root := antler_root(base, 1.0)
	var stub := bone(root, root + Vector3(0.025, 0.035, 0.005), 0.024)
	_ob(CAMP, stub[0], stub[1], stub[2], ANTLER[1])
