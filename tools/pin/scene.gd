extends SceneTree

const SETTLE_FRAMES := 5
const DIGITS := 4
const LONG := 160
const SEED := 7
const WALL_CLOCK := ["perf", "_proc", "_cur_physics", "_frame_ms", "_perf_t"]

var out := ""


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at < 0 or at + 1 >= args.size():
		printerr("pin/scene.gd: need --out <file>")
		quit(1)
		return
	out = args[at + 1]
	seed(SEED)
	change_scene_to_file("res://game.tscn")
	for i in SETTLE_FRAMES:
		await process_frame
	var lines: PackedStringArray = []
	_walk(current_scene, "", lines)
	lines.sort()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("pinned %d lines to %s" % [lines.size(), out])
	quit(0)


func _walk(n: Node, parent: String, lines: PackedStringArray) -> void:
	var path := parent + "/" + _bare(n.name)
	var cls := n.get_class()
	var scr := n.get_script() as Script
	if scr:
		cls += ":" + (scr.resource_path.get_file() if scr.resource_path != "" else scr.get_global_name())
	lines.append("%s <%s>" % [path, cls])
	for p: Dictionary in n.get_property_list():
		var usage := int(p.usage)
		if not (usage & PROPERTY_USAGE_STORAGE or usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var key := String(p.name)
		if key in ["script", "owner", "unique_name_in_owner", "scene_file_path"] or key in WALL_CLOCK:
			continue
		lines.append("%s .%s = %s" % [path, key, _say(n.get(key), 0)])
	for c in n.get_children(true):
		_walk(c, path, lines)


func _bare(name: String) -> String:
	if not name.begins_with("@"):
		return name
	var parts := name.split("@", false)
	return "@" + (parts[0] if parts.size() > 0 else "")


func _say(v: Variant, depth: int) -> String:
	var s := _raw(v, depth)
	if s.length() > LONG:
		return "#%s(%d)" % [s.md5_text().substr(0, 12), s.length()]
	return s


func _raw(v: Variant, depth: int) -> String:
	match typeof(v):
		TYPE_FLOAT:
			return _num(v)
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_COLOR, TYPE_QUATERNION, TYPE_RECT2, TYPE_AABB, \
		TYPE_BASIS, TYPE_TRANSFORM2D, TYPE_TRANSFORM3D, TYPE_PLANE, TYPE_PROJECTION:
			return _floats(var_to_str(v))
		TYPE_OBJECT:
			return _thing(v, depth)
		TYPE_CALLABLE:
			var c: Callable = v
			return "Callable(%s)" % (c.get_method() if c.is_valid() and not c.is_custom() else "lambda")
		TYPE_SIGNAL:
			return "Signal"
		TYPE_ARRAY:
			var a: Array = v
			var parts: PackedStringArray = []
			for e in a:
				parts.append(_raw(e, depth + 1))
			return "[" + ", ".join(parts) + "]"
		TYPE_DICTIONARY:
			var d: Dictionary = v
			var parts: PackedStringArray = []
			for k in d:
				parts.append("%s: %s" % [_raw(k, depth + 1), _raw(d[k], depth + 1)])
			parts.sort()
			return "{" + ", ".join(parts) + "}"
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, \
		TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR4_ARRAY, TYPE_PACKED_COLOR_ARRAY:
			return _floats(var_to_str(v))
	return var_to_str(v)


func _thing(o: Object, depth: int) -> String:
	if o == null:
		return "null"
	if not is_instance_valid(o):
		return "freed"
	if o is Node:
		return "Node(%s)" % _bare((o as Node).name)
	if o is Resource:
		var r := o as Resource
		var path := r.resource_path
		if path != "" and not path.contains("::"):
			return "%s(%s)" % [r.get_class(), path]
		if depth < 2:
			return "%s%s" % [r.get_class(), _fields(r, depth)]
		return r.get_class()
	return o.get_class()


func _fields(r: Resource, depth: int) -> String:
	var parts: PackedStringArray = []
	for p: Dictionary in r.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_STORAGE):
			continue
		var key := String(p.name)
		if key.begins_with("resource_") or key == "script":
			continue
		parts.append("%s=%s" % [key, _raw(r.get(key), depth + 1)])
	return "{" + ", ".join(parts) + "}"


func _num(f: float) -> String:
	var s := String.num(snappedf(f, pow(10.0, -DIGITS)), DIGITS)
	return "0" if s == "-0" else s


func _floats(text: String) -> String:
	var re := RegEx.create_from_string("-?\\d+\\.\\d+(e-?\\d+)?|-?inf|nan")
	var res := ""
	var last := 0
	for m in re.search_all(text):
		res += text.substr(last, m.get_start() - last)
		var t := m.get_string()
		res += t if t.ends_with("inf") or t == "nan" else _num(t.to_float())
		last = m.get_end()
	return res + text.substr(last)
