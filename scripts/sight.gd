class_name Sight
extends RefCounted
## Line of sight (spec line-of-sight-design): which zombies the hunter sees. One is seen when
## it's within NEAR of him (he senses it) or inside his CONE, where he faces, and either way nothing at
## eye height stands between them (Occlusion's sight grid: building walls, shut doors, tall stone;
## windows and doorways let the eye through), and not in a room he doesn't know from outside its building
## (Occlusion.sees_into). An unseen one isn't drawn (nor the arrows in it, nor its
## shadow); it still groans. The dead are always drawn. `fade` dissolves them in and out over FADE_T,
## else they pop. Game also hands the cone to Occlusion (rooms) and the shaders (the dim outside it).

const CONE := 120.0             # degrees, centred where he faces
const NEAR := 2.0               # m: this close he senses one, cone or not
const MARGIN := 6.0             # degrees past the cone's edge one already seen stays seen (no flicker)
const DIM := 0.6                # outside the cone, everything is drawn this bright
const FADE_T := 0.25            # s to dissolve in or out
const LOOK_EVERY := 0.1         # s between one zombie's sight lines (they're the cost)

var occlusion: Occlusion        # what stops the eye (null: nothing does)
var on := true                  # off: every zombie drawn, no cone (debug)
var fade := true                # dissolve in and out; false: pop
var near := NEAR                # m: the sense ring for zombies (The Vigil widens it; the shaders' stays NEAR)
var cone := CONE                # degrees: the cone of sight (The Watchman's Eye opens it)


## Whether `p` is in view from `from` facing `face` (unit): within `near`, or inside the cone whose half
## angle has cosine `half_cos` (-2: everything).
static func in_view(from: Vector2, face: Vector2, p: Vector2, half_cos: float, near: float) -> bool:
	var v := p - from
	var d := v.length()
	return d < near or v.dot(face) >= half_cos * d


static func half_cos(deg: float) -> float:
	return cos(deg_to_rad(deg) * 0.5)


## Which zombies show this frame. `zombies`: Horde.zombies (anything with pos, alive, seen, seen_want,
## seen_los, look_t, geo and Node3D's visible, for tests).
func update(dt: float, hunter: Vector3, face: Vector2, zombies: Array) -> void:
	var h := Vector2(hunter.x, hunter.z)
	var c_in := half_cos(cone)
	var c_keep := half_cos(minf(360.0, cone + 2.0 * MARGIN))
	for z: Variant in zombies:
		if not is_instance_valid(z):
			continue
		if not z.alive:
			if z.seen != 1.0:
				_show(z, 1.0)   # a body is always drawn, wherever it fell
			continue
		var want := true
		if on and z.get("heavy") != true:   # (a boss, Edmund, is always seen: he's no lurker in the dark)
			var p := Vector2(z.pos.x, z.pos.z)
			want = in_view(h, face, p, c_keep if z.seen_want else c_in, near)
			if want and occlusion:
				z.look_t -= dt
				if z.look_t <= 0.0:
					z.look_t = LOOK_EVERY
					z.seen_los = occlusion.clear_line(h, p) and occlusion.sees_into(p, hunter)
				want = z.seen_los
			else:
				z.look_t = 0.0   # in view again: look at once
		z.seen_want = want
		var to := 1.0 if want else 0.0
		var s: float = to if (not fade or z.seen < 0.0) else move_toward(z.seen, to, dt / FADE_T)
		if s != z.seen:
			_show(z, s)


## Draw zombie `z` this much (1 whole, 0 not at all), and everything it carries.
func _show(z: Variant, s: float) -> void:
	z.seen = s
	if z.alive:
		z.geo = (z as Node).find_children("*", "GeometryInstance3D", true, false)
		z.visible = s > 0.0
	else:
		z.visible = true
	# once dead its meshes have gone to its ragdoll: the list from before still finds them
	for g: Variant in z.geo:
		if is_instance_valid(g):
			(g as GeometryInstance3D).set_instance_shader_parameter("bh_seen", s if s > 0.0 and s < 1.0 else 1.0)

