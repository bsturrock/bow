extends SceneTree
## Headless test runner: `godot --headless --path . -s res://tests/run.gd [-- name_filter]`
## Loads every res://tests/test_*.gd, calls each method named test_*; a test fails by returning a
## non-empty String. Exit code = number of failures.

func _init() -> void:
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
		var inst: Object = script.new()
		if inst.has_method("setup"):
			inst.setup()
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_") or (filter != "" and not name.contains(filter) and not f.contains(filter)):
				continue
			count += 1
			var res = inst.call(name)
			if res is String and res != "":
				fails += 1
				print("FAIL ", f.get_basename(), ".", name, " · ", res)
			else:
				print("PASS ", f.get_basename(), ".", name)
	print("%d/%d passed" % [count - fails, count])
	quit(fails)
