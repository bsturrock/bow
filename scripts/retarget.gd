class_name Retarget
extends RefCounted


static func fix(part_dir: Vector3, bone_rest_dir: Vector3) -> Basis:
	return Basis(Quaternion(part_dir.normalized(), bone_rest_dir.normalized()))


static func follow(bone_pose: Basis, bone_rest: Basis, fix_: Basis) -> Basis:
	return (bone_pose.orthonormalized() * bone_rest.orthonormalized().inverse() * fix_).orthonormalized()


static func torso(hips: Vector3, neck: Vector3, shoulder_line: Vector3, hip_line: Vector3, shoulder_weight := 0.65) -> Basis:
	var y := (neck - hips).normalized()
	var x := shoulder_line.normalized() * shoulder_weight + hip_line.normalized() * (1.0 - shoulder_weight)
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


static func local(parent_world: Basis, world: Basis) -> Quaternion:
	return (parent_world.inverse() * world).orthonormalized().get_rotation_quaternion()


static func hip_height(torso_world: Basis, legs: Array, thigh: float, shin: float, lift: float) -> float:
	var low := INF
	for l in legs:
		var socket: Vector3 = l[0]
		var upper: Basis = l[1]
		var lower: Basis = l[2]
		var sole := torso_world * socket + upper * Vector3(0, -thigh, 0) + lower * Vector3(0, -shin, 0)
		low = minf(low, sole.y)
	return lift - low
