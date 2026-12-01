class_name Retarget
extends RefCounted
## Mixamo skeleton -> box zombie rig maths (used by tools/bake_zombie_clips.gd).
## A part follows its bone's rotation away from the bone's rest (T-pose) orientation. `fix` first
## lines the part's rest direction up with the bone's rest direction, so the box rig's hanging arm
## corresponds to the T-pose arm raised sideways (palm toward the body = palm down).


## Rotation taking a part's rest direction onto its bone's rest direction.
static func fix(part_dir: Vector3, bone_rest_dir: Vector3) -> Basis:
	return Basis(Quaternion(part_dir.normalized(), bone_rest_dir.normalized()))


## World orientation of a part driven by a bone (all bases in world/character space).
static func follow(bone_pose: Basis, bone_rest: Basis, fix_: Basis) -> Basis:
	return (bone_pose.orthonormalized() * bone_rest.orthonormalized().inverse() * fix_).orthonormalized()


## Torso frame: up from the hips to the neck; left (+x) from the shoulder line blended with the hip
## line, so a big shoulder twist doesn't swing the hip sockets (legs hang off the torso) as far.
static func torso(hips: Vector3, neck: Vector3, shoulder_line: Vector3, hip_line: Vector3, shoulder_weight := 0.65) -> Basis:
	var y := (neck - hips).normalized()
	var x := shoulder_line.normalized() * shoulder_weight + hip_line.normalized() * (1.0 - shoulder_weight)
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Local rotation of a part under its parent, from both world orientations.
static func local(parent_world: Basis, world: Basis) -> Quaternion:
	return (parent_world.inverse() * world).orthonormalized().get_rotation_quaternion()


## Height of the hip pivot that stands the lower sole `lift` above the ground. `legs` holds, per leg,
## [socket (in torso space), upper world basis, lower world basis]; thigh = hip-to-knee, shin =
## knee-to-sole along each part's -Y.
static func hip_height(torso_world: Basis, legs: Array, thigh: float, shin: float, lift: float) -> float:
	var low := INF
	for l in legs:
		var socket: Vector3 = l[0]
		var upper: Basis = l[1]
		var lower: Basis = l[2]
		var sole := torso_world * socket + upper * Vector3(0, -thigh, 0) + lower * Vector3(0, -shin, 0)
		low = minf(low, sole.y)
	return lift - low
