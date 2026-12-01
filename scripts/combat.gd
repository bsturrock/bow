class_name Combat
extends RefCounted
## Damage rules (web main.js onArrowHitFlesh / meleeStrike / meleeHit / kill / explodePart /
## severRagdollPart): arrows and the machete against zombies and the bodies they leave, the points they
## pay, kill stats, and what the HUD should shout about it. Game drains `events` each frame:
## { kind: "points", n }, { kind: "popup", text, big }, { kind: "shake", amount }, { kind: "slowmo", t }.

const POINTS := { "hit": 10, "kill": 60, "head": 100 }
const DMG_MULT := { "head": 2.6, "vital": 1.0, "limb": 0.55 }
const PIN_REACH := 3.6          # a wall or tree this far behind a strong kill shot takes the body

var points := 0
var stats := { "kills": 0, "heads": 0, "limbs": 0, "pinned": 0, "earned": 0 }
var events: Array = []
var grid: WorldGrid             # for pins (null: nothing to pin to)
var roll: Callable = randf      # the dice (tests load them)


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


func _shake(amount: float) -> void:
	events.append({ "kind": "shake", "amount": amount })


func _slowmo(t: float) -> void:
	events.append({ "kind": "slowmo", "t": t })


static func _def(target: Object, part: String) -> Dictionary:
	if target is Zombie:
		return (target as Zombie).defs_by.get(part, {})
	if target is Ragdoll:
		return (target as Ragdoll).part(part).get("def", {})
	return {}


## An arrow (Arrows flight record: power, dmg, pierce) went into `hit` ({ target: Zombie | Ragdoll, part,
## mesh, point, normal }) travelling along `dir`. Returns "stick" (it stays in the body), "pierce" (straight
## through a living one), "pass" (through what's left of a burst head) or "pinned" (it carried the body to
## a wall: `a.pin` = { ragdoll, id }, `a.pin_point` = where it went into the wall).
func arrow_hit(a: Dictionary, hit: Dictionary, dir: Vector3) -> String:
	var power: float = a.power
	var part: String = hit.part
	var point: Vector3 = hit.point
	_shake(0.12 + 0.22 * power)
	if hit.target is Zombie and (hit.target as Zombie).alive:
		var z: Zombie = hit.target
		z.hp -= float(a.dmg) * mult(part)
		var pierce := int(a.get("pierce", 0)) > 0
		if pierce:
			a.pierce -= 1
		if z.hp <= 0.0:
			var res := kill(z, part, point, dir, power, { "arrow": a, "no_pin": pierce })
			return "pierce" if pierce else res
		add_points(POINTS.hit)
		z.hurt(dir, power)
		return "pierce" if pierce else "stick"
	# a body on the ground (or a severed limb)
	var rd: Ragdoll = hit.target as Ragdoll
	if rd == null:
		return "pass"
	var p := rd.part(part)
	if p.is_empty() or p.destroyed:
		return "pass"
	rd.wake()
	var b: RigidBody3D = p.body
	var j := (3.0 + 9.0 * power) * minf(3.0, b.mass)
	rd.impulse(part, Vector3(dir.x * j, dir.y * j + j * 0.25, dir.z * j), point)
	if p.def.get("head", false) and power > 0.55:
		explode_part(rd, part, dir)
		return "pass"
	if p.def.get("limb", false) and p.joint != null and power > 0.6 and roll.call() < 0.5:
		sever_part(rd, part, dir, power)
	return "stick"


## The machete connects: up to `cleave` zombies in the swing arc, closest first, never through walls.
## Returns how many it hit.
func melee_strike(pl: Player, zombies: Array, grid_: WorldGrid) -> int:
	var w := pl.melee
	var hits := Melee.targets(pl.pos, pl.facing, zombies, grid_, w)
	for z: Zombie in hits:
		var dir := Vector3(z.pos.x - pl.pos.x, 0, z.pos.z - pl.pos.z)
		dir = dir.normalized() if dir.length() > 1e-4 else Vector3(sin(pl.facing), 0, cos(pl.facing))
		var point := z.meshes[z.parts.find("torso")].global_position - dir * 0.15
		z.hp -= float(w.dmg)
		if z.hp > 0.0:
			add_points(POINTS.hit)
			z.hurt(dir, float(w.power))
			continue
		# a killing blow takes something with it now and then
		var r: float = roll.call()
		var take := "head" if r < 0.3 else (("armUL" if roll.call() < 0.5 else "armUR") if r < 0.55 else "")
		kill(z, "torso", point, dir, float(w.power), { "points": int(w.points) })
		var rd: Ragdoll = z.corpse
		if take != "" and rd and not rd.part(take).is_empty() and rd.part(take).joint != null:
			sever_part(rd, take, dir, 0.9, "DECAPITATED" if take == "head" else "DISMEMBERED")
	return hits.size()


## o: { points?, arrow? (its flight record: pins go in it), no_pin? }. Returns "stick", "pass" (the
## head burst, the arrow flies on) or "pinned".
func kill(z: Zombie, part: String, point: Vector3, dir: Vector3, power: float, o := {}) -> String:
	stats.kills += 1
	var def := _def(z, part)
	var head: bool = def.get("head", part == "head")
	add_points(int(o.points) if o.has("points") else (POINTS.head if head else POINTS.kill))
	var rd := z.die(dir, power)
	if rd == null:
		popup("HEADSHOT" if head else "KILL", head)
		return "stick"
	# whole-body shove and launch (a fast arrow hits hard), and a kick where it went in
	rd.add_velocity(Vector3(dir.x * (1.5 + 5.5 * power), 0.8 + 2.6 * power, dir.z * (1.5 + 5.5 * power)))
	var p := rd.part(part)
	if not p.is_empty() and not p.destroyed:
		var j := (3.0 + 9.0 * power) * minf(3.0, (p.body as RigidBody3D).mass)
		rd.impulse(part, dir * j, point)
	var result := "stick"
	var popped := false
	if head and power > 0.5:
		explode_part(rd, part, dir)
		stats.heads += 1
		popup("HEADSHOT")
		popped = true
		result = "pass"
		if o.has("arrow"):
			(o.arrow as Dictionary).get("ignore", []).append(rd)
	elif head:
		stats.heads += 1
		popup("HEADSHOT")
		popped = true
	elif def.get("limb", false) and power > 0.8 and roll.call() < 0.6:
		sever_part(rd, part, dir, power)
		popped = true
	# a strong shot carries the body to a wall, tree or post behind it
	if result == "stick" and power > 0.85 and o.has("arrow") and not o.get("no_pin", false) and grid:
		var th := grid.ray_segment(point, point + dir * PIN_REACH)
		if not th.is_empty() and th.collider.kind != "rock" and th.collider.kind != "stone":
			var a: Dictionary = o.arrow
			var wall: Vector3 = th.point
			a.pin = { "ragdoll": rd, "id": rd.pin(part, _back_face(rd, part, point, dir), wall - dir * 0.02) }
			a.pin_point = wall
			stats.pinned += 1
			popup("PINNED")
			if not popped:
				_slowmo(0.35)
			result = "pinned"
	if not popped and result == "stick":
		popup("KILL", false)
	if power > 0.9 and roll.call() < 0.18:
		_slowmo(0.3)
	return result


## Where an arrow going in at `point` along `dir` comes out the back of the part: that face goes
## against the wall.
static func _back_face(rd: Ragdoll, part: String, point: Vector3, dir: Vector3) -> Vector3:
	var p := rd.part(part)
	var m: MeshInstance3D = p.mesh
	var far := point + dir * 2.0
	var r := Hitbox.ray_box(m.global_transform, p.half, far, point)
	return far.lerp(point, float(r[0])) if not r.is_empty() else point


## A head bursting: gone, with a spray (Gore).
func explode_part(rd: Ragdoll, part: String, _dir: Vector3) -> void:
	rd.destroy_part(part)
	_shake(0.5)


## Cut a ragdoll part loose and fling it.
func sever_part(rd: Ragdoll, part: String, dir: Vector3, power: float, label := "DISMEMBERED") -> void:
	if rd.joint_world(part) == null or not rd.sever(part):
		return
	var b: RigidBody3D = rd.part(part).body
	var j := (5.0 + 10.0 * power) * b.mass
	rd.impulse(part, Vector3(dir.x * j, j * 0.4, dir.z * j), b.global_position)
	stats.limbs += 1
	if label != "":
		popup(label)


## The nearest living zombie part a segment passes through: { target, part, mesh, t (0..1), point,
## normal } or {}. `ignore` holds bodies the arrow already went through.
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
			r.target = z
			best = r
	return best


## Zombies and the bodies on the ground: the nearer hit (as ray_zombies, target a Zombie or Ragdoll).
static func ray_flesh(zombies: Array, corpses: Corpses, p0: Vector3, p1: Vector3, ignore: Array = []) -> Dictionary:
	var a := ray_zombies(zombies, p0, p1, ignore)
	if corpses == null:
		return a
	var b := corpses.ray(p0, p1, ignore)
	if b.is_empty() or (not a.is_empty() and float(a.t) <= float(b.t)):
		return a
	return b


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


## The body part right under the cursor: the camera ray's first hit, as Combat.ray_flesh.
static func under_cursor(mouse: Vector2, zombies: Array, cam: Camera3D, corpses: Corpses = null) -> Dictionary:
	var o := cam.project_ray_origin(mouse)
	return ray_flesh(zombies, corpses, o, o + cam.project_ray_normal(mouse) * 200.0)
