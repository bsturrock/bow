extends RefCounted
## Weather (ambience): states ease in, rain falls and stops, a storm flashes and thunders after, the
## rolls follow their chances, the loops crossfade with the rain, and indoors it's quieter and muffled.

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
	var err := "" if w.loops.size() == 3 and w.thunder.size() == 3 else "%d loops, %d thunder takes" % [w.loops.size(), w.thunder.size()]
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
	_run(w, 30.0)
	if err == "" and w.events.any(func(e: Dictionary) -> bool: return e.kind == "flash"):
		err = "lightning in plain rain"
	w.queue_free()
	return err


func test_rolls_follow_their_chances() -> String:
	var w := _weather()
	w.rng.seed = 9
	var n := {}
	for i in 3000:
		var s := w.roll()
		n[s] = int(n.get(s, 0)) + 1
	w.queue_free()
	for s: String in Weather.ROLL:
		if absf(float(n.get(s, 0)) / 3000.0 - float(Weather.ROLL[s])) > 0.04:
			return "%s came up %.0f%%, want %.0f%%" % [s, 100.0 * float(n.get(s, 0)) / 3000.0, 100.0 * float(Weather.ROLL[s])]
	return ""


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
