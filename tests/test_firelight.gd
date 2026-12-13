extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0
const CAMPFIRE := Vector3(2, 0, 48)
const SQUARE := Vector3(4, 0, 24)
const UNDERCROFT := Vector3(48.5, 0, 138.5)
const DRIZZLE := 0.2
const RAIN := 0.6
const STORM := 1.0
const A_LONG_WHILE := 600.0
const BARELY_LIT := 0.33
const BESIDE := 1.0

var b: MapBuilder
var slice: Slice


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	slice = Slice.new()
	slice.use_map(b)
	(Engine.get_main_loop() as SceneTree).root.add_child(slice)


func teardown() -> void:
	slice.free()
	LakeGlow.water = []
	LakeGlow.dry = []


func _nearest(burn: String, to: Vector3) -> Firelight.Lit:
	var best: Firelight.Lit = null
	for l: Firelight.Lit in slice.fires.all:
		if l.burn == Burn.TABLE[burn] and (best == null or l.home.distance_to(to) < best.home.distance_to(to)):
			best = l
	return best


func _energy(l: Firelight.Lit, rain: float, at: float, hunter: Vector3) -> float:
	slice.fires.rain = rain
	slice.fires.t = at
	slice.fires.update(0.0, hunter)
	slice.fires.rain = 0.0
	return l.node.light_energy


func test_more_rain_burns_an_open_fire_lower_at_every_moment() -> String:
	for l: Firelight.Lit in [_nearest("fire", CAMPFIRE), _nearest("candle", SQUARE)]:
		for k in 400:
			var at := k * 0.37
			var got: Array = [0.0, DRIZZLE, RAIN, STORM].map(func(rain: float) -> float: return _energy(l, rain, at, l.home))
			if not (got[0] > got[1] and got[1] > got[2] and got[2] > got[3]):
				return "at %s, %.1f s: clear, drizzle, rain, storm burn at %s" % [l.home, at, got]
	return ""


func test_a_storm_dims_the_campfire_by_half_or_more_but_never_puts_it_out() -> String:
	var l := _nearest("fire", CAMPFIRE)
	var clear := 0.0
	var storm := 0.0
	var lowest := INF
	var n := roundi(A_LONG_WHILE / 0.05)
	for k in n:
		clear += _energy(l, 0.0, k * 0.05, CAMPFIRE) / n
		var e := _energy(l, STORM, k * 0.05, CAMPFIRE)
		storm += e / n
		lowest = minf(lowest, e)
	if storm > clear * 0.5:
		return "a storm only takes it from %.2f to %.2f" % [clear, storm]
	return "" if lowest >= clear * BARELY_LIT else "in a storm it falls to %.2f of %.2f" % [lowest, clear]


func test_rain_leaves_lanterns_and_indoor_fires_alone() -> String:
	for l: Firelight.Lit in [_nearest("lantern", SQUARE), _nearest("hearth", Vector3(30, 0, 11)), _nearest("torch", UNDERCROFT), _nearest("still", SQUARE)]:
		for k in 50:
			if not is_equal_approx(_energy(l, 0.0, k * 0.7, l.home), _energy(l, STORM, k * 0.7, l.home)):
				return "the light at %s changes in a storm" % l.home
	return ""


func _casting() -> Array:
	return slice.fires.all.filter(func(l: Firelight.Lit) -> bool: return l.node.shadow_enabled)


func _settle(hunter: Vector3) -> void:
	for k in 120:
		slice.fires.update(DT, hunter)


func test_the_nearest_fires_cast_the_shadows_and_never_too_many() -> String:
	for step in 60:
		var hunter := CAMPFIRE.lerp(Vector3(36, 0, -12), step / 59.0)
		for k in 20:
			slice.fires.update(DT, hunter)
			if _casting().size() > Firelight.SHADOWS:
				return "%d lights cast shadows at %s" % [_casting().size(), hunter]
	for hunter: Vector3 in [CAMPFIRE, SQUARE, Vector3(36, 0, -12), UNDERCROFT]:
		_settle(hunter)
		var casting := _casting()
		if casting.is_empty():
			return "nothing casts a shadow at %s" % hunter
		var farthest: float = casting.map(func(l: Firelight.Lit) -> float: return hunter.distance_to(l.home)).max()
		for l: Firelight.Lit in slice.fires.casters:
			if not casting.has(l) and l.node.visible and hunter.distance_to(l.home) < farthest - 0.01:
				return "at %s the light at %s is nearer than one that casts" % [hunter, l.home]
	return ""


func test_small_lamps_leave_the_shadows_to_the_posts() -> String:
	for l: Firelight.Lit in slice.fires.casters:
		if l.burn == Burn.TABLE.candle or l.burn == Burn.TABLE.still or (l.burn == Burn.TABLE.lantern and l.node.omni_range < 10.0):
			return "the small light at %s can take a shadow" % l.home
	return ""


func test_shadows_fade_in_and_out() -> String:
	_settle(CAMPFIRE)
	var was := {}
	for step in 240:
		for l: Firelight.Lit in slice.fires.all:
			was[l] = l.node.shadow_opacity if l.node.shadow_enabled else 0.0
		slice.fires.update(DT, SQUARE if step < 120 else UNDERCROFT)
		for l: Firelight.Lit in slice.fires.all:
			var now := l.node.shadow_opacity if l.node.shadow_enabled else 0.0
			if absf(now - float(was[l])) > 0.1:
				return "the shadow from %s jumps from %.2f to %.2f in a frame" % [l.home, was[l], now]
	return ""


func test_a_hidden_area_casts_nothing() -> String:
	var torch := _nearest("torch", UNDERCROFT)
	_settle(UNDERCROFT)
	if not torch.node.shadow_enabled:
		return "the torch doesn't cast while the Undercroft is shown"
	slice.show_area("U", false)
	_settle(UNDERCROFT)
	var err := "" if not torch.node.visible and not torch.node.shadow_enabled else "the torch still casts from a hidden Undercroft"
	slice.show_area("U", true)
	return err


func _same_spot(a: Vector3, c: Vector3) -> bool:
	return Vector2(a.x, a.z).is_equal_approx(Vector2(c.x, c.z))


func test_every_fire_lights_its_surroundings_and_pulses_with_its_light() -> String:
	var open_lights := b.lights.filter(func(l: Dictionary) -> bool: return l.burn in ["fire", "hearth", "torch"])
	var burning := b.pieces.filter(func(p: Dictionary) -> bool: return p.get("burn", "") == "coals" or (p.get("burn", "") == "flame" and float(p.r) > Flames.CANDLE_UNDER))
	if open_lights.is_empty() or burning.is_empty():
		return "no fires on the map"
	for p: Dictionary in burning:
		if not open_lights.any(func(l: Dictionary) -> bool: return _same_spot(l.fire, p.fire) and Vector3(l.pos[0], l.pos[1], l.pos[2]).distance_to(p.fire) < BESIDE):
			return "the %s at %s has no light of its own" % [p.burn, p.fire]
	for l: Dictionary in open_lights:
		if not burning.any(func(p: Dictionary) -> bool: return p.burn == "flame" and _same_spot(p.fire, l.fire)):
			return "the %s light at %s has no flames" % [l.burn, l.fire]
	return ""


func test_every_candle_light_has_a_candle_burning_by_it() -> String:
	for l: Dictionary in b.lights:
		if l.burn == "candle" and not b.pieces.any(func(p: Dictionary) -> bool:
				return p.get("burn", "") == "flame" and p.group == l.area and Vector2(p.at[0], p.at[1]).distance_to(Vector2(l.pos[0], l.pos[2])) < 1.6):
			return "the candle light at %s has no candle" % [l.pos]
	return ""


func test_the_shrines_candles_catch_one_by_one() -> String:
	var spots: Array = b.quest.shrine.candles
	var candles := Candles.new().setup(spots, b.quest.shrine.open, null, null, 0.035, 0.35, 0.11, 6, 4)
	var lit := func() -> int: return candles.flames.filter(func(f: MeshInstance3D) -> bool: return f.visible).size()
	var counts: Array = [0.3, 0.4, 0.5, 60.0].map(func(t: float) -> int:
		candles.light_by(t)
		return lit.call())
	candles.free()
	return "" if counts == [0, 1, 2, spots.size()] else "lit after 0.3, 0.4, 0.5 and 60 s: %s of %d" % [counts, spots.size()]
