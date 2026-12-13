extends RefCounted

const PATH := "res://assets/maps/hallowmere.json"
const DT := 1.0 / 60.0
const BUTT := Vector2(-13.45, 34.6)

var b: MapBuilder


func setup() -> void:
	b = MapBuilder.build(MapLayout.load_file(PATH))


func _carrying(place: String) -> Lantern:
	var l := Lantern.new().setup(b.quest)
	l.skip_to("lantern in hand")
	l.events.clear()
	l.place = place
	return l


func _look(l: Lantern) -> LanternLook:
	return LanternLook.new().setup(l, null)


func _stand_by(grid: WorldGrid, spot: Dictionary) -> Vector3:
	var at: Vector3 = spot.at
	var best := Vector3.INF
	for i in 48:
		for k in range(1, 13):
			var p := at + Vector3(cos(TAU * i / 48.0), 0, sin(TAU * i / 48.0)) * (0.1 * k)
			p.y = 0.0
			if grid.is_clear(p.x, p.z, Player.RADIUS) and Lantern._reach(spot, p) < Lantern.REACH - 0.05:
				if best == Vector3.INF or Lantern._reach(spot, p) < Lantern._reach(spot, best):
					best = p
	return best


func test_the_rope_comes_off_the_capstan_and_lets_the_boat_go() -> String:
	var l := Lantern.new().setup(b.quest)
	var spot: Dictionary = l.data.capstan
	var at := _stand_by(b.full_grid(), spot)
	if at == Vector3.INF or l.near(at).get("prompt", "") != "TAKE THE ROPE":
		return "beside the capstan at %s: %s" % [at, l.near(at)]
	var look := _look(l)
	look.update(DT, false)
	var held_the_boat := look.hawser.visible
	l.near(at).use.call()
	look.update(DT, false)
	var gone := not look.hawser.visible
	look.free()
	if not held_the_boat or not gone:
		return "the rope on the drum: %s before, gone after: %s" % [held_the_boat, gone]
	return "" if l.rope == "carried" and l.near(at).is_empty() else "the rope taken, the capstan still offers %s" % [l.near(at)]


func test_the_ring_gutters_from_full_down_towards_three_as_the_fuel_ebbs() -> String:
	var l := _carrying("below")
	var look := _look(l)
	var err := ""
	if not is_equal_approx(look.reach(), LanternLook.RING_FULL):
		err = "a full lantern's ring is %.2f m" % look.reach()
	var means: Array = []
	for fuel: float in [Lantern.EBB, Lantern.EBB * 0.5, 0.01]:
		l.fuel = fuel
		var lo := INF
		var hi := -INF
		var sum := 0.0
		for i in 600:
			look.update(DT, false)
			lo = minf(lo, look.reach())
			hi = maxf(hi, look.reach())
			sum += look.reach()
		means.append(sum / 600.0)
		if lo < LanternLook.RING_LOW - LanternLook.GUTTER or hi > LanternLook.RING_FULL + 0.001:
			err = "at %.1f s of fuel the ring ran %.2f to %.2f m" % [fuel, lo, hi]
		if fuel < Lantern.EBB and hi - lo < 0.3:
			err = "at %.1f s of fuel the ring sank smoothly (%.2f to %.2f m), not in gutters" % [fuel, lo, hi]
	if err == "" and not (means[0] > means[1] and means[1] > means[2] and absf(float(means[2]) - LanternLook.RING_LOW) < 0.6):
		err = "the ring's mean radius over the ebb was %s" % [means]
	look.free()
	return err


func test_the_light_closes_in_about_half_a_second() -> String:
	var era := EraWorld.new().setup(b.full_grid(), {}, b.era_colliders)
	era.lit = true
	for i in 60:
		era.update(DT, Vector3(0, 0, 0))
	era.lit = false
	var t := 0.0
	while era.radius > 0.0 and t < 2.0:
		era.update(DT, Vector3(0, 0, 0))
		t += DT
	if absf(t - EraWorld.CLOSE_T) > 0.1:
		return "the ring closed in %.2f s" % t
	return "" if era.strength == 0.0 else "the ring closed but the past still shows at %.2f" % era.strength


func test_every_water_the_lantern_needs_answers_dip() -> String:
	var grid := b.full_grid()
	var spots: Dictionary = b.quest.lantern
	var named := { "the cistern": Vector2(5.5, 18.0), "the strongroom's trough": Vector2(44.4, 4.2) }
	var o := MapLayout._v2(b.layout.buildings.R.at)
	for p: Array in ReeveDress.PUDDLES:
		named["the puddle by the " + String(p[2])] = p[0]
	var found := {}
	for w: Dictionary in spots.water:
		var at := Vector2(w.at.x, w.at.z)
		for n: String in named:
			if at.distance_to(o + (named[n] as Vector2)) < 2.5 and String(w.get("place", "")) == "below":
				found[n] = w
		if at.distance_to(BUTT) < 0.2:
			found["the rain butt"] = w
		if Rect2(MapBuilder.TROUGH).grow(0.1).has_point(at):
			found["the village trough"] = w
		if at.distance_to(Vector2(-4, 22)) < 1.4 and at.distance_to(Vector2(-4, 22)) > 0.9:
			found["the well's bucket"] = w
	for n: String in named.keys() + ["the rain butt", "the village trough", "the well's bucket"]:
		if not found.has(n):
			return "no water spot for %s" % n
	for n: String in found:
		if n == "the well's bucket":
			continue
		var w: Dictionary = found[n]
		var l := _carrying(String(w.get("place", "above")))
		var at := _stand_by(grid, w)
		if at == Vector3.INF:
			return "nowhere to stand within reach of %s" % n
		var got := String(l.near(at).get("prompt", ""))
		if got != "DIP THE LANTERN":
			return "by %s at %s the prompt is %s" % [n, at, got]
	return ""


func test_the_cistern_is_shallow_water_and_the_tunnel_is_not() -> String:
	var o := MapLayout._v2(b.layout.buildings.R.at)
	var inside := func(p: Vector2) -> bool:
		for r: Rect2 in b.shallows:
			if r.has_point(o + p):
				return true
		return false
	if not inside.call(ReeveDress.ZONES.cistern + Vector2(0, 2.5)):
		return "the cistern's floor isn't shallow water"
	for p: Vector2 in [ReeveDress.ZONES.pocket_arch, ReeveDress.ZONES.strongroom, ReeveDress.ZONES.pocket_stair, ReeveDress.STAIR[0]]:
		if inside.call(p):
			return "%s is shallow water" % p
	return ""


func test_wet_at_the_lakes_edge_and_dry_on_the_green() -> String:
	var keep := LakeGlow.water
	var keep_dry := LakeGlow.dry
	LakeGlow.water = b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "water").map(func(p: Dictionary) -> Array: return p.rect)
	LakeGlow.dry = b.pieces.filter(func(p: Dictionary) -> bool: return p.kind == "deck").map(func(p: Dictionary) -> Array: return p.rect)
	var grid := b.full_grid()
	var err := ""
	if LakeGlow.water.is_empty():
		err = "no lake to test against"
	else:
		var edge := Vector3.INF
		for r: Array in LakeGlow.water:
			var c := Vector2((float(r[0]) + float(r[2])) / 2.0, float(r[3]) + 0.4)
			if grid.is_clear(c.x, c.y, Player.RADIUS) and edge == Vector3.INF:
				edge = Vector3(c.x, 0, c.y)
		if edge == Vector3.INF:
			err = "no walkable lake edge"
		elif not LakeGlow.wet(edge, -0.8):
			err = "%s at the lake's edge isn't wet" % edge
		elif LakeGlow.wet(Vector3(34.5, 0, 22), -0.8):
			err = "the square is wet"
	LakeGlow.water = keep
	LakeGlow.dry = keep_dry
	return err


func test_below_ground_is_never_out_in_the_rain() -> String:
	var a := b.layout.area_at(b.quest.lantern.zones.pocket_mid.x, b.quest.lantern.zones.pocket_mid.z)
	return "" if a == "R" and b.layout.areas.R.kind == "building" else "the Reeve's Way reads as %s, out of doors" % a


func test_the_hatch_from_above_is_locked_until_he_climbs_up_from_below() -> String:
	var l := _carrying("above")
	var above: Dictionary = l.data.hatch_above
	var got := String(l.near(above.land.lerp(above.at, 0.7)).get("prompt", ""))
	if got != "TRY THE HATCH":
		return "above the bolted hatch the prompt is %s" % got
	l.near(above.at).use.call()
	if l.events.is_empty() or String(l.events[-1].kind) != "hatch_barred" or LanternLook.SOUNDS.hatch_barred != "door_try_locked":
		return "trying the bolted hatch: %s" % [l.events]
	l.place = "below"
	got = String(l.near(l.data.hatch_below.land).get("prompt", ""))
	if got != "CLIMB UP":
		return "below the hatch the prompt is %s" % got
	l.near(l.data.hatch_below.land).use.call()
	if l.hatch != "open" or l.place != "above":
		return "climbing up left the hatch %s and him %s" % [l.hatch, l.place]
	got = String(l.near(above.at).get("prompt", ""))
	return "" if got == "CLIMB DOWN" else "above the open hatch the prompt is %s" % got


func test_the_hatch_stays_a_lair_and_he_lands_clear_of_its_mouth() -> String:
	var lair := {}
	for x: Dictionary in b.lairs:
		if x.kind == "hatch":
			lair = x
	if lair.is_empty():
		return "the hatch is no longer a lair"
	var land: Vector3 = b.quest.lantern.hatch_above.land
	var grid := b.full_grid()
	if not grid.is_clear(land.x, land.z, Player.RADIUS):
		return "he lands from the hatch inside something at %s" % land
	if Vector2(land.x, land.z).distance_to(lair.at) < 1.2:
		return "he lands %.2f m from where the dead climb out" % Vector2(land.x, land.z).distance_to(lair.at)
	return ""
