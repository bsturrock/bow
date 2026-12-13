class_name SmithyDress
extends RefCounted

const ID := "smithy"
const TOP := 0.9
const IRON := "#2a2b2f"
const IRON_BAR := "#3a3b40"
const IRON_ANVIL := "#45464c"
const STEEL := "#8a8c92"
const WOOD := "#5a4030"
const WOOD_DARK := "#3a2a1c"
const HANDLE := "#7a5a3a"
const PLANKS := ["#6b5236", "#745a3c", "#634a30"]
const STAVE := "#b8955e"
const SHAFT := "#c8a878"
const FLETCHING := "#8a2a2a"
const MORTAR := "#453a33"
const STONE := ["#6a5a50", "#75655a", "#5f5047", "#706056"]
const SOOTED := ["#3a322d", "#332b27", "#413832"]
const HOOD := ["#5a4e46", "#51463e", "#62564d"]
const HOOD_CORE := "#352d28"
const STACK := "#463e38"
const STACK_CAP := "#574d45"
const DARK := "#120f0d"
const ASH := ["#7c766e", "#68625b", "#8a847b"]
const COAL_BED := "#2a2420"
const COAL := ["#1d1b1c", "#28262a", "#151415"]
const TUB := "#4a3826"
const TUB_WATER := "#16201f"

const STONE_SET := 0.05
const STONE_FACE := 0.015
const JOINT := 0.018
const PIT_HALF := 0.3
const PIT_SPRING := 0.22
const PIT_BACK := 0.6
const ARCH_STONES := 7
const ARCH_THICK := 0.16
const BREAST_DEEP := 0.15
const BREAST_IN := 0.2
const HOOD_FROM := 1.85
const HOOD_COURSES := [[1.15, 1.05], [1.03, 0.95], [0.91, 0.86], [0.81, 0.78], [0.73, 0.71]]
const ROOF_STACK_TOP := 5.35
const BELLOWS_GAP := 0.1
const BELLOWS_SIZE := Vector2(2.05, 1.0)
const BELLOWS_HINGE := 0.4
const BELLOWS_BOARD := 0.55
const BELLOWS_YAW := -PI / 2.0

var mb: MapBuilder
var rng := RandomNumberGenerator.new()
var room: Array
var wall_h: float
var north := {}
var west := {}


static func dress(mb_: MapBuilder, d: Dictionary) -> Dictionary:
	var s := SmithyDress.new()
	s.mb = mb_
	s.rng.seed = 173
	s.room = MapBuilder._floats(d.rect)
	s.wall_h = float(d.wall_h)
	s.north = { "occ": ID, "line": [2.0, s.room[1]] }
	s.west = { "occ": ID, "line": [1.0, s.room[0]] }
	var bench := MapBuilder._floats(d.bench)
	var hearth := MapBuilder._floats(d.forge)
	s._bench(bench)
	s._tool_board(bench)
	s._tub(Vector2(hearth[0] - 0.6, hearth[1] + 0.58))
	s._coal_crib([s.room[0] + 0.24, s.room[1] + 0.24, s.room[0] + 1.45, s.room[1] + 1.15])
	var out := Vector2(1, 0)
	return {
		"anvil": s._anvil(),
		"bench": bench,
		"bench_out": out,
		"bench_front": Vector2(bench[2], (bench[1] + bench[3]) / 2.0) + out * 0.6,
		"forge": s._forge(hearth),
	}


func _ob(at: Vector3, size: Vector3, rot: Vector3, col: String, extra := {}) -> void:
	mb.obox(ID, at, size, rot, col, extra)


func _pick(tones: Array) -> String:
	return tones[rng.randi() % tones.size()]


func _anvil() -> Vector2:
	var at := Vector2(lerpf(room[0], room[2], 0.55), (room[1] + room[3]) / 2.0)
	mb.circle(at.x, at.y, 0.55, TOP, "prop", { "surface": "metal" })
	mb.round_piece("stump", ID, at.x, at.y, 0.34, 0.5, WOOD)
	_ob(Vector3(at.x, 0.56, at.y), Vector3(0.36, 0.12, 0.24), Vector3.ZERO, IRON_ANVIL)
	_ob(Vector3(at.x, 0.75, at.y), Vector3(0.8, 0.26, 0.32), Vector3.ZERO, IRON_ANVIL)
	_ob(Vector3(at.x + 0.52, 0.8, at.y), Vector3(0.32, 0.12, 0.15), Vector3.ZERO, IRON_ANVIL)
	_hammer(Vector3(at.x - 0.1, TOP, at.y + 0.04), 0.5)
	return at


func _hammer(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	_ob(at, Vector3(0.42, 0.04, 0.04), Vector3(0, yaw, 0), PLANKS[0])
	_ob(at + turn * Vector3(0.21, 0.02, 0.0), Vector3(0.09, 0.08, 0.17), Vector3(0, yaw, 0), IRON)


func _bench(r: Array) -> void:
	mb.box(r, TOP, "prop", { "surface": "wood" })
	var wide: float = (r[2] - r[0]) / PLANKS.size()
	for k in PLANKS.size():
		mb.piece("bench", ID, [r[0] + wide * k + 0.006, r[1], r[0] + wide * (k + 1) - 0.006, r[3]], 0.1, PLANKS[k], TOP - 0.1)
	mb.piece("bench", ID, [r[0] + 0.05, r[1] + 0.1, r[2] - 0.05, r[3] - 0.1], 0.14, WOOD_DARK, TOP - 0.24)
	for z: float in [r[1] + 0.2, (r[1] + r[3]) / 2.0, r[3] - 0.2]:
		for x: float in [r[0] + 0.11, r[2] - 0.11]:
			mb.piece("bench", ID, [x - 0.07, z - 0.07, x + 0.07, z + 0.07], TOP - 0.24, WOOD)
	for k in 3:
		var x := lerpf(r[0] + 0.06, r[2] - 0.06, (k + 0.5) / 3.0)
		mb.piece("bench", ID, [x - 0.13, r[1] + 0.14, x + 0.13, r[3] - 0.14], 0.045, PLANKS[2 - k], 0.2)
	_under_the_bench(r, 0.245)
	_vise(Vector3(r[2], TOP, r[3] - 0.36))
	for k in 4:
		_ob(Vector3(r[0] + 0.52, TOP + 0.025, r[1] + 0.2 + k * 0.14), Vector3(0.62, 0.05, 0.07), Vector3(0, 0.09 * (k - 1.5), 0), IRON_BAR)
	_hammer(Vector3(r[0] + 0.62, TOP + 0.02, r[1] + 1.0), -0.5)
	_ob(Vector3(r[0] + 0.72, TOP + 0.01, r[1] + 1.95), Vector3(0.3, 0.02, 0.035), Vector3(0, 0.35, 0), STEEL)
	_ob(Vector3(r[0] + 0.54, TOP + 0.018, r[1] + 2.016), Vector3(0.12, 0.036, 0.045), Vector3(0, 0.35, 0), HANDLE)
	_bow_stave(Vector3(r[0] + 0.2, TOP + 0.02, r[1] + 1.6))
	for k in 5:
		var at := Vector3(r[0] + 0.4 + k * 0.045, TOP + 0.011, r[1] + 1.5 + 0.03 * (k % 3))
		var yaw := rng.randf_range(-0.05, 0.05)
		_ob(at, Vector3(0.02, 0.02, 0.74), Vector3(0, yaw, 0), SHAFT)
		if k % 2 == 0:
			_ob(at + Basis(Vector3.UP, yaw) * Vector3(0, 0.006, -0.3), Vector3(0.032, 0.03, 0.12), Vector3(0, yaw, 0), FLETCHING)
	for k in 7:
		_ob(Vector3(r[0] + rng.randf_range(0.3, 0.85), TOP + 0.004, r[1] + rng.randf_range(2.1, 2.5)), Vector3(0.06, 0.007, 0.022),
			Vector3(0, rng.randf() * TAU, 0), SHAFT)


func _under_the_bench(r: Array, y: float) -> void:
	_ob(Vector3(r[0] + 0.55, y + 0.11, r[1] + 0.62), Vector3(0.5, 0.22, 0.42), Vector3(0, 0.06, 0), PLANKS[1])
	for k in 4:
		_ob(Vector3(r[0] + 0.42 + k * 0.09, y + 0.25, r[1] + 0.6), Vector3(0.05, 0.05, 0.3), Vector3(0.12 * (k - 1.5), 0.3 * k, 0), IRON_BAR)
	for k in 4:
		_ob(Vector3(r[0] + 0.45 + 0.1 * (k % 3), y + 0.03 + 0.055 * floorf(k / 3.0), r[1] + 2.05), Vector3(0.05, 0.05, 1.0),
			Vector3(0, 0.03 * (k - 1), 0), STAVE)


func _vise(edge: Vector3) -> void:
	_ob(edge + Vector3(0.045, -0.4, 0), Vector3(0.06, 1.0, 0.08), Vector3.ZERO, IRON)
	_ob(edge + Vector3(0.03, 0.09, 0), Vector3(0.08, 0.16, 0.2), Vector3.ZERO, IRON_ANVIL)
	_ob(edge + Vector3(0.15, 0.08, 0), Vector3(0.07, 0.17, 0.2), Vector3.ZERO, IRON_ANVIL)
	_ob(edge + Vector3(0.14, -0.14, 0), Vector3(0.06, 0.34, 0.07), Vector3(0, 0, 0.15), IRON)
	_ob(edge + Vector3(0.19, -0.03, 0), Vector3(0.22, 0.05, 0.05), Vector3.ZERO, STEEL)
	_ob(edge + Vector3(0.29, -0.03, 0), Vector3(0.028, 0.028, 0.32), Vector3(0.5, 0, 0), STEEL)


func _bow_stave(mid: Vector3) -> void:
	_ob(mid, Vector3(0.05, 0.04, 0.4), Vector3.ZERO, STAVE)
	for s: float in [-1.0, 1.0]:
		_ob(mid + Vector3(0.018, 0, s * 0.42), Vector3(0.04, 0.034, 0.46), Vector3(0, s * 0.09, 0), STAVE)
		_ob(mid + Vector3(0.062, 0, s * 0.78), Vector3(0.028, 0.028, 0.3), Vector3(0, s * 0.17, 0), STAVE)


func _tool_board(r: Array) -> void:
	var wall: float = r[0]
	var mid: float = (r[1] + r[3]) / 2.0
	for k in 3:
		_ob(Vector3(wall + 0.02, 1.42 + k * 0.31, mid), Vector3(0.04, 0.3, 2.3), Vector3.ZERO, [WOOD, "#533a2b", "#624634"][k], west)
	var hang := func(u: float, y: float, along: float, tall: float, roll: float, col: String, deep := 0.025) -> void:
		_ob(Vector3(wall + 0.05 + deep / 2.0, y, mid + u), Vector3(deep, tall, along), Vector3(roll, 0, 0), col, west)
	for u: float in [-0.92, -0.62]:
		for s: float in [-1.0, 1.0]:
			hang.call(u + s * 0.015, 1.62, 0.028, 0.62, s * 0.11, STEEL, 0.025 + 0.006 * s)
			hang.call(u - s * 0.045, 1.98, 0.028, 0.14, -s * 0.2, STEEL, 0.025 + 0.006 * s)
		hang.call(u, 1.88, 0.05, 0.05, 0.0, IRON, 0.045)
	for k in 2:
		var u := -0.24 + k * 0.3
		hang.call(u, 1.62 - 0.03 * k, 0.035, 0.46 - 0.06 * k, 0.0, HANDLE)
		hang.call(u, 1.87, 0.2 - 0.05 * k, 0.09, 0.0, IRON, 0.07)
	hang.call(0.72, 1.78, 0.62, 0.15, 0.1, STEEL, 0.012)
	hang.call(0.36, 1.75, 0.13, 0.2, 0.1, HANDLE, 0.035)
	for k in 7:
		var a := lerpf(-0.7, PI + 0.7, k / 6.0)
		hang.call(0.74 + cos(a) * 0.085, 1.46 + sin(a) * 0.085, 0.034, 0.07, -a, IRON_ANVIL)


func _tub(at: Vector2) -> void:
	mb.circle(at.x, at.y, 0.4, 0.62, "prop", { "surface": "wood" })
	mb.round_piece("barrel", ID, at.x, at.y, 0.38, 0.6, TUB)
	for y: float in [0.1, 0.44]:
		mb.round_piece("hoop", ID, at.x, at.y, 0.39, 0.05, IRON_ANVIL)
		mb.pieces[-1].y0 = y
	mb.round_piece("barrel", ID, at.x, at.y, 0.33, 0.015, TUB_WATER)
	mb.pieces[-1].y0 = 0.6
	_ob(Vector3(at.x + 0.12, 0.75, at.y - 0.06), Vector3(0.035, 0.75, 0.035), Vector3(0.2, 0, -0.35), IRON_BAR)


func _coal_crib(r: Array) -> void:
	mb.box(r, 0.5, "prop", { "surface": "wood" })
	for corner: Vector2 in [Vector2(r[0] + 0.05, r[1] + 0.05), Vector2(r[2] - 0.05, r[1] + 0.05), Vector2(r[0] + 0.05, r[3] - 0.05), Vector2(r[2] - 0.05, r[3] - 0.05)]:
		mb.piece("crib", ID, [corner.x - 0.05, corner.y - 0.05, corner.x + 0.05, corner.y + 0.05], 0.5, WOOD_DARK)
	for k in 2:
		var y := 0.03 + k * 0.21
		var tone: String = PLANKS[2 - k]
		for z: float in [r[1] + 0.05, r[3] - 0.05]:
			mb.piece("crib", ID, [r[0] + 0.1, z - 0.025, r[2] - 0.1, z + 0.025], 0.19, tone, y)
		for x: float in [r[0] + 0.05, r[2] - 0.05]:
			mb.piece("crib", ID, [x - 0.025, r[1] + 0.1, x + 0.025, r[3] - 0.1], 0.19, tone, y)
	mb.piece("crib", ID, [r[0] + 0.08, r[1] + 0.08, r[2] - 0.08, r[3] - 0.08], 0.28, COAL[2])
	for k in 34:
		var u := rng.randf_range(-1.0, 1.0)
		var v := rng.randf_range(-1.0, 1.0)
		var size := rng.randf_range(0.11, 0.2)
		var heap := 0.2 * (1.0 - maxf(absf(u), absf(v)))
		_ob(Vector3(lerpf(r[0], r[2], 0.5 + u * 0.38), 0.3 + heap, lerpf(r[1], r[3], 0.5 + v * 0.35)), Vector3(size, size * 0.75, size * 0.9),
			Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)), COAL[k % COAL.size()])


func _forge(r: Array) -> Dictionary:
	var coals := [r[0] + 0.3, r[1] + 0.28, r[2] - 0.3, r[3] - 0.25]
	_hearth(r)
	_fire_bed(coals)
	_breast(r)
	var hood_face := _hood(r)
	_chimney(r)
	var bellows := [r[2] + BELLOWS_GAP, r[1] + 0.08, r[2] + BELLOWS_GAP + BELLOWS_SIZE.x, r[1] + 0.08 + BELLOWS_SIZE.y]
	var hinge := Vector3(bellows[0] + BELLOWS_HINGE, BELLOWS_BOARD, (bellows[1] + bellows[3]) / 2.0)
	_bellows(bellows, hinge, r[2])
	return { "rect": r, "coals": coals, "hood_face": hood_face, "bellows": bellows, "hinge": hinge, "bellows_yaw": BELLOWS_YAW }


func _hearth(r: Array) -> void:
	mb.box(r, TOP, "stone")
	var mid: float = (r[0] + r[2]) / 2.0
	var under := TOP - 0.09
	var face: float = r[3] - STONE_SET
	var crown := PIT_SPRING + PIT_HALF
	var core := [r[0] + STONE_SET, r[1], r[2] - STONE_SET, face]
	mb.piece("forge", ID, [core[0], core[1], mid - PIT_HALF, face], under, MORTAR)
	mb.piece("forge", ID, [mid + PIT_HALF, core[1], core[2], face], under, MORTAR)
	mb.piece("forge", ID, [mid - PIT_HALF, core[1], mid + PIT_HALF, face], under - crown, MORTAR, crown)
	mb.piece("forge", ID, [mid - PIT_HALF, core[1], mid + PIT_HALF, face - PIT_BACK], crown, DARK)
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(mid + s * (PIT_HALF - 0.005), crown / 2.0, face - PIT_BACK / 2.0 - 0.02), Vector3(0.012, crown, PIT_BACK - 0.04), Vector3.ZERO, DARK)
	_ob(Vector3(mid, 0.035, face - PIT_BACK / 2.0), Vector3(PIT_HALF * 2.0 - 0.03, 0.012, PIT_BACK), Vector3.ZERO, "#2a2623")
	for k in 6:
		var size := rng.randf_range(0.12, 0.24)
		_ob(Vector3(mid + rng.randf_range(-0.16, 0.16), 0.05, face - rng.randf_range(-0.03, 0.35)), Vector3(size, size * 0.35, size * 0.8),
			Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)), ASH[k % ASH.size()])
	var arch := PIT_HALF + ARCH_THICK
	var rows := 3
	var tall := under / rows
	for k in rows:
		var clear := arch if k * tall < PIT_SPRING + arch * 0.6 else 0.0
		if clear > 0.0:
			_stones(Vector3(r[0], k * tall, r[3]), Vector3(1, 0, 0), Vector3(0, 0, 1), mid - clear - r[0], tall, k, STONE)
			_stones(Vector3(mid + clear, k * tall, r[3]), Vector3(1, 0, 0), Vector3(0, 0, 1), r[2] - mid - clear, tall, k + 1, STONE)
		else:
			_stones(Vector3(r[0], k * tall, r[3]), Vector3(1, 0, 0), Vector3(0, 0, 1), r[2] - r[0], tall, k, STONE)
		_stones(Vector3(r[2], k * tall, r[1]), Vector3(0, 0, 1), Vector3(1, 0, 0), r[3] - r[1] - STONE_SET - 0.02, tall, k, STONE)
	for k in ARCH_STONES:
		var a := PI * (k + 0.5) / ARCH_STONES
		var ray := Vector3(cos(a), sin(a), 0) * (PIT_HALF + ARCH_THICK / 2.0)
		_ob(Vector3(mid, PIT_SPRING, r[3] - 0.02) + ray, Vector3(PI * arch / ARCH_STONES - 0.02, ARCH_THICK, 0.08), Vector3(0, 0, a - PI / 2.0),
			STONE[(k * 2 + 1) % STONE.size()])
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(mid + s * (PIT_HALF + ARCH_THICK / 2.0), PIT_SPRING / 2.0, r[3] - 0.021), Vector3(ARCH_THICK, PIT_SPRING - 0.012, 0.08), Vector3.ZERO, STONE[1])
	mb.piece("forge", ID, r, TOP - under, STONE[0], under)
	_ob(Vector3(mid, TOP - 0.045, r[3] + 0.006), Vector3(r[2] - r[0] + 0.03, 0.062, 0.02), Vector3.ZERO, IRON)
	for s: float in [-1.0, 1.0]:
		_ob(Vector3(mid + s * ((r[2] - r[0]) / 2.0 + 0.006), TOP - 0.045, r[3] - 0.15), Vector3(0.02, 0.062, 0.3), Vector3.ZERO, IRON)


func _stones(from: Vector3, along: Vector3, out: Vector3, length: float, tall: float, course: int, tones: Array, extra := {}) -> void:
	var n := maxi(1, roundi(length / 0.42))
	var cuts := [0.0]
	for k in range(1, n):
		cuts.append(length * (k + (0.22 if course % 2 == 1 else -0.12)) / n)
	cuts.append(length)
	for k in n:
		var wide: float = cuts[k + 1] - cuts[k] - JOINT
		var proud := STONE_FACE + rng.randf_range(0.0, 0.016)
		var at: Vector3 = from + along * (cuts[k] + cuts[k + 1]) / 2.0 + Vector3(0, tall / 2.0, 0) - out * (proud + 0.04)
		_ob(at, along * wide + Vector3(0, tall - JOINT, 0) + out * 0.08, Vector3.ZERO, _pick(tones), extra)


func _fire_bed(c: Array) -> void:
	mb.piece("coals", ID, c, 0.04, COAL_BED, TOP)
	var curb := func(r: Array, k: int) -> void:
		mb.piece("forge", ID, r, 0.09 + 0.012 * (k % 2), STONE[(k * 3 + 2) % STONE.size()], TOP)
	var deep: float = c[3] - c[1]
	for k in 2:
		var z0: float = c[1] + deep * k / 2.0
		for x: float in [c[0] - 0.14, c[2]]:
			curb.call([x, z0 + 0.006, x + 0.14, z0 + deep / 2.0 - 0.006], k)
	for k in 5:
		var wide: float = (c[2] - c[0] + 0.28) / 5.0
		var x0: float = c[0] - 0.14 + wide * k
		curb.call([x0 + 0.006, c[1] - 0.13, x0 + wide - 0.006, c[1] - 0.005], k)


func _breast(r: Array) -> void:
	var x0: float = r[0] + BREAST_IN
	var x1: float = r[2] - BREAST_IN
	var face: float = r[1] + BREAST_DEEP
	mb.box([x0, r[1], x1, face], wall_h, "stone")
	_block([x0 + 0.02, r[1], x1 - 0.02, face - STONE_SET], TOP, HOOD_FROM, SOOTED[1])
	var tall := (HOOD_FROM - TOP) / 4.0
	for k in 4:
		_stones(Vector3(x0, TOP + k * tall, face), Vector3(1, 0, 0), Vector3(0, 0, 1), x1 - x0, tall, k, SOOTED, north)
	for x: float in [x0 + 0.1, x1 - 0.1]:
		_ob(Vector3(x, HOOD_FROM - 0.12, face + 0.2), Vector3(0.16, 0.2, 0.46), Vector3.ZERO, HOOD[0], north)
		_ob(Vector3(x, HOOD_FROM - 0.3, face + 0.11), Vector3(0.15, 0.18, 0.26), Vector3.ZERO, HOOD[1], north)


func _block(r: Array, y0: float, y1: float, col: String) -> void:
	_ob(Vector3((r[0] + r[2]) / 2.0, (y0 + y1) / 2.0, (r[1] + r[3]) / 2.0), Vector3(r[2] - r[0], y1 - y0, r[3] - r[1]), Vector3.ZERO, col, north)


func _hood(r: Array) -> float:
	var mid: float = (r[0] + r[2]) / 2.0
	var tall := (wall_h - HOOD_FROM) / HOOD_COURSES.size()
	for k in HOOD_COURSES.size():
		var half: float = HOOD_COURSES[k][0]
		var face: float = r[1] + float(HOOD_COURSES[k][1])
		var y := HOOD_FROM + k * tall
		_block([mid - half + STONE_SET, r[1], mid + half - STONE_SET, face - STONE_SET], y, y + tall, HOOD_CORE)
		_stones(Vector3(mid - half, y, face), Vector3(1, 0, 0), Vector3(0, 0, 1), half * 2.0, tall, k, HOOD, north)
		_stones(Vector3(mid + half, y, r[1]), Vector3(0, 0, 1), Vector3(1, 0, 0), face - r[1] - STONE_SET - 0.02, tall, k, HOOD, north)
	var foot: Array = HOOD_COURSES[0]
	_block([mid - float(foot[0]) - 0.02, r[1], mid + float(foot[0]) + 0.02, r[1] + float(foot[1]) + 0.02], HOOD_FROM - 0.02, HOOD_FROM + 0.05, IRON)
	_block([mid - 0.36, r[1] + 0.16, mid + 0.36, r[1] + 0.52], wall_h - 0.02, wall_h + 0.01, DARK)
	return r[1] + float(HOOD_COURSES[-1][1]) - STONE_SET


func _chimney(r: Array) -> void:
	var mid: float = (r[0] + r[2]) / 2.0
	var deep: float = HOOD_COURSES[-1][1]
	var z: float = r[1] + deep / 2.0
	var stack := func(half: Vector2, y0: float, y1: float, col: String) -> void:
		mb.piece("roof", ID, [mid - half.x, z - half.y, mid + half.x, z + half.y], y1 - y0, col, y0)
	stack.call(Vector2(0.5, 0.33), wall_h + 0.02, ROOF_STACK_TOP, STACK)
	stack.call(Vector2(0.55, 0.38), ROOF_STACK_TOP - 0.42, ROOF_STACK_TOP - 0.32, STACK_CAP)
	stack.call(Vector2(0.6, 0.43), ROOF_STACK_TOP, ROOF_STACK_TOP + 0.13, STACK_CAP)
	stack.call(Vector2(0.36, 0.2), ROOF_STACK_TOP + 0.13, ROOF_STACK_TOP + 0.15, DARK)


func _bellows(r: Array, hinge: Vector3, hearth_face: float) -> void:
	mb.box(r, TOP, "prop", { "surface": "wood" })
	var turn := Basis(Vector3.UP, BELLOWS_YAW)
	var put := func(at: Vector3, size: Vector3, col: String) -> void:
		_ob(Vector3(hinge.x, 0.0, hinge.z) + turn * at, size, Vector3(0, BELLOWS_YAW, 0), col)
	var deck := BELLOWS_BOARD - 0.05
	for trestle: Array in [[0.3, 0.2], [1.2, 0.36]]:
		var back: float = trestle[0]
		var half: float = trestle[1]
		for s: float in [-1.0, 1.0]:
			put.call(Vector3(s * half, (deck - 0.08) / 2.0, -back), Vector3(0.08, deck - 0.08, 0.08), WOOD_DARK)
		put.call(Vector3(0, deck - 0.04, -back), Vector3(half * 2.0 + 0.16, 0.08, 0.1), WOOD_DARK)
		put.call(Vector3(0, 0.16, -back), Vector3(half * 2.0 - 0.08, 0.06, 0.05), WOOD_DARK)
	put.call(Vector3(0, BELLOWS_BOARD + 0.005, 0.07), Vector3(0.3, 0.15, 0.2), WOOD)
	put.call(Vector3(0, BELLOWS_BOARD + 0.005, 0.13), Vector3(0.32, 0.17, 0.04), IRON)
	var reach := hinge.x - hearth_face
	put.call(Vector3(0, BELLOWS_BOARD, 0.26), Vector3(0.14, 0.12, 0.2), IRON_ANVIL)
	put.call(Vector3(0, BELLOWS_BOARD, (0.34 + reach + 0.07) / 2.0), Vector3(0.09, 0.08, reach + 0.07 - 0.34), IRON_ANVIL)
	put.call(Vector3(0, BELLOWS_BOARD, reach), Vector3(0.26, 0.24, 0.03), IRON)
