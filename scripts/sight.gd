class_name Sight
extends RefCounted

const CONE := 120.0
const NEAR := 2.0
const MARGIN := 6.0
const DIM := 0.6
const FADE_T := 0.25
const LOOK_EVERY := 0.1

var occlusion: Occlusion
var on := true
var fade := true
var near := NEAR
var cone := CONE


static func in_view(from: Vector2, face: Vector2, p: Vector2, half_cos: float, near: float) -> bool:
	var v := p - from
	var d := v.length()
	return d < near or v.dot(face) >= half_cos * d


static func half_cos(deg: float) -> float:
	return cos(deg_to_rad(deg) * 0.5)


func update(dt: float, hunter: Vector3, face: Vector2, zombies: Array) -> void:
	var h := Vector2(hunter.x, hunter.z)
	var c_in := half_cos(cone)
	var c_keep := half_cos(minf(360.0, cone + 2.0 * MARGIN))
	for z: Variant in zombies:
		if not is_instance_valid(z):
			continue
		if not z.alive:
			if z.seen != 1.0:
				_show(z, 1.0)
			continue
		var want := true
		if on and z.get("heavy") != true:
			var p := Vector2(z.pos.x, z.pos.z)
			want = in_view(h, face, p, c_keep if z.seen_want else c_in, near)
			if want and occlusion:
				z.look_t -= dt
				if z.look_t <= 0.0:
					z.look_t = LOOK_EVERY
					z.seen_los = occlusion.clear_line(h, p) and occlusion.sees_into(p, hunter)
				want = z.seen_los
			else:
				z.look_t = 0.0
		z.seen_want = want
		var to := 1.0 if want else 0.0
		var s: float = to if (not fade or z.seen < 0.0) else move_toward(z.seen, to, dt / FADE_T)
		if s != z.seen:
			_show(z, s)


func _show(z: Variant, s: float) -> void:
	z.seen = s
	if z.alive:
		z.geo = (z as Node).find_children("*", "GeometryInstance3D", true, false)
		z.visible = s > 0.0
	else:
		z.visible = true
	for g: Variant in z.geo:
		if is_instance_valid(g):
			(g as GeometryInstance3D).set_instance_shader_parameter("bh_seen", s if s > 0.0 and s < 1.0 else 1.0)

