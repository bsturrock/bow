extends RefCounted


func test_every_preset_sets_only_known_knobs() -> String:
	for preset: String in Lens.PRESETS:
		for variant: String in Lens.PRESETS[preset]:
			for key: String in Lens.PRESETS[preset][variant]:
				if not Lens.NEUTRAL.has(key):
					return "%s %s sets unknown knob %s" % [preset, variant, key]
				if typeof(Lens.PRESETS[preset][variant][key]) != typeof(Lens.NEUTRAL[key]):
					return "%s %s sets %s as the wrong type" % [preset, variant, key]
	return ""


func test_day_and_night_reach_their_variants() -> String:
	for preset: String in Lens.ORDER:
		if preset == "off":
			continue
		var p: Dictionary = Lens.PRESETS[preset]
		for v: Array in [["day", 1.0], ["night", 0.0]]:
			var want := Lens.NEUTRAL.merged(p.base, true).merged(p.get(v[0], {}), true)
			var got := Lens.look(preset, v[1])
			for key: String in want:
				if got[key] != want[key]:
					return "%s at %s: %s is %s, not %s" % [preset, v[0], key, got[key], want[key]]
	return ""


func test_cycling_visits_every_lens_including_off() -> String:
	var env := Environment.new()
	var lens := Lens.new().setup(env, null, null, "")
	var seen := [lens.current]
	if lens.current != Lens.ORDER[0] or not env.glow_enabled:
		lens.free()
		return "an unknown name didn't fall back to %s with glow on" % Lens.ORDER[0]
	for i in Lens.ORDER.size():
		lens.cycle()
		seen.append(lens.current)
		if lens.current == "off" and env.glow_enabled:
			lens.free()
			return "off left the glow on"
	lens.free()
	return "" if seen == Lens.ORDER + [Lens.ORDER[0]] else "cycled %s" % [seen]
