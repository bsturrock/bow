extends RefCounted
## Day and night: which waves are night, dusk and dawn over the breaks (hurried by an early wave), the
## light at each hour, and the HUD dial's wheel.

const DT := 1.0 / 60.0


func _run(d: Daylight, secs: float) -> void:
	for i in roundi(secs / DT):
		d.update(DT)


func test_five_day_waves_then_three_night() -> String:
	var got := ""
	for r in range(1, 18):
		got += "N" if Daylight.is_night(r) else "d"
	return "" if got == "dddddNNNdddddNNNd" else "waves 1-17 went %s" % got


## The light only turns between waves: dusk over the break after wave 5, night by wave 6, dawn after 8.
func test_dusk_and_dawn_fall_in_the_breaks() -> String:
	var d := Daylight.new()
	var err := ""
	for r in range(1, 5):
		d.wave_started(r)
		d.wave_ended(r)
		_run(d, 1.0)
	if d.t != 1.0 or not d.events.is_empty():
		err = "day waves turned the light (t %.2f, %d events)" % [d.t, d.events.size()]
	d.wave_started(5)
	d.wave_ended(5)
	_run(d, Daylight.TURN_TIME * 0.5 - 1.0)
	if err == "" and (d.phase() != "DUSK" or d.t <= 0.5 or not d.events.is_empty()):
		err = "early in the break: %s t %.2f" % [d.phase(), d.t]
	_run(d, Daylight.TURN_TIME * 0.5 + 1.5)
	if err == "" and (d.t != 0.0 or d.phase() != "NIGHT"):
		err = "after the break: %s t %.2f" % [d.phase(), d.t]
	if err == "" and (d.events.size() != 1 or d.events[0].kind != "nightfall"):
		err = "events %s" % [d.events]
	d.events.clear()
	for r in range(6, 9):
		d.wave_started(r)
		_run(d, 1.0)
		if err == "" and d.t != 0.0:
			err = "wave %d not night" % r
		d.wave_ended(r)
	_run(d, Daylight.TURN_TIME + 1.0)
	if err == "" and (d.t != 1.0 or d.events.size() != 1 or d.events[0].kind != "daybreak"):
		err = "dawn: t %.2f events %s" % [d.t, d.events]
	d.free()
	return err


## A wave called early (N) finds the light still turning: what's left goes in HURRY s.
func test_an_early_wave_hurries_the_dusk() -> String:
	var d := Daylight.new()
	d.wave_ended(5)
	_run(d, 3.0)
	d.wave_started(6)
	_run(d, Daylight.HURRY + 0.1)
	var err := "" if d.t == 0.0 else "t %.2f %.1f s into wave 6" % [d.t, Daylight.HURRY + 0.1]
	d.free()
	return err


## Day is brighter than today's look (so day under rain comes out about today), dusk in between, night
## much darker; the lamps are turned down by day and up at night.
func test_each_hour_is_its_own_light() -> String:
	var day := Daylight.blend(1.0)
	var dusk := Daylight.blend(0.5)
	var night := Daylight.blend(0.0)
	var today_sky := 0.449   # luminance of the slice's hemi sky x intensity (#8ea3c4 x 1.25)
	var sky := func(lk: Dictionary) -> float: return Daylight._lum(lk.sky)
	if absf(sky.call(day) * 0.6 / today_sky - 1.0) > 0.05:
		return "day under rain is %.2fx today's sky" % (sky.call(day) * 0.6 / today_sky)
	if not (sky.call(day) > sky.call(dusk) and sky.call(dusk) > sky.call(night) * 2.0):
		return "sky day %.3f dusk %.3f night %.3f" % [sky.call(day), sky.call(dusk), sky.call(night)]
	if sky.call(night) > today_sky * 0.3:
		return "night sky %.3f: not much darker than today's %.3f" % [sky.call(night), today_sky]
	if not (float(day.sun_energy) > float(dusk.sun_energy) and float(dusk.sun_energy) > float(night.sun_energy)):
		return "sun day %.2f dusk %.2f night %.2f" % [day.sun_energy, dusk.sun_energy, night.sun_energy]
	if not (float(night.lamps) > 1.0 and float(day.lamps) < 0.5):
		return "lamps day %.2f night %.2f" % [day.lamps, night.lamps]
	var sun: Color = day.sun
	if maxf(sun.r, maxf(sun.g, sun.b)) > 1.0001:
		return "sun colour over 1: %s" % sun
	# halfway between two hours is halfway between their light
	var mid := Daylight.blend(0.75)
	if absf(sky.call(mid) - (sky.call(day) + sky.call(dusk)) * 0.5) > 0.01:
		return "between dusk and day the sky is %.3f" % sky.call(mid)
	return ""


## The sun rises at the start of the day, sets as wave 5 ends; the moon crosses over waves 6-8.
func test_the_dial_turns_once_a_day_and_night() -> String:
	var cases := [
		[0, false, 0.0, 0.0],                   # before the first wave: sunrise
		[1, true, 0.0, 0.0],
		[3, true, 0.5, PI * 2.5 / 5.0],         # halfway through the day: overhead
		[5, false, 0.0, PI],                    # the break before night: sun on the horizon
		[6, true, 0.0, PI],
		[7, true, 0.5, PI + PI * 1.5 / 3.0],    # the moon overhead
		[8, false, 0.0, TAU],                   # dawn: round again
		[9, true, 0.0, 0.0],
	]
	for c: Array in cases:
		var got := Daylight.wheel(int(c[0]), bool(c[1]), float(c[2]))
		if absf(wrapf(got - float(c[3]), -PI, PI)) > 1e-4:
			return "wave %d %s %.1f: %.3f, want %.3f" % [c[0], "on" if c[1] else "after", c[2], got, c[3]]
	return ""
