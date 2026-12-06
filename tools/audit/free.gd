extends SceneTree
## Clear spots (r) in a rect: godot -s res://tools/audit/free.gd -- x0 z0 x1 z1 r
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var grid := b.full_grid()
	var r := float(a[4])
	var line := ""
	var z := float(a[1])
	while z <= float(a[3]):
		line = "%6.1f " % z
		var x := float(a[0])
		while x <= float(a[2]):
			line += "." if grid.is_clear(x, z, r) else "#"
			x += 0.5
		print(line)
		z += 0.5
	quit()
