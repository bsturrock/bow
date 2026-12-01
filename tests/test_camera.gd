extends RefCounted
## IsoCamera: cursor-to-ground projection and the aim lead.


func _cam() -> IsoCamera:
	var cam := IsoCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(cam)
	cam.snap(Vector3(4, 0, 18))
	return cam


func test_centre_of_screen_hits_look_point() -> String:
	var cam := _cam()
	var centre := cam.get_viewport().get_visible_rect().size * 0.5
	var p := cam.cursor_on_plane(centre, 1.15)
	var look := Vector3(4, IsoCamera.LOOK_Y, 18)
	var d := cam.global_transform.basis.z  # back toward the camera
	var want := look + d * ((1.15 - IsoCamera.LOOK_Y) / d.y)
	cam.queue_free()
	return "" if p.distance_to(want) < 1e-3 else "got %s want %s" % [p, want]


func test_round_trip() -> String:
	var cam := _cam()
	var w := Vector3(9.5, 1.15, 12.25)
	var s := cam.unproject_position(w)
	var back := cam.cursor_on_plane(s, 1.15)
	cam.queue_free()
	return "" if back.distance_to(w) < 0.01 else "%s -> %s -> %s" % [w, s, back]


func test_lead_toward_cursor_when_aiming() -> String:
	var cam := _cam()
	var focus := Vector3(4, 0, 18)
	for i in 600:
		cam.follow(1.0 / 60.0, focus, focus + Vector3(20, 0, 0), 1.0)
	var lead := cam.target.x - focus.x
	cam.queue_free()
	# min(20, 26) * 0.55 = 11
	if absf(lead - 11.0) > 0.05:
		return "lead %f" % lead
	return "" if absf(cam.zoom - 1.14) < 0.01 else "zoom %f" % cam.zoom
