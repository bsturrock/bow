extends RefCounted
## The zombies' voices: groans now and then from those in earshot, never a chorus (a gap between starts,
## a cap at once); a snarl when one starts a swing or gets very close, not again straight away.

const DT := 1.0 / 60.0


func _crowd(n: int, dist: float) -> Array:
	var out: Array = []
	for i in n:
		var z := Zombie.new()
		z.dist = dist
		out.append(z)
	return out


func _free(zs: Array) -> void:
	for z: Zombie in zs:
		z.free()


func _run(v: Voices, zs: Array, secs: float) -> void:
	for i in roundi(secs / DT):
		v.update(DT, zs)


func test_groans_come_from_earshot_and_never_in_chorus() -> String:
	var v := Voices.new()
	v.rng.seed = 3
	var near := _crowd(10, 10.0)
	_run(v, near, 30.0)
	var n := v.played.count("zombie_groan")
	var most := ceili(30.0 / Voices.LAST) * Voices.AT_ONCE
	var err := ""
	if n < 10 or n > most:
		err = "%d groans from ten zombies in 30 s (want 10-%d)" % [n, most]
	var far := _crowd(10, Voices.EARSHOT + 5.0)
	v.played.clear()
	_run(v, far, 30.0)
	if err == "" and not v.played.is_empty():
		err = "%d voices from out of earshot" % v.played.size()
	_free(near)
	_free(far)
	return err


func test_a_swing_or_coming_close_snarls() -> String:
	var v := Voices.new()
	var zs := _crowd(1, 8.0)
	var z: Zombie = zs[0]
	_run(v, zs, 0.2)
	v.played.clear()
	z.atk = 0.0                 # the swing starts
	_run(v, zs, DT)
	var err := "" if v.played == ["zombie_aggro"] else "a swing: %s" % [v.played]
	z.atk = -1.0
	z.dist = 1.5                # and it's right on him
	_run(v, zs, 1.0)
	if err == "" and v.played.count("zombie_aggro") != 1:
		err = "snarled again within a second: %s" % [v.played]
	_run(v, zs, Voices.AGGRO_EVERY.y + 0.5)
	if err == "" and v.played.count("zombie_aggro") < 2:
		err = "close and never snarled again: %s" % [v.played]
	_free(zs)
	return err
