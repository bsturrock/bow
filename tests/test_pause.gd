extends RefCounted
## The pause menu (2026-12-03): Esc stops the tree and opens it; Esc or Resume closes it.


func test_pauses_and_resumes() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var m := PauseMenu.new()
	tree.root.add_child(m)
	m.show_menu()
	var was := tree.paused and m.visible
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	m._unhandled_input(esc)
	var after := tree.paused or m.visible
	tree.paused = false
	m.free()
	return "" if was and not after else "paused %s, still %s" % [was, after]
