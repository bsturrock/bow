extends SceneTree

class ErrorCount extends Logger:
	var n := 0
	var lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			lock.lock()
			n += 1
			lock.unlock()


const KEYS := {
	"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D, "E": KEY_E, "F": KEY_F, "Q": KEY_Q, "N": KEY_N,
	"R": KEY_R, "X": KEY_X, "I": KEY_I, "1": KEY_1, "2": KEY_2, "3": KEY_3, "4": KEY_4, "5": KEY_5, "6": KEY_6,
	"SHIFT": KEY_SHIFT, "ESCAPE": KEY_ESCAPE, "ENTER": KEY_ENTER, "BACKTICK": KEY_QUOTELEFT,
	"UP": KEY_UP, "DOWN": KEY_DOWN, "LEFT": KEY_LEFT, "RIGHT": KEY_RIGHT,
}
const AXIS_KEY_FROM := 0.38
const STUCK_WINDOW := 1.5
const STUCK_MIN_MOVE := 0.3
const FILM_SIZE := [480, 320]

var errors := ErrorCount.new()
var game: Node
var out := ""
var log_lines: PackedStringArray = []
var expectations := 0
var failures: Array = []
var held: Dictionary = {}
var mouse := Vector2.ZERO
var clock := 0.0
var aborted := ""


func _initialize() -> void:
	OS.add_logger(errors)
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var journey_path := _arg(args, "--journey")
	out = _arg(args, "--out")
	if journey_path == "" or out == "":
		printerr("drive.gd: need --journey <file.json> and --out <dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(journey_path))
	if not (parsed is Dictionary) or not (parsed.get("steps") is Array):
		printerr("drive.gd: %s is not a journey ({\"steps\": [...]})" % journey_path)
		quit(1)
		return
	var journey: Dictionary = parsed
	_log("journey %s (%s)" % [journey_path.get_file(), String(journey.get("feature", "?"))])
	_log("display %s, commit %s" % [DisplayServer.get_name(), _commit()])
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	change_scene_to_file("res://game.tscn")
	await process_frame
	await process_frame
	game = current_scene
	if game == null:
		_finish("game.tscn did not load")
		return
	await _wait_for(func() -> bool: return game.get("player") != null and game.get("hud") != null, 20.0)
	await _frames(30)
	var deadline := float(journey.get("timeout", 180.0))
	for step: Dictionary in journey.steps:
		if aborted != "":
			break
		if clock > deadline:
			aborted = "journey timed out after %.0f s" % deadline
			break
		await _run(step)
	_release_all()
	_finish(aborted)


func _run(step: Dictionary) -> void:
	var what := String(step.get("do", ""))
	var label := String(step.get("label", ""))
	_log("· %s %s" % [what, label if label != "" else JSON.stringify(step)])
	match what:
		"wait":
			await _secs(float(step.secs))
		"wait_until":
			var expr := String(step.expr)
			var ok: bool = await _wait_for(func() -> bool: return _holds(expr), float(step.get("timeout", 10.0)))
			if not ok:
				_fail(step, "still false after %.1f s: %s" % [float(step.get("timeout", 10.0)), expr])
		"expect":
			expectations += 1
			if _holds(String(step.expr)):
				_log("  ok: %s" % step.expr)
			else:
				_fail(step, "%s was %s" % [step.expr, _eval(String(step.expr))])
		"steady":
			expectations += 1
			await _steady(step)
		"note":
			_log("  %s = %s" % [step.expr, _eval(String(step.expr))])
		"stage":
			_log("  STAGED (not proof): %s" % step.expr)
			_eval(String(step.expr))
		"press":
			await _tap(String(step.key))
		"hold":
			for k: String in step.keys:
				_key(k, true)
			await _secs(float(step.secs))
			for k: String in step.keys:
				_key(k, false)
		"walk_to":
			var to: Vector3 = _eval(String(step.expr)) if step.has("expr") else Vector3(float(step.x), 0, float(step.z))
			await _walk_to(Vector2(to.x, to.z), float(step.get("within", 0.6)),
				float(step.get("timeout", 20.0)), bool(step.get("sprint", false)))
		"aim_at":
			await _aim_at(_world_point(step))
		"fire_until":
			await _fire_until(step)
		"click":
			await _click(int(step.get("button", MOUSE_BUTTON_LEFT)), _screen_point(step))
		"mouse_down":
			await _button(int(step.button), true, mouse)
		"mouse_up":
			await _button(int(step.button), false, mouse)
		"click_button":
			await _click_button(String(step.text))
		"shot":
			await _shot(String(step.name))
		"film":
			await _film(step)
		_:
			_fail(step, "unknown step '%s'" % what)


func _fail(step: Dictionary, why: String) -> void:
	var label := String(step.get("label", step.get("do", "")))
	failures.append("%s: %s" % [label, why])
	_log("  FAIL %s: %s" % [label, why])
	if bool(step.get("fatal", true)):
		aborted = "stopped at '%s'" % label


func _eval(expr: String) -> Variant:
	var e := Expression.new()
	if e.parse(expr) != OK:
		_log("  bad expression '%s': %s" % [expr, e.get_error_text()])
		return null
	var v = e.execute([], game, false)
	if e.has_execute_failed():
		_log("  '%s' failed: %s" % [expr, e.get_error_text()])
		return null
	return v


func _holds(expr: String) -> bool:
	var v = _eval(expr)
	return v is bool and v


func _key(name: String, down: bool, repeat := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEYS[name.to_upper()]
	ev.physical_keycode = ev.keycode
	ev.pressed = down
	ev.echo = repeat
	Input.parse_input_event(ev)
	if down:
		held[name.to_upper()] = true
	else:
		held.erase(name.to_upper())


func _tap(name: String) -> void:
	_key(name, true)
	await _frames(2)
	_key(name, false)
	await _frames(2)


## A window that loses focus has its keys released by the engine, so held keys are pressed again each frame.
func _reassert_held() -> void:
	for k: String in held.keys():
		_key(k, true, true)


func _release_all() -> void:
	for k: String in held.keys():
		_key(k, false)


func _move_mouse(to: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = to - mouse
	ev.position = to
	ev.global_position = to
	mouse = to
	Input.parse_input_event(ev)
	# In a window the game polls the OS cursor (aim, on-panel checks), not the last event's position.
	if DisplayServer.get_name() != "headless":
		Input.warp_mouse(to)


func _click(button: int, at: Vector2) -> void:
	_move_mouse(at)
	await _frames(2)
	for down: bool in [true, false]:
		await _button(button, down, at)


func _button(button: int, down: bool, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button as MouseButton
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	ev.button_mask = (1 << (button - 1)) if down else 0
	Input.parse_input_event(ev)
	await _frames(2)


func _steady(step: Dictionary) -> void:
	var end := clock + float(step.secs)
	var low := INF
	var high := -INF
	while clock < end:
		var v := float(_eval(String(step.expr)))
		low = minf(low, v)
		high = maxf(high, v)
		await _frames(1)
	if high - low <= float(step.within):
		_log("  ok: %s stayed between %.3f and %.3f" % [step.expr, low, high])
	else:
		_fail(step, "%s went from %.3f to %.3f" % [step.expr, low, high])


func _screen_point(step: Dictionary) -> Vector2:
	if step.has("world"):
		var w: Array = step.world
		return game.cam.unproject_position(Vector3(float(w[0]), float(w[1]), float(w[2])))
	return Vector2(float(step.get("x", 0)), float(step.get("y", 0)))


func _click_button(text: String) -> void:
	var b := _find_button(root, text)
	if b == null or not b.is_visible_in_tree():
		_fail({ "label": "click_button " + text }, "no visible button starting '%s'" % text)
		return
	var scroll := b.get_parent()
	while scroll != null and not (scroll is ScrollContainer):
		scroll = scroll.get_parent()
	if scroll:
		(scroll as ScrollContainer).ensure_control_visible(b)
		await _frames(2)
	await _click(MOUSE_BUTTON_LEFT, b.get_global_rect().get_center())


func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text.begins_with(text):
		return n
	for c in n.get_children():
		var f := _find_button(c, text)
		if f:
			return f
	return null


func _world_point(step: Dictionary) -> Vector3:
	if step.has("expr"):
		return _eval(String(step.expr))
	return Vector3(float(step.x), float(step.get("y", 1.0)), float(step.z))


func _fire_until(step: Dictionary) -> void:
	var end := clock + float(step.get("timeout", 20.0))
	var shots := 0
	while not _holds(String(step.until)):
		if clock > end:
			_fail(step, "%s still false after %d clicks" % [step.until, shots])
			return
		var aim = _eval(String(step.aim))
		if aim is Vector3:
			await _click(MOUSE_BUTTON_LEFT, game.cam.unproject_position(aim))
			shots += 1
		await _secs(float(step.get("every", 0.5)))
	_log("  %d clicks" % shots)


func _aim_at(world: Vector3) -> void:
	_move_mouse(game.cam.unproject_position(world))
	await _frames(3)


func _walk_to(target: Vector2, within: float, timeout: float, sprint: bool) -> void:
	var start := clock
	var last_pos := _here()
	var last_t := clock
	if sprint:
		_key("SHIFT", true)
	while true:
		var here := _here()
		var to := target - here
		if to.length() <= within:
			break
		if clock - start > timeout:
			_fail({ "label": "walk_to %s" % target }, "timed out at %s, %.1f m short" % [here, to.length()])
			break
		if clock - last_t > STUCK_WINDOW:
			if here.distance_to(last_pos) < STUCK_MIN_MOVE:
				_fail({ "label": "walk_to %s" % target }, "stuck at %s, %.1f m short" % [here, to.length()])
				break
			last_pos = here
			last_t = clock
		var cam: Camera3D = game.cam
		var right := cam.global_transform.basis.x
		var fwd := -cam.global_transform.basis.z
		var d := Vector3(to.x, 0, to.y).normalized()
		var screen := Vector2(d.dot(Vector3(right.x, 0, right.z).normalized()), -d.dot(Vector3(fwd.x, 0, fwd.z).normalized()))
		for pair: Array in [["D", screen.x > AXIS_KEY_FROM], ["A", screen.x < -AXIS_KEY_FROM],
				["S", screen.y > AXIS_KEY_FROM], ["W", screen.y < -AXIS_KEY_FROM]]:
			if pair[1]:
				_key(pair[0], true)
			elif held.has(pair[0]):
				_key(pair[0], false)
		_reassert_held()
		await _frames(1)
	for k: String in ["W", "A", "S", "D", "SHIFT"]:
		if held.has(k):
			_key(k, false)
	await _frames(2)


func _here() -> Vector2:
	var p: Vector3 = game.player.pos
	return Vector2(p.x, p.z)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		_log("  shot %s skipped (headless)" % name)
		return
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [out, name]
	root.get_texture().get_image().save_png(path)
	_log("  shot %s" % path)


func _film(step: Dictionary) -> void:
	var n := int(step.get("frames", 12))
	var cols := int(step.get("cols", 4))
	var size := Vector2i(int(step.get("size", FILM_SIZE)[0]), int(step.get("size", FILM_SIZE)[1]))
	var seen := DisplayServer.get_name() != "headless"
	var sheet := Image.create_empty(size.x * cols, size.y * ceili(float(n) / cols), false, Image.FORMAT_RGB8)
	for k: String in step.get("keys", []):
		_key(k, true)
	for i in n:
		if seen:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var on := Vector2i(game.cam.unproject_position(_world_point(step) if step.has("expr") or step.has("x") else game.player.pos))
			sheet.blit_rect(img, Rect2i((on - size / 2).clamp(Vector2i.ZERO, img.get_size() - size), size), Vector2i(i % cols, i / cols) * size)
		await _secs(float(step.get("every", 0.1)))
	for k: String in step.get("keys", []):
		_key(k, false)
	if seen:
		var path := "%s/%s.png" % [out, step.name]
		sheet.save_png(path)
		_log("  film %s" % path)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		clock += root.get_process_delta_time()
		_reassert_held()


func _secs(t: float) -> void:
	var end := clock + t
	while clock < end:
		await _frames(1)


func _wait_for(cond: Callable, timeout: float) -> bool:
	var end := clock + timeout
	while clock < end:
		if cond.call():
			return true
		await _frames(1)
	return bool(cond.call())


func _log(s: String) -> void:
	var line := "[%6.2f] %s" % [clock, s]
	print(line)
	log_lines.append(line)


func _commit() -> String:
	var o: Array = []
	OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short", "HEAD"], o)
	return String(o[0]).strip_edges() if not o.is_empty() else "?"


func _finish(abort: String) -> void:
	var fails := failures.size() + errors.n + (1 if abort != "" else 0)
	_log("%d expectations, %d failures, %d script errors%s" % [expectations, failures.size(), errors.n,
		", ABORTED: " + abort if abort != "" else ""])
	_log("RESULT %s" % ("PASS" if fails == 0 else "FAIL"))
	var f := FileAccess.open(out + "/journey.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	var r := FileAccess.open(out + "/result.json", FileAccess.WRITE)
	r.store_string(JSON.stringify({ "pass": fails == 0, "expectations": expectations, "failures": failures,
		"script_errors": errors.n, "aborted": abort, "display": DisplayServer.get_name(), "commit": _commit() }, "  "))
	r.close()
	if game:
		game.queue_free()
		await _frames(3)
	quit(fails)


func _arg(args: PackedStringArray, flag: String) -> String:
	var i := args.find(flag)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""
