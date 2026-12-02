extends RefCounted
## Sfx: every cue has its takes, arrow events map to the right impact, footsteps keep a stride.


func _sfx() -> Sfx:
	var s := Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(s)
	return s


func test_every_cue_loads() -> String:
	var s := _sfx()
	for cue: String in Sfx.CUES:
		var want: int = Sfx.CUES[cue].files.size()
		if s.streams[cue].size() != want:
			return "%s: %d of %d takes loaded" % [cue, s.streams[cue].size(), want]
	return ""


func test_arrow_events_pick_impact_by_surface() -> String:
	var s := _sfx()
	s.arrow_events([
		{ "kind": "stick", "surface": "flesh", "point": Vector3.ZERO },
		{ "kind": "pass", "surface": "flesh", "point": Vector3.ZERO },
		{ "kind": "stick", "surface": "wood", "point": Vector3.ZERO },
		{ "kind": "bounce", "surface": "stone", "point": Vector3.ZERO },
		{ "kind": "stick", "surface": "metal", "point": Vector3.ZERO },
		{ "kind": "stick", "surface": "earth", "point": Vector3.ZERO },
		{ "kind": "stick", "surface": "jelly", "point": Vector3.ZERO },
	])
	var want := ["hit_flesh", "hit_flesh", "hit_wood", "hit_stone", "hit_metal", "hit_earth", "hit_earth"]
	return "" if s.played == want else "played %s" % [s.played]


func test_shoot_plays_string_and_flight_on_the_arrow() -> String:
	var s := _sfx()
	var arrow := Node3D.new()
	s.add_child(arrow)
	s.shoot(Vector3.ZERO, { "node": arrow })
	if s.played != ["shoot", "flight"]:
		return "played %s" % [s.played]
	return "" if arrow.get_child_count() == 1 else "flight not riding the arrow"


func test_footsteps_every_stride_on_the_floor_surface() -> String:
	var s := _sfx()
	var floor := func(p: Vector3) -> String: return "stone" if p.x > 5.0 else "earth"
	var p := Vector3.ZERO
	for i in 100:  # 10 m walked in 0.1 m frames
		p.x += 0.1
		s.footsteps(p, false, true, floor)
	var earth := s.played.count("step_earth")
	var stone := s.played.count("step_stone")
	var want := int(10.0 / Sfx.STRIDE_WALK)
	if earth + stone < want - 1 or earth + stone > want:
		return "%d steps over 10 m, want about %d" % [earth + stone, want]
	if earth == 0 or stone == 0:
		return "surfaces not followed: earth %d stone %d" % [earth, stone]
	s.played.clear()
	s.footsteps(p + Vector3(30, 0, 0), false, true, floor)  # teleport
	s.footsteps(p + Vector3(30, 0, 0), false, false, floor)  # dead
	return "" if s.played.is_empty() else "stepped on teleport/death"


func test_never_same_take_twice_in_a_row() -> String:
	var s := _sfx()
	var prev := -1
	for i in 40:
		s.play("step_earth", Vector3.ZERO)
		if s.last_take.step_earth == prev:
			return "take %d repeated" % prev
		prev = s.last_take.step_earth
	return ""


func test_layered_cue_plays_its_partner() -> String:
	var s := _sfx()
	s.play("blast", Vector3.ZERO)
	return "" if s.played == ["blast", "explosion"] else "played %s" % [s.played]


func test_perked_impacts_lay_the_element_over_the_hit() -> String:
	var s := _sfx()
	s.arrow_events([
		{ "kind": "stick", "surface": "flesh", "point": Vector3.ZERO, "layers": ["burn"] },
		{ "kind": "stick", "surface": "earth", "point": Vector3.ZERO, "layers": ["chill", "shock"] },
	])
	var want := ["hit_flesh", "ignite", "hit_earth", "freeze", "zap"]
	return "" if s.played == want else "played %s" % [s.played]
