extends RefCounted
## Retarget maths and the baked-clip sampler.

const EPS := 1e-3


func _near(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < EPS


func _qnear(a: Quaternion, b: Quaternion) -> bool:
	return absf(a.dot(b)) > 1.0 - 1e-5


# ------------------------------------------------------------------ Retarget
func test_rest_pose_gives_fix() -> String:
	var rest := Basis(Vector3(0.3, 1, 0.2).normalized(), 0.9)  # Mixamo bone axes are arbitrary
	var fx := Retarget.fix(Vector3.DOWN, Vector3.RIGHT)
	var w := Retarget.follow(rest, rest, fx)
	return "" if _near(w * Vector3.DOWN, Vector3.RIGHT) and _near(w * Vector3.BACK, Vector3.BACK) else "got %s" % w


func test_tpose_arm_swung_forward() -> String:
	# left arm: T-pose along +x; swung forward about Y it points +z, palm down = front faces inward
	var rest := Basis(Vector3(0.2, 0.5, 1).normalized(), 1.3)
	var pose := Basis(Vector3.UP, -PI / 2) * rest
	var w := Retarget.follow(pose, rest, Retarget.fix(Vector3.DOWN, Vector3.RIGHT))
	var along := w * Vector3.DOWN
	var front := w * Vector3.BACK
	if not _near(along, Vector3.BACK):
		return "arm points %s" % along
	return "" if _near(front, Vector3.LEFT) else "front faces %s" % front


func test_torso_upright_is_identity() -> String:
	var b := Retarget.torso(Vector3(0, 1, 0), Vector3(0, 1.5, 0), Vector3(0.4, 0, 0), Vector3(0.2, 0, 0))
	return "" if b.is_equal_approx(Basis.IDENTITY) else "got %s" % b


func test_torso_lean_forward_is_positive_x() -> String:
	var b := Retarget.torso(Vector3(0, 1, 0), Vector3(0, 1.5, 0.5 * tan(0.5)), Vector3(0.4, 0, 0), Vector3(0.2, 0, 0))
	var q := b.get_rotation_quaternion()
	return "" if _qnear(q, Quaternion(Vector3.RIGHT, 0.5)) else "got %s" % q.get_euler()


func test_torso_twist_blends_hips() -> String:
	# shoulders turned 90° to the right, hips square: the box turns 0.65 of the way
	var b := Retarget.torso(Vector3(0, 1, 0), Vector3(0, 1.5, 0), Vector3(0, 0, -1), Vector3(1, 0, 0))
	var x := b.x
	var want := Vector3(0.35, 0, -0.65).normalized()
	return "" if _near(x, want) else "x %s want %s" % [x, want]


func test_local_under_parent() -> String:
	var parent := Basis(Vector3.UP, 0.5)
	var world := parent * Basis(Vector3.RIGHT, 0.3)
	var q := Retarget.local(parent, world)
	return "" if _qnear(q, Quaternion(Vector3.RIGHT, 0.3)) else "got %s" % q.get_euler()


func test_hip_height_straight_legs() -> String:
	var legs := [[Vector3(0.13, 0, 0), Basis(), Basis()], [Vector3(-0.13, 0, 0), Basis(), Basis()]]
	var h := Retarget.hip_height(Basis(), legs, 0.44, 0.49, 0.02)
	return "" if absf(h - 0.95) < EPS else "got %f" % h


func test_hip_height_drops_with_bent_knees() -> String:
	var up := Basis(Vector3.RIGHT, -0.6)       # thighs forward
	var legs := [[Vector3(0.13, 0, 0), up, Basis()], [Vector3(-0.13, 0, 0), up, Basis()]]
	var h := Retarget.hip_height(Basis(), legs, 0.44, 0.49, 0.02)
	var want := 0.02 + 0.44 * cos(0.6) + 0.49
	return "" if absf(h - want) < EPS else "got %f want %f" % [h, want]


# ------------------------------------------------------------------ ZombieClips
## Two parts (torso, legUL), 4 frames: legUL swings ±0.2 rad about X, torso still, hip y bobs.
func _clips(loop: bool) -> ZombieClips:
	var frames: Array = []
	var angles := [0.2, 0.0, -0.2, 0.0]
	for i in 4:
		var q := Quaternion(Vector3.RIGHT, angles[i])
		frames.append_array([0.0, 0.0, 0.0, 1.0, q.x, q.y, q.z, q.w, 0.0, 0.9 + 0.01 * i, 0.0, 0.4 + 0.1 * i])
	return ZombieClips.from_data({
		"fps": 30, "parts": ["torso", "legUL"], "width": 12,
		"clips": { "c": { "loop": loop, "length": 1.0, "speed": 0.5, "hit": 0.5 if not loop else -1.0, "frames": frames } },
	})


func test_sample_frames_and_interpolates() -> String:
	var c := _clips(true)
	var a: Dictionary = c.sample("c", 0.0)
	var m: Dictionary = c.sample("c", 0.125)        # halfway between frame 0 (0.2) and 1 (0.0)
	if not _qnear(a.q[1], Quaternion(Vector3.RIGHT, 0.2)):
		return "frame 0 %s" % (a.q[1] as Quaternion).get_euler()
	if not _qnear(m.q[1], Quaternion(Vector3.RIGHT, 0.1)):
		return "mid %s" % (m.q[1] as Quaternion).get_euler()
	return "" if absf((m.hip as Vector3).y - 0.905) < EPS else "hip %s" % m.hip


func test_loop_wraps() -> String:
	var c := _clips(true)
	var a: Dictionary = c.sample("c", 0.3)
	var b: Dictionary = c.sample("c", 2.3)
	var w: Dictionary = c.sample("c", 0.875)        # between the last frame and frame 0 again
	if not _qnear(a.q[1], b.q[1]):
		return "no wrap"
	return "" if _qnear(w.q[1], Quaternion(Vector3.RIGHT, 0.1)) else "wrap blend %s" % (w.q[1] as Quaternion).get_euler()


func test_one_shot_clamps() -> String:
	var c := _clips(false)
	var e: Dictionary = c.sample("c", 5.0)
	if not _qnear(e.q[1], Quaternion.IDENTITY):
		return "end %s" % (e.q[1] as Quaternion).get_euler()
	return "" if is_equal_approx(float(c.info("c").hit), 0.5) else "hit %s" % c.info("c")


func test_stride_widens_leg_swing() -> String:
	var c := _clips(true)
	var s: Dictionary = c.sample("c", 0.0, 2.0)
	var t: Quaternion = s.q[0]
	if not _qnear(t, Quaternion.IDENTITY):
		return "torso moved"
	return "" if _qnear(s.q[1], Quaternion(Vector3.RIGHT, 0.4)) else "leg %s" % (s.q[1] as Quaternion).get_euler()


func test_foot_speed_interpolates() -> String:
	var c := _clips(true)
	var v := c.foot_speed("c", 0.375)              # halfway between frame 1 (0.5) and 2 (0.6)
	return "" if absf(v - 0.55) < EPS else "got %f" % v
