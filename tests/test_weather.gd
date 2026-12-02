extends RefCounted
## Weather (ambience): states ease in, rain falls and stops, lightning strikes come as a flash and its
## thunder (later the further off), the wind gusts on its own level, the weather moves a step a wave, the
## rain beds crossfade with the rain, and indoors it's quieter and muffled.

const DT := 1.0 / 60.0


func _weather() -> Weather:
	var w := Weather.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	return w


func _run(w: Weather, secs: float, focus := Vector3.ZERO) -> void:
	for i in roundi(secs / DT):
		w.update(DT, focus, Vector3.ZERO)


func test_sounds_load() -> String:
	var w := _weather()
	var err := ""
	if w.beds.size() != 3 or w.wind_bed == null:
		err = "%d rain beds, wind %s" % [w.beds.size(), w.wind_bed != null]
	for kind: String in Weather.STRIKES:
		if err == "" and (w.thunder.get(kind, []) as Array).size() != 4:
			err = "%d %s thunder takes" % [(w.thunder.get(kind, []) as Array).size(), kind]
	w.queue_free()
	return err


func test_states_ease_in_and_out() -> String:
	var w := _weather()
	var err := ""
	w.set_state("storm")
	_run(w, 1.0)
	if float(w.level.rain) <= 0.0 or float(w.level.rain) >= 1.0:
		err = "a second in: rain %.2f" % float(w.level.rain)
	_run(w, Weather.EASE)
	if err == "" and (not is_equal_approx(float(w.level.rain), 1.0) or not w.drops.emitting or w.drops.amount_ratio < 0.99 or not w.raining()):
		err = "storm: rain %.2f emitting %s" % [float(w.level.rain), w.drops.emitting]
	w.set_state("drizzle")
	_run(w, Weather.EASE + 1.0)
	if err == "" and not is_equal_approx(float(w.level.rain), 0.2):
		err = "drizzle: rain %.2f" % float(w.level.rain)
	w.set_state("clear")
	_run(w, Weather.EASE + 1.0)
	if err == "" and (float(w.level.rain) > 0.0 or w.drops.emitting or w.raining()):
		err = "clear: rain %.2f emitting %s" % [float(w.level.rain), w.drops.emitting]
	w.queue_free()
	return err


func test_a_storm_flashes_then_thunders() -> String:
	var w := _weather()
	w.rng.seed = 4
	w.set_state("storm")
	_run(w, 45.0)
	var kinds: Array = w.events.map(func(e: Dictionary) -> String: return e.kind)
	var err := ""
	if kinds.count("flash") < 2:
		err = "%d flashes in 45 s" % kinds.count("flash")
	elif kinds[0] != "flash" or absi(kinds.count("flash") - kinds.count("thunder")) > 1:
		err = "events %s" % [kinds]
	w.set_state("rain")
	w.events.clear()
	_run(w, 120.0)
	if err == "" and w.events.any(func(e: Dictionary) -> bool: return e.strike != "distant"):
		err = "close lightning in plain rain: %s" % [w.events]
	if err == "" and not w.events.any(func(e: Dictionary) -> bool: return e.kind == "thunder"):
		err = "no far roll in two minutes of rain"
	w.queue_free()
	return err


## The first wave is clear; after that the weather moves a step at most, never rains more than 8 waves in
## a row, and over a long game comes up about as often as Weather.HOLD's note says.
func test_weather_moves_a_step_at_a_time() -> String:
	var w := _weather()
	w.rng.seed = 9
	var err := ""
	if w.roll() != "clear":
		err = "the first wave isn't clear"
	var n := {}
	var prev := "clear"
	var wet := 0
	var most := 0
	var waves := 20000
	for i in waves:
		var s := w.roll()
		if err == "" and absi(Weather.ORDER.find(s) - Weather.ORDER.find(prev)) > 1:
			err = "%s straight to %s" % [prev, s]
		wet = 0 if s == "clear" else wet + 1
		most = maxi(most, wet)
		n[s] = int(n.get(s, 0)) + 1
		prev = s
	w.queue_free()
	if err == "" and most > 8:
		err = "rained %d waves in a row" % most
	var want := { "clear": 0.38, "drizzle": 0.41, "rain": 0.18, "storm": 0.04 }
	for s: String in want:
		if err == "" and absf(float(n.get(s, 0)) / waves - float(want[s])) > 0.03:
			err = "%s %.0f%% of waves, want about %.0f%%" % [s, 100.0 * float(n.get(s, 0)) / waves, 100.0 * float(want[s])]
	return err


## The weather most likely holds for its first SETTLED waves, more likely changes after.
func test_weather_holds_then_changes() -> String:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for s: String in Weather.ORDER:
		for held: int in [1, Weather.SETTLED]:
			var kept := 0
			for i in 4000:
				if Weather.next_state(s, held, 1 if s != "clear" else 0, r) == s:
					kept += 1
			var want := float(Weather.HOLD[s][1 if held >= Weather.SETTLED else 0])
			if absf(kept / 4000.0 - want) > 0.03:
				return "%s after %d waves held %.0f%%, want %.0f%%" % [s, held, kept / 40.0, 100.0 * want]
			if (want > 0.5) != (held < Weather.SETTLED):
				return "%s after %d waves: holding should be %s likely" % [s, held, "more" if held < Weather.SETTLED else "less"]
	return ""


## After WET_MAX waves of rain it only clears, a step a wave, and the debug panel's pick starts the count over.
func test_long_rain_clears() -> String:
	var r := RandomNumberGenerator.new()
	for i in 200:
		r.seed = i
		for c: Array in [["storm", "rain"], ["rain", "drizzle"], ["drizzle", "clear"]]:
			var got := Weather.next_state(c[0], 1, Weather.WET_MAX, r)
			if got != c[1]:
				return "%s after %d wet waves went to %s, want %s" % [c[0], Weather.WET_MAX, got, c[1]]
	var w := _weather()
	w.choose("storm")
	var err := "" if w.held == 1 and w.wet == 1 and w.state == "storm" else "storm picked: held %d wet %d" % [w.held, w.wet]
	w.choose("clear")
	if err == "" and w.wet != 0:
		err = "clear picked, still %d wet waves" % w.wet
	w.queue_free()
	return err


func test_loops_crossfade_with_the_rain() -> String:
	var w := _weather()
	var cases := [[0.2, "drizzle", 1.0], [0.2, "rain", 0.0], [0.4, "drizzle", 0.5], [0.4, "rain", 0.5], [1.0, "storm", 1.0],
		[0.8, "rain", 0.5], [0.8, "storm", 0.5], [0.0, "drizzle", 0.0]]
	var err := ""
	for c: Array in cases:
		w.level.rain = c[0]
		if absf(w._weight(c[1]) - float(c[2])) > 0.01:
			err = "rain %.1f: %s weighs %.2f, want %.2f" % [c[0], c[1], w._weight(c[1]), c[2]]
			break
	w.queue_free()
	return err


func test_indoors_the_rain_is_muffled() -> String:
	var w := _weather()
	w.space_at = func(p: Vector3) -> String: return "hall" if p.x < 0.0 else ""
	w.set_state("rain")
	_run(w, 1.0, Vector3(-5, 0, 0))
	var bus := AudioServer.get_bus_index(Weather.BUS)
	var lp := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	var err := ""
	if absf(lp.cutoff_hz - Weather.INDOOR_HZ) > 1.0 or absf(AudioServer.get_bus_volume_db(bus) - Weather.INDOOR_DB) > 0.01:
		err = "inside: cutoff %.0f volume %.1f" % [lp.cutoff_hz, AudioServer.get_bus_volume_db(bus)]
	if err == "" and absf(w.drops.amount_ratio - float(w.level.rain) * Weather.INDOOR_RAIN) > 0.01:
		err = "inside: %.2f of the rain shown" % (w.drops.amount_ratio / maxf(0.001, float(w.level.rain)))
	_run(w, 1.0, Vector3(5, 0, 0))
	if err == "" and (lp.cutoff_hz < 19999.0 or AudioServer.get_bus_volume_db(bus) < -0.01):
		err = "outside again: cutoff %.0f volume %.1f" % [lp.cutoff_hz, AudioServer.get_bus_volume_db(bus)]
	w.queue_free()
	return err



## A strike is its flash at once and its thunder after: a close crack with it, a distant roll seconds
## later; the closer, the brighter.
func test_thunder_follows_its_flash() -> String:
	var w := _weather()
	var err := ""
	var last := 2.0
	for kind: String in ["close", "near", "distant"]:
		w.events.clear()
		w._flash = 0.0
		w.strike(kind)
		var flash := w._flash
		if flash > last:
			err = "%s flashes brighter than a closer one" % kind
		last = flash
		var t := 0.0
		while not w.events.any(func(e: Dictionary) -> bool: return e.kind == "thunder") and t < 5.0:
			w.update(DT, Vector3.ZERO, Vector3.ZERO)
			t += DT
		var d: Array = Weather.STRIKES[kind].delay
		if err == "" and (t < float(d[0]) - DT or t > float(d[1]) + 2.0 * DT):
			err = "%s thunder after %.2f s, want %.2f-%.2f" % [kind, t, d[0], d[1]]
	w.queue_free()
	return err


## The wind is its own layer: none in a drizzle, full in a storm, breathing between gusts.
func test_the_wind_gusts_on_its_own() -> String:
	var w := _weather()
	w.set_state("drizzle")
	_run(w, Weather.EASE + 1.0)
	var err := "" if float(w.level.wind) == 0.0 else "wind %.2f in a drizzle" % float(w.level.wind)
	w.set_state("storm")
	var seen := { "lo": 9.0, "hi": 0.0 }
	for i in roundi((Weather.EASE + 20.0) / DT):
		w.update(DT, Vector3.ZERO, Vector3.ZERO)
		seen.lo = minf(seen.lo, w.gust)
		seen.hi = maxf(seen.hi, w.gust)
	if err == "" and not is_equal_approx(float(w.level.wind), 1.0):
		err = "wind %.2f in a storm" % float(w.level.wind)
	if err == "" and (seen.hi - seen.lo < 0.1 or seen.lo < Weather.GUSTS.x - 0.01 or seen.hi > Weather.GUSTS.y + 0.01):
		err = "gusts %.2f-%.2f" % [seen.lo, seen.hi]
	w.queue_free()
	return err


## The splash map (user: much less splash on grass and dirt, none indoors, ripples on water): hard floors
## red, every building (cottages and sheds too, and a margin past the walls) green, water blue; each pixel
## where its ground is.
func test_the_splash_map_knows_the_floor() -> String:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var sl := Slice.new()
	sl.use_map(b)
	sl.raining = true
	var world := b.world()
	var rooms := Weather.rooms_of(world)
	var waters := Weather.waters_of(world)
	var rect := Rect2(-64.0, -64.0, 128.0, 128.0)
	var img := Weather.bake_splash_map(sl.floor_surface, rooms, waters, rect, Weather.SPLASH_CELL)
	var seen := {}
	var err := ""
	for j in range(0, img.get_height(), 3):
		for i in range(0, img.get_width(), 3):
			var at := Vector3(-63.5 + i, 0.0, -63.5 + j)
			var f := sl.floor_surface(at)
			var c := img.get_pixel(i, j)
			var want_in := rooms.any(func(r: Rect2) -> bool: return r.has_point(Vector2(at.x, at.z)))
			var want_wet := waters.any(func(r: Rect2) -> bool: return r.has_point(Vector2(at.x, at.z)))
			seen[f] = true
			if want_wet:
				seen["water"] = true
			if err == "" and ((c.r > 0.5) != (f in Weather.HARD_FLOORS) or (c.g > 0.5) != want_in or (c.b > 0.5) != want_wet):
				err = "at %s (%s, inside %s, water %s): %s" % [at, f, want_in, want_wet, c]
	if err == "":
		for f: String in ["dry_grass", "lush_grass", "mud", "stone", "tile", "wood", "water"]:
			if not seen.has(f):
				err = "never sampled %s" % f
	# a cottage (no room of its own for sound) and the chapel's near-wall margin are indoors
	var px := func(x: float, z: float) -> Color: return img.get_pixel(int(x + 64.0), int(z + 64.0))
	if err == "" and (px.call(-17.0, 12.0) as Color).g < 0.5:
		err = "a cottage isn't indoors"
	if err == "" and (px.call(44.5, -40.0) as Color).g < 0.5:
		err = "just past the chapel's wall isn't indoors"
	sl.free()
	return err
