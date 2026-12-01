class_name Combat
extends RefCounted
## Damage rules (web main.js onArrowHitFlesh / meleeStrike / meleeHit / kill): arrows and the machete
## against zombies, the points they pay, kill stats, and what the HUD should shout about it.
## Game drains `events` each frame: { kind: "points", n } and { kind: "popup", text, big }.

const POINTS := { "hit": 10, "kill": 60, "head": 100 }
const DMG_MULT := { "head": 2.6, "vital": 1.0, "limb": 0.55 }

var points := 0
var stats := { "kills": 0, "heads": 0, "earned": 0 }
var events: Array = []


static func mult(part: String) -> float:
	if part == "head":
		return DMG_MULT.head
	if part == "torso":
		return DMG_MULT.vital
	return DMG_MULT.limb


func add_points(n: int) -> void:
	points += n
	stats.earned += n
	events.append({ "kind": "points", "n": n })


func popup(text: String, big := true) -> void:
	events.append({ "kind": "popup", "text": text, "big": big })


## An arrow (Arrows flight record: power, dmg, pierce) went into `part` of `z` travelling along `dir`.
## Returns "stick" (it stays in the body) or "pierce" (straight through, on to whatever is behind).
func arrow_hit(a: Dictionary, z: Zombie, part: String, dir: Vector3) -> String:
	if not z.alive:
		return "stick"  # a body on the ground just takes the arrow
	var power: float = a.power
	z.hp -= float(a.dmg) * mult(part)
	var pierce := int(a.get("pierce", 0)) > 0
	if pierce:
		a.pierce -= 1
	if z.hp <= 0.0:
		kill(z, part, dir, power)
	else:
		add_points(POINTS.hit)
		z.hurt(dir, power)
	return "pierce" if pierce else "stick"


## The machete connects: up to `cleave` zombies in the swing arc, closest first, never through walls.
## Returns how many it hit.
func melee_strike(pl: Player, zombies: Array, grid: WorldGrid) -> int:
	var w := pl.melee
	var hits := Melee.targets(pl.pos, pl.facing, zombies, grid, w)
	for z: Zombie in hits:
		var dir := Vector3(z.pos.x - pl.pos.x, 0, z.pos.z - pl.pos.z)
		dir = dir.normalized() if dir.length() > 1e-4 else Vector3(sin(pl.facing), 0, cos(pl.facing))
		z.hp -= float(w.dmg)
		if z.hp > 0.0:
			add_points(POINTS.hit)
			z.hurt(dir, float(w.power))
		else:
			kill(z, "torso", dir, float(w.power), int(w.points))
	return hits.size()


func kill(z: Zombie, part: String, dir: Vector3, power: float, pts := -1) -> void:
	stats.kills += 1
	var head := part == "head"
	add_points(pts if pts >= 0 else (POINTS.head if head else POINTS.kill))
	var rd := z.die(dir, power)
	if rd:
		# whole-body shove and launch (a fast arrow hits hard), and a kick where it went in
		rd.add_velocity(Vector3(dir.x * (1.5 + 5.5 * power), 0.8 + 2.6 * power, dir.z * (1.5 + 5.5 * power)))
	if head:
		stats.heads += 1
		popup("HEADSHOT")
	else:
		popup("KILL", false)


## The nearest zombie part a segment passes through: { zombie, part, t (0..1), point, normal } or {}.
## `ignore` holds zombies the arrow already went through.
static func ray_zombies(zombies: Array, p0: Vector3, p1: Vector3, ignore: Array = []) -> Dictionary:
	var best := {}
	var a := Vector2(p0.x, p0.z)
	var ab := Vector2(p1.x, p1.z) - a
	var l2 := ab.length_squared()
	for z: Zombie in zombies:
		if z.gone() or ignore.has(z):
			continue
		# broad phase: the segment passes within a body's reach of its feet (x/z)
		var c := Vector2(z.pos.x, z.pos.z)
		var k := clampf((c - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-9 else 0.0
		var reach := 2.0 * z.body_scale  # a body lying down reaches its head this far
		if (a + ab * k).distance_squared_to(c) > reach * reach:
			continue
		var r := z.ray(p0, p1)
		if not r.is_empty() and (best.is_empty() or float(r.t) < float(best.t)):
			r.zombie = z
			best = r
	return best


## Aim assist: the living zombie whose torso sits within `px` screen pixels of the cursor (closest).
static func assist(mouse: Vector2, zombies: Array, cam: Camera3D, px := 38.0) -> Zombie:
	var best: Zombie = null
	var best_d := px * px
	for z: Zombie in zombies:
		if not z.alive:
			continue
		var p := z.meshes[z.parts.find("torso")].global_transform.origin
		if cam.is_position_behind(p):
			continue
		var d := cam.unproject_position(p).distance_squared_to(mouse)
		if d < best_d:
			best_d = d
			best = z
	return best


## The zombie part right under the cursor: the camera ray's first hit, as Combat.ray_zombies.
static func under_cursor(mouse: Vector2, zombies: Array, cam: Camera3D) -> Dictionary:
	var o := cam.project_ray_origin(mouse)
	return ray_zombies(zombies, o, o + cam.project_ray_normal(mouse) * 200.0)
