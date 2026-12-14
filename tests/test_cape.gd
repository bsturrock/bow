extends RefCounted

const DT := 1.0 / 60.0

var meta: Dictionary


func setup() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/slice/meta.json"))


func _rig() -> HunterRig:
	var rig := HunterRig.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	rig.setup(Slice.load_glb(Slice.DIR + "hunter.glb"), meta.rig, float(meta.hunterLeg), meta.bow)
	rig.clips = ZombieClips.load_file("res://assets/anims/hunter_clips.json")
	return rig


func _go(rig: HunterRig, pl: Player, speed: float, secs: float, dt := DT) -> void:
	for i in roundi(secs / dt):
		pl.sprinting = speed > 4.0
		pl.step = Vector2(0, speed * dt)
		pl.pos.z += pl.step.y
		rig.pose(dt, pl)


func _trail(rig: HunterRig, pl: Player) -> float:
	return pl.pos.z - rig.cape.hem().z


func _mean_trail(rig: HunterRig, pl: Player, speed: float, dt := DT) -> float:
	var sum := 0.0
	for i in 20:
		_go(rig, pl, speed, 0.1, dt)
		sum += _trail(rig, pl)
	return sum / 20.0


func test_it_streams_further_back_the_faster_he_goes() -> String:
	var rig := _rig()
	var pl := Player.new()
	_go(rig, pl, 0.0, 2.0)
	var still := _trail(rig, pl)
	_go(rig, pl, 3.2, 2.0)
	var walk := _mean_trail(rig, pl, 3.2)
	_go(rig, pl, 5.6, 2.0)
	var sprint := _mean_trail(rig, pl, 5.6)
	rig.free()
	if still < 0.05 or still > 0.6:
		return "standing, the hem is %.2f m behind him" % still
	if walk < still + 0.1 or sprint < walk + 0.1:
		return "the hem trails %.2f m standing, %.2f walking, %.2f sprinting" % [still, walk, sprint]
	return ""


func test_it_swings_on_when_he_stops_then_hangs_still() -> String:
	var rig := _rig()
	var pl := Player.new()
	_go(rig, pl, 5.6, 2.0)
	var running := _trail(rig, pl)
	_go(rig, pl, 0.0, 0.4)
	var after := _trail(rig, pl)
	_go(rig, pl, 0.0, 3.0)
	var a := rig.cape.hem()
	_go(rig, pl, 0.0, 0.1)
	var drift := rig.cape.hem().distance_to(a) / 0.1
	rig.free()
	if after > running - 0.15:
		return "0.4 s after he stops the hem is still %.2f m back (%.2f running)" % [after, running]
	if drift > 0.15:
		return "3 s after he stops the hem still moves at %.2f m/s" % drift
	return ""


func test_it_lags_a_turn() -> String:
	var rig := _rig()
	var pl := Player.new()
	_go(rig, pl, 0.0, 1.0)
	pl.facing = PI / 2.0
	_go(rig, pl, 0.0, DT)
	var at_once := rig.cape.hem() - pl.pos
	_go(rig, pl, 0.0, 2.0)
	var settled := rig.cape.hem() - pl.pos
	rig.free()
	if absf(at_once.x) > 0.15:
		return "a frame after he turns the hem has already come round: %s" % at_once
	if settled.x > -0.05:
		return "two seconds after he turns the hem isn't behind him: %s" % settled
	return ""


func test_it_stays_above_the_floor_he_stands_on() -> String:
	for floor_y: float in [0.0, -4.0]:
		var rig := _rig()
		var pl := Player.new()
		pl.pos.y = floor_y
		for leg: Array in [[0.0, 0.5], [5.6, 1.0], [0.0, 0.5]]:
			_go(rig, pl, leg[0], leg[1])
		pl.alive = false
		_go(rig, pl, 0.0, 2.0)
		var low := INF
		for p in rig.cape.points():
			low = minf(low, p.y)
		rig.free()
		if low < floor_y:
			return "on a floor at %.1f the cape reaches %.3f" % [floor_y, low]
	return ""


func test_it_goes_with_him_when_he_is_put_somewhere_else() -> String:
	var rig := _rig()
	var pl := Player.new()
	_go(rig, pl, 0.0, 1.0)
	var was := rig.cape.hem() - pl.pos
	pl.pos = Vector3(60, -8, -40)
	_go(rig, pl, 0.0, DT)
	var now := rig.cape.hem() - pl.pos
	rig.free()
	return "" if now.distance_to(was) < 0.1 else "the hem was %s from him, after the jump %s" % [was, now]


func test_it_streams_alike_at_any_frame_rate() -> String:
	var trails: Array[float] = []
	for hz: float in [30.0, 60.0, 144.0, 265.0]:
		var rig := _rig()
		var pl := Player.new()
		_go(rig, pl, 5.6, 3.0, 1.0 / hz)
		trails.append(_mean_trail(rig, pl, 5.6, 1.0 / hz))
		rig.free()
	return "" if trails.max() - trails.min() < 0.15 else "sprinting at 30, 60, 144 and 265 fps the hem trails %s" % [trails]


func _turn_round(speed: float, hz: float, by: float, at: float, snaps: bool) -> Vector3:
	var rig := _rig()
	var pl := Player.new()
	var dt := 1.0 / hz
	_go(rig, pl, speed, at, dt)
	for i in roundi(2.5 / dt):
		pl.facing = by if snaps else lerp_angle(pl.facing, by, 1.0 - exp(-dt * 16.0))
		_go(rig, pl, 0.0, dt, dt)
	var hem := (rig.cape.hem() - pl.pos).rotated(Vector3.UP, -by)
	rig.free()
	return hem


func test_it_hangs_down_his_back_again_after_any_turn() -> String:
	for hz: float in [60.0, 265.0]:
		for speed: float in [0.0, 5.6]:
			for by: float in [PI * 0.8, PI, -PI * 0.7]:
				for snaps: bool in [false, true]:
					var hem := _turn_round(speed, hz, by, 1.5, snaps)
					if hem.z > -0.1 or hem.z < -0.45 or hem.y > 0.45:
						return "%d fps, %.1f m/s, turned %d degrees%s: his hem rests %.2f m ahead of him, %.2f up" % [hz, speed, rad_to_deg(by),
							" at once" if snaps else "", hem.z, hem.y]
	return ""


func test_it_never_tears_or_stretches_away() -> String:
	var rig := _rig()
	var pl := Player.new()
	var out := ""
	for i in 12:
		pl.facing = PI * (i % 2)
		_go(rig, pl, 5.6 * (1.0 if i % 2 == 0 else -1.0), 0.25)
		for p in rig.cape.points():
			if not p.is_finite() or p.distance_to(pl.pos + Vector3(0, 1.5, 0)) > 1.9:
				out = "on sharp turn %d a point of the cape is at %s, he's at %s" % [i, p, pl.pos]
	rig.free()
	return out
