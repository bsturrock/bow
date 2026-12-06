extends SceneTree
## Pieces near a point: godot --headless --path . -s res://tools/audit/near.gd -- x z [r]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var c := Vector2(float(a[0]), float(a[1]))
	var r := float(a[2]) if a.size() > 2 else 2.0
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var au: Object = load("res://tools/audit/audit.gd").new() if false else null
	for p: Dictionary in b.pieces:
		if p.kind in ["ground", "tuft", "floorseam"]:
			continue
		var at := Vector2.INF
		if p.has("rect"):
			at = Vector2((float(p.rect[0]) + float(p.rect[2])) / 2.0, (float(p.rect[1]) + float(p.rect[3])) / 2.0)
		elif p.has("at"):
			at = Vector2(float(p.at[0]), float(p.at[2])) if (p.at is Array and p.at.size() == 3) else (Vector2(p.at.x, p.at.z) if p.at is Vector3 else Vector2(float(p.at[0]), float(p.at[1])))
		if at.distance_to(c) < r:
			var d := p.duplicate()
			d.erase("group")
			print(p.group, " ", JSON.stringify(d).left(170))
	quit()
