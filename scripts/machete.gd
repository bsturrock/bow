class_name Machete
extends Node3D

const REACH := 1.0
const HUNG := "hung"
const FALLING := "falling"
const IN_SEEP := "seep"
const UNMADE := "unmade"
const HOT := "hot"
const COLD := "cold"
const SMELTING := "smelting"
const BLOOM := "bloom"
const SPENT := "spent"
const PARTS := ["pattern", "iron", "blade", "antler"]
const HEAT_UP := 0.4
const HEAT_EBB := 0.12
const CATCH := 0.35
const SMELT_FROM := 0.6
const SMELT_T := 3.0
const COOL_T := 2.5
const FALL_T := 0.45
const STRIKE_R := 0.15
const AIM_R := 0.3
const STROKE_T := 0.9
const STUB := 0.07
const OPEN_REST := 0.12
const OPEN_MIN := 0.04
const OPEN_MAX := 0.3
const COAL_DULL := Color("#3a0e06")
const COAL_RED := Color("#c8320f")
const COAL_WHITE := Color("#fff2d0")
const IRON_HOT := Color("#ff8a2a")
const IRON_COLD := Color("#3a3632")
const ORE := Color("#5a3a22")
const PATTERN_WOOD := "#b89a6a"
const PATTERN_LINE := "#4a3626"
const CORD := "#8a7a5a"
const LEATHER := "#3a2418"
const BOARD := "#6b4c34"
const BATTEN := "#4a3424"
const BELLOWS_PEAR := [Vector2(0.0, 0.13), Vector2(0.14, 0.16), Vector2(0.36, 0.26), Vector2(0.62, 0.36), Vector2(0.88, 0.43),
	Vector2(1.12, 0.44), Vector2(1.32, 0.37), Vector2(1.45, 0.24), Vector2(1.5, 0.1)]
const BELLOWS_MIDDLE := 0.8
const FOLDS := 3
const LYING_FLAT := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
const FACING_THE_CAMERA := Basis(Vector3.UP, -IsoCamera.YAW)

var data := {}
var parts := {}
var defs := {}
var forge := COLD
var heat := 0.0
var melt := 0.0
var cool := 0.0
var pumping := false
var events: Array = []
var sfx: Sfx
var fx: Fx
var knows: Callable = func(_at: Vector3) -> bool: return true
var hood_drawn := true

var _fall_t := 0.0
var _caught := false
var _stroke := 0.0
var _open := OPEN_REST
var _t := 0.0
var shapes := Shapes.new()
var pattern_n: Node3D
var cord_n: Node3D
var coals_n: Node3D
var coal_mat: StandardMaterial3D
var coal_light: OmniLight3D
var bloom_n: Node3D
var bloom_mat: StandardMaterial3D
var blade_n: Node3D
var blade_mat: StandardMaterial3D
var antler_n: Node3D
var hole_n: Node3D
var board_n: Node3D
var leather_n: Node3D


func setup(quest: Dictionary, crafting: Crafting, sfx_: Sfx, look := true) -> Machete:
	data = quest.get("machete", {})
	sfx = sfx_
	if data.is_empty() or crafting == null:
		data = {}
		return self
	parts = crafting.parts
	defs = crafting.data.parts
	parts.pattern = HUNG
	parts.iron = IN_SEEP
	parts.blade = UNMADE
	parts.antler = Items.LYING
	if look:
		_build()
	return self


func hanging() -> bool:
	return not data.is_empty() and parts.pattern == HUNG


func in_the_smithy(pos: Vector3) -> bool:
	return Quests._to_rect(data.smithy, pos) == 0.0


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	if parts.iron == IN_SEEP and Quests._to_rect(data.seep, pos) < REACH:
		if parts.get("shovel", "") == Items.CARRIED:
			return { "prompt": "DIG IN THE RED MUD", "use": dig, "ok": true }
		return { "prompt": "TRY THE RED MUD", "use": mired, "ok": true }
	if not in_the_smithy(pos):
		return {}
	if parts.iron == Items.CARRIED and Quests._to_rect(data.forge, pos) < REACH:
		return { "prompt": "PUT THE BOG IRON IN THE FORGE", "use": put_in, "ok": true }
	if forge == SMELTING and Quests._to_rect(data.bellows, pos) < REACH:
		return { "prompt": "HOLD E   WORK THE BELLOWS", "hold": true }
	if forge == BLOOM and Quests._to_rect(data.anvil, pos) < REACH:
		return { "prompt": "HAMMER THE BLOOM", "use": hammer, "hammer": data.anvil_top, "ok": true }
	return {}


func dig() -> void:
	if parts.iron != IN_SEEP or parts.get("shovel", "") != Items.CARRIED:
		return
	parts.iron = Items.CARRIED
	var at: Vector3 = defs.iron.at
	_sound("stone_prise", at)
	if fx:
		fx.burst(at + Vector3(0, 0.1, 0), 18, { "colors": "dirt", "speed": 2.0, "up": 1.4, "size": [0.03, 0.08], "life": [0.4, 0.9], "grav": 6.0 })
	events.append({ "kind": "dug" })


func mired() -> void:
	_sound("step_mud", defs.iron.at)
	events.append({ "kind": "mired" })


func put_in() -> void:
	if parts.iron != Items.CARRIED:
		return
	parts.iron = "used"
	forge = SMELTING
	melt = 0.0
	_caught = false
	_sound("hit_stone", _coals_at())
	events.append({ "kind": "smelting" })


func hammer() -> void:
	if forge != BLOOM:
		return
	forge = SPENT
	parts.blade = HOT
	cool = 1.0
	var at: Vector3 = data.anvil_top
	_sound("armor_clang", at)
	if fx:
		fx.burst(at + Vector3(0, 0.05, 0), 34, { "colors": "spark", "speed": 5.0, "up": 2.0, "size": [0.015, 0.04], "life": [0.2, 0.6], "grav": 9.0 })
		fx.flash(at + Vector3(0, 0.3, 0), IRON_HOT, 3.0, 0.2, 5.0)
	events.append({ "kind": "hammered" })


func shot(p0: Vector3, p1: Vector3) -> bool:
	if not hanging():
		return false
	var c := Geometry3D.get_closest_points_between_segments(p0, p1, data.strike[0], data.strike[1])
	if (c[0] as Vector3).distance_to(c[1]) > STRIKE_R:
		return false
	parts.pattern = FALLING
	_fall_t = 0.0
	_sound("vine_cut", c[1])
	events.append({ "kind": "cut" })
	return true


func strike_under(o: Vector3, e: Vector3) -> Vector3:
	if not hanging():
		return Vector3.INF
	var c := Geometry3D.get_closest_points_between_segments(o, e, data.strike[0], data.strike[1])
	return c[1] if (c[0] as Vector3).distance_to(c[1]) < AIM_R else Vector3.INF


func give(ids: Array) -> void:
	for id: String in ids:
		if parts.get(id, "") in [Items.CARRIED, "used"]:
			continue
		if id == "blade":
			forge = SPENT
		elif id == "iron" and forge != COLD:
			continue
		parts[id] = Items.CARRIED


func update(dt: float, held: bool) -> void:
	if data.is_empty():
		return
	_t += dt
	_pump(dt, held)
	if parts.pattern == FALLING:
		_fall_t += dt
		if _fall_t >= FALL_T:
			parts.pattern = Items.LYING
			_sound("hit_wood", data.lie)
			if fx:
				fx.burst(data.lie + Vector3(0, 0.05, 0), 12, { "colors": "smoke", "speed": 1.2, "up": 0.6, "size": [0.05, 0.12], "life": [0.5, 1.0] })
	if parts.blade == HOT:
		cool = maxf(0.0, cool - dt / COOL_T)
		if cool <= 0.0:
			parts.blade = Items.LYING
	if pattern_n:
		_show(dt)


func _pump(dt: float, held: bool) -> void:
	pumping = held and forge == SMELTING
	heat = clampf(heat + (HEAT_UP if pumping else -HEAT_EBB) * dt, 0.0, 1.0)
	if pumping:
		_stroke += dt
		if _stroke >= STROKE_T / 2.0:
			_stroke -= STROKE_T / 2.0
			_sound("crank_turn", data.hinge)
	if forge != SMELTING:
		return
	if heat >= CATCH and not _caught:
		_caught = true
		_sound("ignite", _coals_at())
	melt = minf(1.0, melt + dt * clampf((heat - SMELT_FROM) / (1.0 - SMELT_FROM), 0.0, 1.0) / SMELT_T)
	if melt >= 1.0:
		forge = BLOOM
		_sound("candle_light", _coals_at())
		events.append({ "kind": "bloom" })


func _coals_at() -> Vector3:
	var r: Array = data.coals
	return Vector3((float(r[0]) + float(r[2])) / 2.0, 0.95, (float(r[1]) + float(r[3])) / 2.0)


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	m.emission_enabled = true
	m.emission = Color.BLACK
	return m


func _build() -> void:
	_build_pattern()
	_build_forge()
	_build_bellows()
	var vc := Grey.mat("#ffffff", "", true)
	antler_n = Node3D.new()
	add_child(antler_n)
	var st := Shapes.begin()
	for b: Array in MacheteDress.antler_bones(data.skull, 1.0):
		shapes.ob(st, b[0], b[1], b[2], MacheteDress.ANTLER[2])
	shapes.mesh(st, vc, antler_n)
	hole_n = Node3D.new()
	add_child(hole_n)
	var at: Vector3 = defs.iron.at
	st = Shapes.begin()
	shapes.ob(st, Vector3(at.x, MacheteDress.BOG_TOP + 0.012, at.z + 0.25), Vector3(0.5, 0.012, 0.35), Vector3(0, 0.3, 0), "#140c08")
	shapes.ob(st, Vector3(at.x + 0.45, 0.05, at.z + 0.75), Vector3(0.3, 0.1, 0.22), Vector3(0.1, -0.4, 0), "#8a4a1e")
	shapes.ob(st, Vector3(at.x + 0.3, 0.04, at.z + 0.85), Vector3(0.22, 0.07, 0.18), Vector3(0, 0.7, 0.1), "#6a3a1c")
	shapes.mesh(st, vc, hole_n)
	shapes.free_root()


func _build_pattern() -> void:
	var vc := Grey.mat("#ffffff", "", true)
	pattern_n = Node3D.new()
	add_child(pattern_n)
	var st := Shapes.begin()
	var k := MacheteDress.PATTERN_SIZE
	shapes.ob(st, Vector3(0, -0.04, 0) * k, Vector3(0.016, 0.08, 0.035) * k, Vector3.ZERO, PATTERN_WOOD)
	shapes.ob(st, Vector3(0, -0.095, 0) * k, Vector3(0.016, 0.03, 0.075) * k, Vector3.ZERO, PATTERN_WOOD)
	shapes.ob(st, Vector3(0, -0.29, -0.006) * k, Vector3(0.016, 0.36, 0.085) * k, Vector3.ZERO, PATTERN_WOOD)
	shapes.ob(st, Vector3(0, -0.47, 0.012) * k, Vector3(0.016, 0.07, 0.07) * k, Vector3(PI / 4.0, 0, 0), PATTERN_WOOD)
	shapes.ob(st, Vector3(0.0, -0.3, 0.03) * k, Vector3(0.02, 0.36, 0.006) * k, Vector3.ZERO, PATTERN_LINE)
	shapes.ring(st, Vector3(0, -0.025, 0) * k, Vector3(1, 0, 0), 0.006 * k, 0.011 * k, 0.02 * k, Color(PATTERN_LINE), 8)
	shapes.mesh(st, vc, pattern_n)
	cord_n = Node3D.new()
	add_child(cord_n)
	st = Shapes.begin()
	shapes.ob(st, Vector3(0, -0.5, 0), Vector3(0.008, 1.0, 0.008), Vector3.ZERO, CORD)
	shapes.mesh(st, vc, cord_n)
	cord_n.position = data.cord[0]


func _build_forge() -> void:
	var r: Array = data.coals
	coals_n = Node3D.new()
	add_child(coals_n)
	coal_mat = _glow(COAL_DULL)
	var st := Shapes.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := float(r[0]) + 0.08
	while x < float(r[2]) - 0.05:
		var z := float(r[1]) + 0.08
		while z < float(r[3]) - 0.05:
			var s := rng.randf_range(0.05, 0.09)
			shapes.ob(st, Vector3(x + rng.randf_range(-0.03, 0.03), 0.935 + s * 0.2, z + rng.randf_range(-0.03, 0.03)), Vector3(s, s * 0.6, s),
				Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0), "#ffffff")
			z += 0.11
		x += 0.11
	shapes.mesh(st, coal_mat, coals_n)
	coal_light = OmniLight3D.new()
	coal_light.position = _coals_at() + Vector3(0, 0.5, 0)
	coal_light.omni_range = 4.0
	coal_light.light_energy = 0.0
	coal_light.shadow_enabled = false
	coals_n.add_child(coal_light)
	bloom_n = Node3D.new()
	add_child(bloom_n)
	bloom_mat = _glow(ORE)
	st = Shapes.begin()
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		shapes.ob(st, Vector3(cos(a) * 0.05, 0.04 + 0.02 * (k % 2), sin(a) * 0.05), Vector3(0.09, 0.08, 0.1), Vector3(0.3 * k, a, 0.2), "#ffffff")
	shapes.mesh(st, bloom_mat, bloom_n)
	bloom_n.position = _coals_at() + Vector3(0, 0.0, 0.25)
	blade_n = Node3D.new()
	add_child(blade_n)
	blade_mat = _glow(IRON_HOT)
	st = Shapes.begin()
	shapes.ob(st, Vector3(0, 0.0075, 0.03), Vector3(0.055, 0.015, 0.3), Vector3.ZERO, "#ffffff")
	shapes.ob(st, Vector3(0, 0.0075, -0.17), Vector3(0.024, 0.013, 0.11), Vector3.ZERO, "#ffffff")
	shapes.mesh(st, blade_mat, blade_n)
	blade_n.position = data.anvil_top


func _build_bellows() -> void:
	var vc := Grey.mat("#ffffff", "", true)
	var rim := _bellows_rim(1.0)
	var frame := Node3D.new()
	frame.position = data.hinge
	frame.rotation.y = data.bellows_yaw
	add_child(frame)
	var st := Shapes.begin()
	shapes.slab(st, rim, BELLOWS_MIDDLE, -0.05, 0.0, BOARD)
	shapes.mesh(st, vc, frame)
	board_n = Node3D.new()
	frame.add_child(board_n)
	st = Shapes.begin()
	shapes.slab(st, rim, BELLOWS_MIDDLE, 0.0, 0.045, BOARD)
	for back: float in [0.5, 0.95]:
		shapes.ob(st, Vector3(0, 0.06, -back), Vector3(back * 0.6, 0.035, 0.07), Vector3.ZERO, BATTEN)
	shapes.ob(st, Vector3(0, 0.26, -1.42), Vector3(0.05, 0.48, 0.05), Vector3(-0.2, 0, 0), BATTEN)
	shapes.ob(st, Vector3(0, 0.5, -1.47), Vector3(0.3, 0.055, 0.055), Vector3.ZERO, BATTEN)
	shapes.mesh(st, vc, board_n)
	leather_n = Node3D.new()
	frame.add_child(leather_n)
	st = Shapes.begin()
	for k in FOLDS * 2:
		var low := _bellows_rim(0.96 if k % 2 == 1 else 0.86)
		var high := _bellows_rim(0.86 if k % 2 == 1 else 0.96)
		var from := float(k) / (FOLDS * 2)
		var to := float(k + 1) / (FOLDS * 2)
		var tone := Color(LEATHER).lightened(0.12) if k % 2 == 1 else Color(LEATHER).darkened(0.25)
		for i in low.size():
			var j := (i + 1) % low.size()
			var quad := [Vector3(low[i].x, -low[i].y * from, low[i].y), Vector3(low[j].x, -low[j].y * from, low[j].y),
				Vector3(high[j].x, -high[j].y * to, high[j].y), Vector3(high[i].x, -high[i].y * to, high[i].y)]
			shapes.mm._quad_toward(st, Vector3(low[i].x + low[j].x, 0, low[i].y + low[j].y + 2.0 * BELLOWS_MIDDLE), tone, quad[0], quad[1], quad[2], quad[3])
	shapes.mesh(st, vc, leather_n)


static func _bellows_rim(k: float) -> PackedVector2Array:
	var rim := PackedVector2Array()
	for p: Vector2 in BELLOWS_PEAR:
		rim.append(Vector2(p.y, -p.x) * k)
	for i in range(BELLOWS_PEAR.size() - 1, -1, -1):
		rim.append(Vector2(-BELLOWS_PEAR[i].y, -BELLOWS_PEAR[i].x) * k)
	return rim


func _show(dt: float) -> void:
	var hang: Vector3 = data.hang
	var lie: Vector3 = (data.lie as Vector3) + Vector3(-0.25, 0.01, 0)
	var p := String(parts.pattern)
	pattern_n.visible = (p == Items.LYING or hood_drawn and p in [HUNG, FALLING]) and knows.call(hang)
	match p:
		HUNG:
			pattern_n.transform = Transform3D(FACING_THE_CAMERA, hang)
		FALLING:
			var k := clampf(_fall_t / FALL_T, 0.0, 1.0)
			var q := FACING_THE_CAMERA.get_rotation_quaternion().slerp(LYING_FLAT.get_rotation_quaternion(), k)
			pattern_n.transform = Transform3D(Basis(q), hang.lerp(lie, k * k))
		_:
			pattern_n.transform = Transform3D(LYING_FLAT, lie)
	var a: Vector3 = data.cord[0]
	var b: Vector3 = data.cord[1]
	cord_n.scale = Vector3(1, a.distance_to(b) if p == HUNG else STUB, 1)
	cord_n.visible = hood_drawn and knows.call(a)
	var glow := heat * heat
	var c := COAL_DULL.lerp(COAL_RED, minf(1.0, heat * 1.6)).lerp(COAL_WHITE, clampf((heat - 0.6) / 0.4, 0.0, 1.0))
	coal_mat.emission = c
	coal_mat.emission_energy_multiplier = 0.3 + glow * 3.0
	coal_light.light_color = c
	coal_light.light_energy = glow * 2.2
	bloom_n.visible = forge in [SMELTING, BLOOM]
	bloom_mat.emission = IRON_HOT.lerp(COAL_WHITE, melt)
	bloom_mat.emission_energy_multiplier = (heat * 2.0 + 0.5 * melt) if forge == SMELTING else 2.5
	bloom_mat.albedo_color = ORE.lerp(IRON_HOT, melt)
	blade_n.visible = String(parts.blade) in [HOT, Items.LYING]
	blade_mat.albedo_color = IRON_COLD.lerp(IRON_HOT, cool)
	blade_mat.emission = IRON_HOT
	blade_mat.emission_energy_multiplier = cool * cool * 2.5
	antler_n.visible = parts.antler == Items.LYING and knows.call(data.skull)
	hole_n.visible = parts.iron != IN_SEEP
	var want := OPEN_MIN + (OPEN_MAX - OPEN_MIN) * (0.5 + 0.5 * sin(_t * TAU / STROKE_T)) if pumping else OPEN_REST
	_open = move_toward(_open, want, dt * 2.0)
	board_n.rotation.x = _open
	leather_n.scale = Vector3(1, tan(_open), 1)
