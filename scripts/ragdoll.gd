class_name Ragdoll
extends Node3D

const GRAVITY := 16.0
const MAX_SPEED := 16.0
const MAX_SPIN := 30.0
const SINK_SPEED := 0.5
const SINK_TIME := 2.6
const PIN_PULL := 0.8

var kind := "zombie"
var parts: Array = []
var by_name := {}
var age := 0.0
var sinking := 0.0
var pooled := false
var pins: Array = []
var pin_ids := 0
var on_pool: Callable
const FLOAT_DEPTH := 0.05
const BUOY := 2.2
const WATER_DRAG := 2.5
const WATER_SPIN := 1.6
static var on_splash: Callable
var wet := false
var _bob := randf() * TAU
var _mat: PhysicsMaterial


func build(parts_in: Array, scale: float, vel: Vector3, world_mat: PhysicsMaterial = null) -> Ragdoll:
	_mat = world_mat
	for p: Dictionary in parts_in:
		var def: Dictionary = p.def
		var mesh: MeshInstance3D = p.mesh
		var gt := mesh.global_transform
		var size := Vector3(def.size[0], def.size[1], def.size[2]) * scale
		var b := RigidBody3D.new()
		b.collision_layer = PhysicsWorld.LAYER_BODY
		b.collision_mask = PhysicsWorld.LAYER_WORLD | PhysicsWorld.LAYER_BODY | PhysicsWorld.LAYER_GROUND
		b.mass = float(def.get("mass", 1.0)) * scale * scale
		b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		b.linear_damp = 0.04
		b.angular_damp = 0.22
		b.gravity_scale = GRAVITY / float(ProjectSettings.get_setting("physics/3d/default_gravity"))
		b.continuous_cd = true
		b.can_sleep = true
		if _mat:
			b.physics_material_override = _mat
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		b.add_child(cs)
		add_child(b)
		b.global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
		b.linear_velocity = vel
		mesh.reparent(b, true)
		var rec := { "name": p.name, "def": def, "mesh": mesh, "body": b, "joint": null, "parent": p.get("parent", ""),
			"half": size * 0.5 / scale, "destroyed": false, "severed": false, "children": [] }
		parts.append(rec)
		by_name[p.name] = rec
	for i in parts.size():
		var rec: Dictionary = parts[i]
		var par: Dictionary = by_name.get(rec.parent, {})
		if par.is_empty():
			continue
		par.children.append(rec.name)
		var jp: Vector3 = parts_in[i].joint
		var dir: Vector3 = (rec.body as RigidBody3D).global_position - jp
		dir = dir.normalized() if dir.length() > 1e-4 else Vector3.DOWN
		var j := ConeTwistJoint3D.new()
		add_child(j)
		j.global_transform = Transform3D(_basis_x(dir), jp)
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, float(rec.def.get("cone", 0.9)))
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, float(rec.def.get("twist", 0.4)))
		j.node_a = j.get_path_to(par.body)
		j.node_b = j.get_path_to(rec.body)
		rec.joint = j
		rec.anchor_a = (par.body as Node3D).global_transform.affine_inverse() * jp
		rec.anchor_b = (rec.body as Node3D).global_transform.affine_inverse() * jp
	return self


func joint_gap(nm: String) -> float:
	var p := part(nm)
	if p.is_empty() or p.joint == null or p.destroyed:
		return -1.0
	var par := part(p.parent)
	var a: Vector3 = (par.body as Node3D).global_transform * (p.anchor_a as Vector3)
	var b: Vector3 = (p.body as Node3D).global_transform * (p.anchor_b as Vector3)
	return a.distance_to(b)


static func _basis_x(x: Vector3) -> Basis:
	var up := Vector3.UP if absf(x.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var z := x.cross(up).normalized()
	return Basis(x, z.cross(x).normalized(), z)


func main() -> Dictionary:
	return parts[0] if not parts.is_empty() else {}


func part(nm: String) -> Dictionary:
	return by_name.get(nm, {})


func bodies() -> Array:
	var out: Array = []
	for p in parts:
		if not p.destroyed and p.body:
			out.append(p.body)
	return out


func add_velocity(v: Vector3) -> void:
	for b: RigidBody3D in bodies():
		b.linear_velocity += v
		_cap(b)


func impulse(nm: String, j: Vector3, at: Vector3) -> void:
	var p := part(nm)
	if p.is_empty() or p.destroyed:
		return
	var b: RigidBody3D = p.body
	b.sleeping = false
	b.apply_impulse(j, at - b.global_position)
	_cap(b)


func wake() -> void:
	for b: RigidBody3D in bodies():
		b.sleeping = false


static func _cap(b: RigidBody3D) -> void:
	if b.linear_velocity.length() > MAX_SPEED:
		b.linear_velocity = b.linear_velocity.normalized() * MAX_SPEED
	if b.angular_velocity.length() > MAX_SPIN:
		b.angular_velocity = b.angular_velocity.normalized() * MAX_SPIN


func joint_world(nm: String) -> Variant:
	var p := part(nm)
	if p.is_empty() or p.joint == null:
		return null
	return (p.joint as Node3D).global_position


func sever(nm: String) -> bool:
	var p := part(nm)
	if p.is_empty() or p.joint == null:
		return false
	(p.joint as Node).queue_free()
	p.joint = null
	p.severed = true
	wake()
	return true


func destroy_part(nm: String) -> void:
	var p := part(nm)
	if p.is_empty() or p.destroyed:
		return
	p.destroyed = true
	sever(nm)
	for c in p.children:
		sever(c)
	for k in range(pins.size() - 1, -1, -1):
		if pins[k].part == nm:
			unpin(pins[k].id)
	(p.body as Node).queue_free()
	p.body = null
	p.mesh = null


func pin(nm: String, hit: Vector3, anchor: Vector3) -> int:
	var p := part(nm)
	if p.is_empty() or p.destroyed:
		return -1
	pin_ids += 1
	var b: RigidBody3D = p.body
	pins.append({ "id": pin_ids, "part": nm, "local": b.global_transform.affine_inverse() * hit, "anchor": anchor,
		"t": 0.0, "joint": null })
	return pin_ids


func unpin(id: int) -> void:
	for k in range(pins.size() - 1, -1, -1):
		if pins[k].id == id:
			if pins[k].joint:
				(pins[k].joint as Node).queue_free()
			pins.remove_at(k)
	wake()


func pinned() -> bool:
	return not pins.is_empty()


func _physics_process(dt: float) -> void:
	if sinking > 0.0:
		return
	for pn: Dictionary in pins:
		if pn.joint != null:
			continue
		var p := part(pn.part)
		if p.is_empty() or p.destroyed:
			continue
		var b: RigidBody3D = p.body
		var w: Vector3 = b.global_transform * (pn.local as Vector3)
		var to: Vector3 = (pn.anchor as Vector3) - w
		pn.t += dt
		if to.length() < 0.12 or pn.t > PIN_PULL:
			var j := PinJoint3D.new()
			add_child(j)
			j.global_position = w
			j.node_a = j.get_path_to(b)
			pn.joint = j
		else:
			b.sleeping = false
			var dv := to * 18.0 - b.linear_velocity * 0.6
			b.apply_impulse(dv * b.mass * dt * 6.0, w - b.global_position)
	for b: RigidBody3D in bodies():
		_cap(b)
	if not LakeGlow.water.is_empty():
		_float(dt)


func _float(dt: float) -> void:
	var g := GRAVITY
	var any := false
	for p: Dictionary in parts:
		if p.destroyed or p.body == null or not is_instance_valid(p.body):
			continue
		var b: RigidBody3D = p.body
		var at := b.global_position
		var in_water := LakeGlow.wet(at, 0.15)
		var mask := PhysicsWorld.LAYER_WORLD | PhysicsWorld.LAYER_BODY | (0 if in_water else PhysicsWorld.LAYER_GROUND)
		if b.collision_mask != mask:
			b.collision_mask = mask
		if not in_water:
			continue
		any = true
		var surf := LakeGlow.SURFACE + sin(age * 1.4 + _bob + at.x * 0.6) * 0.035
		var under := surf - FLOAT_DEPTH - at.y
		if under > -0.3:
			var k := clampf(under / 0.25 + 1.0, 0.0, 3.0)
			var v := b.linear_velocity
			b.apply_central_force(Vector3(0, b.mass * g * BUOY * k * 0.5, 0))
			b.apply_central_force(-Vector3(v.x, v.y * 1.6, v.z) * b.mass * WATER_DRAG)
			b.apply_torque(-b.angular_velocity * b.mass * WATER_SPIN * 0.05)
			b.sleeping = false
		if at.y < -1.2:
			b.linear_velocity.y = maxf(b.linear_velocity.y, 0.0)
	if any and not wet:
		wet = true
		var m := main()
		if not m.is_empty() and on_splash.is_valid():
			on_splash.call(Vector3((m.body as Node3D).global_position.x, LakeGlow.SURFACE, (m.body as Node3D).global_position.z),
				clampf(-(m.body as RigidBody3D).linear_velocity.y / 6.0, 0.3, 1.0), parts.size() <= 3)


func _process(dt: float) -> void:
	age += dt
	if sinking > 0.0:
		sinking += dt
		for p in parts:
			if p.mesh and is_instance_valid(p.mesh):
				(p.mesh as Node3D).position.y -= dt * SINK_SPEED
		if sinking > SINK_TIME:
			queue_free()
		return
	var m := main()
	if not pooled and age > 0.9 and not m.is_empty() and not m.destroyed:
		var mb: RigidBody3D = m.body
		if mb.global_position.y < 0.9:
			pooled = true
			if LakeGlow.wet(mb.global_position):
				return
			var sz: Vector3 = m.half * 2.0
			var r := minf(1.5, maxf(sz.x, maxf(sz.y, sz.z)) * 1.25) * randf_range(0.8, 1.3)
			if on_pool.is_valid():
				on_pool.call(mb.global_position.x, mb.global_position.z, r)


func start_sink() -> void:
	if sinking > 0.0:
		return
	sinking = 0.0001
	for pn in pins:
		if pn.joint:
			(pn.joint as Node).queue_free()
	pins.clear()
	for p in parts:
		if p.joint:
			(p.joint as Node).queue_free()
			p.joint = null
		if p.body and not p.destroyed:
			var mesh: Node3D = p.mesh
			mesh.reparent(self, true)
			(p.body as Node).queue_free()
			p.body = null
		p.destroyed = true


func ray(p0: Vector3, p1: Vector3) -> Dictionary:
	if sinking > 0.0:
		return {}
	var meshes: Array = []
	var halves: Array = []
	var names: Array = []
	for p in parts:
		if p.destroyed or p.mesh == null:
			continue
		meshes.append(p.mesh)
		halves.append(p.half)
		names.append(p.name)
	return Hitbox.ray_parts(meshes, halves, names, p0, p1)
