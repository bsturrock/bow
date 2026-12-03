class_name IsoCamera
extends Camera3D
## Isometric view (orthographic, yaw 45°, pitch 30°) following the hunter. Aiming pushes the view
## out toward the cursor and pulls back a touch so long shots stay on screen (web updateCamera).

const YAW := deg_to_rad(45.0)
const PITCH := deg_to_rad(30.0)
const DIST := 60.0
const SIZE := 18.6
const LOOK_Y := 0.6

var target := Vector3.ZERO      # ground point the view centres on
var lift_y := 0.0               # how high the ground it centres on is (the lift's platform while it rides)
var zoom := 1.0
var shake := 0.0


func _init() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = SIZE
	near = 0.5
	far = 300.0


static func view_dir() -> Vector3:
	return Vector3(cos(PITCH) * sin(YAW), sin(PITCH), cos(PITCH) * cos(YAW))


func snap(focus: Vector3) -> void:
	target = Vector3(focus.x, 0, focus.z)
	zoom = 1.0
	_apply()


func follow(dt: float, focus: Vector3, aim_point: Vector3, e: float) -> void:
	var lx := aim_point.x - focus.x
	var lz := aim_point.z - focus.z
	var ll := sqrt(lx * lx + lz * lz)
	var lead := minf(ll, 12.0 + 14.0 * e) * (0.22 + 0.33 * e) / (ll if ll > 0.0 else 1.0)
	var want := Vector3(focus.x + lx * lead, 0, focus.z + lz * lead)
	target = target.lerp(want, 1.0 - exp(-dt * (6.0 - 3.0 * e)))
	zoom += (1.0 + 0.14 * e - zoom) * (1.0 - exp(-dt * 4.0))
	_apply()
	if shake > 0.0:
		var s := shake * shake * 0.6
		position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * s
		shake = maxf(0.0, shake - dt * 2.2)


func _apply() -> void:
	size = SIZE * zoom
	var t := target + Vector3(0, lift_y, 0)
	look_at_from_position(t + view_dir() * DIST, t + Vector3(0, LOOK_Y, 0), Vector3.UP)


## The point under a screen position on the horizontal plane at height y.
func cursor_on_plane(screen: Vector2, y: float) -> Vector3:
	var o := project_ray_origin(screen)
	var n := project_ray_normal(screen)
	if absf(n.y) < 1e-6:
		return Vector3(o.x, y, o.z)
	return o + n * ((y - o.y) / n.y)
