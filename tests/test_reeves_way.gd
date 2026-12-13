extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const NAV_CELL := 0.5
const BLOCKERS := { "the bricked arch": [Vector2(7.6, 13.0), "cistern", "pocket_arch"],
	"the first fall": [Vector2(28.8, 9.6), "pocket_arch", "pocket_mid"],
	"the strongroom's bricked door": [Vector2(41.0, 6.2), "pocket_mid", "strongroom"],
	"the second fall": [Vector2(50.8, 5.2), "pocket_mid", "pocket_stair"] }

var b: MapBuilder
var spots: Dictionary
var o: Vector2


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))
	spots = b.quest.lantern
	o = MapLayout._v2(b.layout.buildings.R.at)


func _below() -> Array:
	var out: Array = []
	for z: String in LanternZones.ZONES:
		if LanternZones.ZONES[z].place == "below":
			out.append(z)
	return out


func _era() -> EraWorld:
	var grid := b.full_grid()
	return EraWorld.new().setup(grid, {}, b.era_colliders)


func _light(era: EraWorld, at: Vector2, r: float) -> void:
	era.ring(at, r, 1.0)


func _nav(era: EraWorld) -> Nav:
	var rect: Rect2 = b.layout.buildings.R.rect
	return Nav.new(era.grid, rect.grow(1.0), NAV_CELL)


func _anchor(z: String) -> Vector3:
	return spots.zones[z]


func _walks(nav: Nav, from: Vector3, to: Vector3) -> bool:
	nav.update(from.x, from.z)
	return nav.dist_at(to.x, to.z) < Nav.FAR


func _model_reach(from: String, lit: bool) -> Array:
	var seen := [from]
	var todo := [from]
	while not todo.is_empty():
		var z: String = todo.pop_back()
		for w: Dictionary in LanternZones.WAYS:
			if not LanternZones.passable(w, lit, false):
				continue
			for pair: Array in [[w.a, w.b], [w.b, w.a]]:
				if pair[0] == z and not seen.has(pair[1]):
					seen.append(pair[1])
					todo.append(pair[1])
	return seen


func test_the_level_walks_the_way_the_model_says() -> String:
	for state: Array in [["dark", false], ["lit", true]]:
		var era := _era()
		if state[1]:
			_light(era, Vector2(o.x + 40.0, o.y + 7.0), 100.0)
		var nav := _nav(era)
		for a: String in _below():
			var want := _model_reach(a, state[1])
			for z: String in _below():
				var got := _walks(nav, _anchor(a), _anchor(z))
				if got != want.has(z):
					return "%s: from the %s the %s is %s on foot, the model says %s" % [state[0], a, z,
						"reached" if got else "not reached", "reachable" if want.has(z) else "not"]
	return ""


func test_every_spot_below_is_in_reach_from_its_zone() -> String:
	var era := _era()
	_light(era, Vector2(o.x + 40.0, o.y + 7.0), 100.0)
	var nav := _nav(era)
	for id: String in Lantern.SPOTS:
		if Lantern.SPOTS[id] != "below":
			continue
		if not spots.has(id):
			return "the level has no %s" % id
		var z := LanternZones.zone_of(id)
		nav.update(_anchor(z).x, _anchor(z).z)
		if not _reachable_within(nav, spots[id], Lantern.REACH):
			return "the %s can't be reached on foot from the %s" % [id, z]
		if spots[id].has("land") and nav.dist_at(spots[id].land.x, spots[id].land.z) >= Nav.FAR:
			return "the %s lands him where he can't walk to the %s" % [id, z]
	return ""


func test_the_stone_the_rope_and_the_pool_each_have_their_own_ground() -> String:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("rope tied")
	l.take_lantern()
	l.place = "below"
	var nav := _nav(_era())
	nav.update(_anchor("cistern").x, _anchor("cistern").z)
	var contested := 0
	for ix in 37:
		for iz in 41:
			var p := Vector3(o.x + 1.0 + ix * 0.25, 0, o.y + 13.0 + iz * 0.25)
			var near := ["lantern", "rope_below", "pool"].filter(func(id: String) -> bool: return Lantern._reach(spots[id], p) < Lantern.REACH)
			if near.size() > 1 and nav.grid.is_clear(p.x, p.z, Player.RADIUS):
				contested += 1
	if contested > 0:
		return "%d places on the cistern's floor are in reach of two of them" % contested
	var pool: Vector3 = spots.pool.at
	var from := Vector3(pool.x, 0, pool.z + 1.0)
	if String(l.near(from).get("prompt", "")) != "DIP THE LANTERN":
		return "a metre south of the pool: %s" % [l.near(from)]
	var lit := _era()
	lit.ring(Vector2(from.x, from.z), EraWorld.LIGHT_R, 1.0)
	var arch: Array = BLOCKERS["the bricked arch"]
	var at: Vector2 = o + (arch[0] as Vector2)
	return "" if lit.grid.is_clear(at.x, at.y, Player.RADIUS) else "woken at the pool, the lantern's light doesn't reach the arch"


func test_every_pocket_has_water_in_the_dark() -> String:
	var nav := _nav(_era())
	for z: String in _below():
		if not bool(LanternZones.ZONES[z].water):
			continue
		nav.update(_anchor(z).x, _anchor(z).z)
		var found := false
		for w: Dictionary in spots.water:
			if String(w.get("place", "above")) == "below" and _reachable_within(nav, w, Lantern.REACH):
				found = true
		if not found:
			return "in the dark the %s has no water to dip at" % z
	return ""


func _reachable_within(nav: Nav, spot: Dictionary, reach: float) -> bool:
	var at: Vector3 = spot.at
	var step := NAV_CELL / 2.0
	var r := reach + 1.0
	var x := at.x - r
	while x <= at.x + r:
		var z := at.z - r
		while z <= at.z + r:
			if nav.dist_at(x, z) < Nav.FAR and Lantern._reach(spot, Vector3(x, 0, z)) < reach - 0.1 \
					and nav.grid.is_clear(x, z, Player.RADIUS):
				return true
			z += step
		x += step
	return false


func test_the_dead_cannot_follow_him_below() -> String:
	var grid := b.full_grid()
	var nav := Nav.new(grid, grid.bounds)
	for z: String in _below():
		nav.update(_anchor(z).x, _anchor(z).z)
		for s: Variant in b.spawns:
			var p := s as Vector2 if s is Vector2 else Vector2(float(s[0]), float(s[1]))
			if nav.dist_at(p.x, p.y) < Nav.FAR:
				return "a spawn at %s walks to the %s" % [p, z]
	return ""


func test_the_light_dying_on_a_blocker_leaves_him_free_on_one_side() -> String:
	for name: String in BLOCKERS:
		var row: Array = BLOCKERS[name]
		var at := Vector3(o.x + (row[0] as Vector2).x, 0, o.y + (row[0] as Vector2).y)
		var era := _era()
		era.lit = true
		for i in 30:
			era.update(1.0 / 60.0, at)
		if not era.grid.is_clear(at.x, at.z, Player.RADIUS):
			return "lit, %s still stops him where it stands in the present" % name
		era.lit = false
		for i in 60:
			era.update(1.0 / 60.0, at)
		if era.grid.is_clear(at.x, at.z, Player.RADIUS):
			return "dark, %s doesn't come back" % name
		var p := era.unstuck(at, Player.RADIUS)
		if not era.grid.is_clear(p.x, p.z, Player.RADIUS):
			return "the light died on %s and left him stuck at %s" % [name, p]
		var nav := _nav(era)
		nav.update(p.x, p.z)
		var sides := [row[1], row[2]].filter(func(z: String) -> bool: return nav.dist_at(_anchor(z).x, _anchor(z).z) < Nav.FAR)
		if sides.size() != 1:
			return "after the light died on %s he can walk to %s" % [name, sides]
	return ""


func test_present_blockers_stand_in_the_present_and_the_past_opens_them() -> String:
	for name: String in BLOCKERS:
		var c: Vector2 = BLOCKERS[name][0]
		var found := false
		for x: Dictionary in b.colliders:
			if int(x.get("era", 0)) == Era.BEFORE and EraWorld.rect_of(x).grow(0.05).has_point(o + c):
				found = true
		if not found:
			return "%s has no collider of the present" % name
	return ""
