extends RefCounted
## Props modelled in Forma (tools/forma -> assets/models): each glb reads, is closed and faces out, and stands
## where its piece is (MapMeshes._model).


func test_every_model_reads_closed_and_facing_out() -> String:
	for f in DirAccess.get_files_at("res://assets/models"):
		if not f.ends_with(".glb"):
			continue
		var m := MapMeshes.model(f.get_basename())
		var tris: Array = m.tris
		if tris.size() < 12:
			return "%s: %d triangles" % [f, tris.size()]
		var box: AABB = m.box
		var vol := 0.0   # signed, by the divergence theorem: positive if the faces turn out (Godot's clockwise front)
		for t: Array in tris:
			var a: Vector3 = (t[0] as Vector3) - box.get_center()
			vol += a.dot(((t[2] as Vector3) - box.get_center()).cross((t[1] as Vector3) - box.get_center())) / 6.0
		var fill := vol / (box.size.x * box.size.y * box.size.z)
		if fill < 0.5 or fill > 1.0:
			return "%s: volume %.3f of its box %s (%.2f): inside out or open" % [f, vol, box.size, fill]
		if (box.position.y) > 0.01 or box.position.y < -0.01:
			return "%s: its foot at y %.2f, not 0" % [f, box.position.y]
	return ""


func test_headstones_stand_in_their_pieces() -> String:
	var b := MapBuilder.build(MapLayout.load_file("res://assets/maps/hallowmere.json"))
	var stones: Array = b.pieces.filter(func(p: Dictionary) -> bool: return String(p.kind) == "headstone")
	if stones.is_empty():
		return "no headstones"
	var mm := MapMeshes.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Dictionary = stones[0]
	mm._model(st, "headstone_round", p.rect, float(p.y0), float(p.h), Color(p.color))
	var box := st.commit().get_aabb()
	mm.root.free()
	var r: Array = p.rect
	var want := AABB(Vector3(float(r[0]), float(p.y0), float(r[1])), Vector3(float(r[2]) - float(r[0]), float(p.h), float(r[3]) - float(r[1])))
	if box.position.distance_to(want.position) > 0.01 or box.size.distance_to(want.size) > 0.01:
		return "stands in %s, its piece is %s" % [box, want]
	return ""
