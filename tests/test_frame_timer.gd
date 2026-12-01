extends RefCounted
## FrameTimer's bookkeeping, fed made-up timestamps (µs) so nothing depends on the clock.


func test_splits_physics_and_process() -> String:
	var t := FrameTimer.new()
	t.physics_tick(1000)
	t.physics_tick(3000)          # a second tick in the same frame counts toward the same physics
	t.process_start(5000)
	t.pre_draw(9000)
	var err := ""
	if t.frames != 1 or t.ticks != 2:
		err = "frames %d ticks %d" % [t.frames, t.ticks]
	elif not is_equal_approx(t.last.physics, 4.0) or not is_equal_approx(t.last.process, 4.0):
		err = "frame 1: physics %.2f process %.2f" % [t.last.physics, t.last.process]
	elif t.smooth != t.last:
		err = "the first frame doesn't seed the readout"
	t.free()
	return err


func test_frame_without_a_tick_has_no_physics() -> String:
	var t := FrameTimer.new()
	t.physics_tick(0)
	t.process_start(2000)
	t.pre_draw(3000)
	t.process_start(10000)         # next frame: no tick before it
	t.pre_draw(11000)
	var err := ""
	if not is_equal_approx(t.last.physics, 0.0) or not is_equal_approx(t.last.process, 1.0):
		err = "frame 2: physics %.2f process %.2f" % [t.last.physics, t.last.process]
	elif not is_equal_approx(t.smooth.physics, 1.8):   # 2.0 eased toward 0.0 by a tenth
		err = "smoothed physics %.2f" % t.smooth.physics
	t.free()
	return err


func test_draw_without_a_process_start_is_ignored() -> String:
	var t := FrameTimer.new()
	t.pre_draw(5000)               # the timer joined mid-frame
	var err := "" if t.frames == 0 else "counted a frame it didn't see start"
	t.free()
	return err


func test_times_real_frames_in_the_tree() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var t := FrameTimer.new()
	tree.root.add_child(t)
	for i in 4:
		await tree.process_frame
	var err := ""
	if t.ticks == 0:
		err = "saw no physics ticks"
	tree.root.remove_child(t)    # disconnects from the engine signals
	if err == "" and (not tree.physics_frame.get_connections().all(func(c: Dictionary) -> bool: return c.callable.get_object() != t)
			or RenderingServer.frame_pre_draw.is_connected(t._on_pre_draw)):
		err = "still connected after leaving the tree"
	t.free()
	return err
