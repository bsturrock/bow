extends RefCounted
## The light under the lake (LakeGlow, 2026-12-03): it surges now and then, rolls out, and goes dark again.


func test_surges_now_and_then() -> String:
	var g := LakeGlow.new()
	g.roll = func() -> float: return 0.0
	g.setup([[0.0, 0.0, 20.0, 10.0], [20.0, 0.0, 30.0, 6.0]])
	if g.wait != LakeGlow.EVERY.x or g.level() != 0.0:
		g.free()
		return "wait %.1f, level %.2f" % [g.wait, g.level()]
	var peak := 0.0
	var t := 0.0
	while t < LakeGlow.EVERY.x + LakeGlow.SURGE_T * 0.5:
		g.update(0.1)
		t += 0.1
		peak = maxf(peak, g.level())
	var mid := g.t
	for k in 60:
		g.update(0.1)
	var after := g.level()
	g.night = true
	g._next()
	var night_wait := g.wait
	var c := g.centre
	g.free()
	if peak < 0.9 or mid < 0.0 or after != 0.0:
		return "peak %.2f, mid %.2f, after %.2f" % [peak, mid, after]
	if absf(night_wait - LakeGlow.EVERY.x * LakeGlow.NIGHT_K) > 0.01:
		return "night wait %.1f" % night_wait
	return "" if c.x > 10.0 and c.x < 15.0 else "centre %s" % c


func test_hallowmere_has_its_lake() -> String:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var mm := MapMeshes.build(b)
	var n := mm.lake_rects.size()
	mm.root.free()
	return "" if n > 0 else "no lake water"
