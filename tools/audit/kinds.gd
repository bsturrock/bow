extends SceneTree
func _init() -> void:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var kinds := {}
	for p: Dictionary in b.pieces:
		var k := String(p.kind)
		if not kinds.has(k):
			kinds[k] = [0, p.keys()]
		kinds[k][0] += 1
	for k in kinds:
		print(k, " ", kinds[k][0], " ", kinds[k][1])
	print("colliders ", b.colliders.size(), " ", b.colliders[0])
	quit()
