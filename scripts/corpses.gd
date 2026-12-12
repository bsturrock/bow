class_name Corpses
extends Node3D

const MAX := 36

var world: PhysicsWorld
var list: Array = []
var on_pool: Callable


func make(parts_in: Array, scale: float, vel: Vector3, kind := "zombie") -> Ragdoll:
	var rd := Ragdoll.new()
	rd.kind = kind
	rd.on_pool = on_pool
	add_child(rd)
	rd.build(parts_in, scale, vel, world.material if world else null)
	list.append(rd)
	var standing: Array = list.filter(func(r: Variant) -> bool: return is_instance_valid(r) and (r as Ragdoll).sinking <= 0.0)
	if standing.size() > MAX:
		(standing[0] as Ragdoll).start_sink()
	return rd


func _process(_dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]) or (list[i] as Node).is_queued_for_deletion():
			list.remove_at(i)


func clear(centre: Vector2, r: float) -> Array[Vector3]:
	var gone: Array[Vector3] = []
	for item: Variant in list:
		if not is_instance_valid(item) or (item as Node).is_queued_for_deletion():
			continue
		var rd := item as Ragdoll
		var m := rd.main()
		if m.is_empty() or not is_instance_valid(m.body):
			continue
		var at := (m.body as Node3D).global_position
		if Vector2(at.x - centre.x, at.z - centre.y).length() < r:
			gone.append(at)
			rd.queue_free()
	return gone


func ray(p0: Vector3, p1: Vector3, ignore: Array = []) -> Dictionary:
	var best := {}
	var mid := (p0 + p1) * 0.5
	var reach := p0.distance_to(p1) * 0.5 + 2.5
	for item: Variant in list:
		if not is_instance_valid(item):
			continue
		var rd := item as Ragdoll
		if ignore.has(rd) or rd.sinking > 0.0:
			continue
		var m := rd.main()
		if not m.is_empty() and m.body and (m.body as Node3D).global_position.distance_to(mid) > reach:
			continue
		var r := rd.ray(p0, p1)
		if not r.is_empty() and (best.is_empty() or float(r.t) < float(best.t)):
			r.target = rd
			best = r
	return best
