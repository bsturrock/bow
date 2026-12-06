extends SceneTree
## Where each quest thing is (the built map's `quest`): keys and their points, for the narrative map.
func _init() -> void:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	for j: Dictionary in b.quest.journals:
		print("J ", j.line, " ", j.at)
	for k: String in b.quest:
		var v: Variant = b.quest[k]
		print(k, ": ", _short(v))
	quit()

func _short(v: Variant, depth := 0) -> String:
	if v is Dictionary:
		var out := []
		for k in v:
			if depth < 2:
				out.append("%s=%s" % [k, _short(v[k], depth + 1)])
		return "{" + ", ".join(out) + "}"
	if v is Array:
		if v.size() > 6:
			return "[%d items: %s ...]" % [v.size(), _short(v[0], depth + 1)]
		return "[" + ", ".join(v.map(func(x: Variant) -> String: return _short(x, depth + 1))) + "]"
	if v is Vector3:
		return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z]
	if v is Vector2:
		return "(%.1f,%.1f)" % [v.x, v.y]
	if v is float:
		return "%.2f" % v
	return str(v).left(40)
