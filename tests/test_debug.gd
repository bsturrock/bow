extends RefCounted
## The debug panel (generic: toggles, actions, readout) on its own.


func test_toggle_follows_and_sets() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var p := DebugPanel.new()
	root.add_child(p)
	var state := { "on": false }
	var b := p.toggle("God mode", func() -> bool: return state.on, func(on: bool) -> void: state.on = on)
	var err := ""
	b.button_pressed = true          # a click
	if not state.on:
		err = "click didn't set it"
	state.on = false                 # flipped elsewhere (a key)
	p.refresh()
	if err == "" and b.button_pressed:
		err = "refresh didn't follow the game"
	root.remove_child(p)
	p.free()
	return err


func test_action_and_hit_area() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var p := DebugPanel.new()
	root.add_child(p)
	var hits := [0]
	var b := p.action("Kill all", func() -> void: hits[0] += 1)
	b.pressed.emit()
	var err := "" if hits[0] == 1 else "action ran %d times" % hits[0]
	if err == "" and p.has_point(Vector2(30, 160)):
		err = "closed panel takes clicks"
	p.open()
	if err == "" and not p.has_point(Vector2(30, 160)):
		err = "open panel lets clicks through to the bow"
	if err == "" and p.has_point(Vector2(900, 160)):
		err = "panel claims the whole screen"
	root.remove_child(p)
	p.free()
	return err
