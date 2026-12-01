extends SceneTree
## Headless test runner: `godot --headless --path . -s res://tests/run.gd [-- name_filter]`
## Loads every res://tests/test_*.gd, calls each method named test_*; a test fails by returning a
## non-empty String. Exit code = number of failures. A test may `await` (e.g. physics frames); run with
## `--fixed-fps 60` so simulated time doesn't wait on the wall clock. Optional setup() / teardown() run
## once per file around its tests.

## Counts script errors: a test typed `-> String` that crashes returns "" (its type's default), which
## would read as a pass, so any script error during a test fails it.
class ErrorCount extends Logger:
	var n := 0
	var lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			lock.lock()
			n += 1
			lock.unlock()


var errors := ErrorCount.new()


func _initialize() -> void:
	OS.add_logger(errors)
	# run once the tree is live, so tests can add nodes to root and use the viewport
	process_frame.connect(_run_all, CONNECT_ONE_SHOT)


func _run_all() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var fails := 0
	var count := 0
	var dir := DirAccess.open("res://tests")
	var files: Array = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			fails += 1
			count += 1
			print("FAIL ", f, " · does not compile")
			continue
		var names: Array = []
		for m in script.get_script_method_list():
			var name: String = m.name
			if name.begins_with("test_") and (filter == "" or name.contains(filter) or f.contains(filter)):
				names.append(name)
		if names.is_empty():
			continue
		var inst: Object = script.new()
		if inst.has_method("setup"):
			inst.setup()
		for name: String in names:
			count += 1
			var before := root.get_children()
			var errs := errors.n
			var res = await inst.call(name)
			if errors.n > errs and res is String and res == "":
				res = null  # it crashed
			for n in root.get_children():  # whatever a test left in the tree (e.g. ragdolls) goes
				if not before.has(n) and not n.is_queued_for_deletion():
					n.queue_free()
			await process_frame
			if not (res is String) or res != "":
				fails += 1
				print("FAIL ", f.get_basename(), ".", name, " · ", res if res is String else "crashed (see error above)")
			else:
				print("PASS ", f.get_basename(), ".", name)
		if inst.has_method("teardown"):
			inst.teardown()
	print("%d/%d passed" % [count - fails, count])
	quit(fails)
