class_name Combat
extends RefCounted
## Damage rules (web main.js onArrowHitFlesh / meleeStrike / meleeHit / kill / explodePart /
## severRagdollPart): arrows and the machete against zombies and the bodies they leave, the points they
## pay, kill stats, and what the HUD should shout about it. Game drains `events` each frame:
## { kind: "points", n }, { kind: "popup", text, big }, { kind: "shake", amount }, { kind: "slowmo", t },
## { kind: "sound", cue, at } (an Sfx cue).

const POINTS := { "hit": 10, "kill": 60, "head": 100 }
const DMG_MULT := { "head": 2.6, "vital": 1.0, "limb": 0.55 }
const PIN_REACH := 3.6          # a wall or tree this far behind a strong kill shot takes the body

var points := 0
var stats := { "kills": 0, "heads": 0, "limbs": 0, "pinned": 0, "earned": 0 }
var events: Array = []
var grid: WorldGrid             # for pins (null: nothing to pin to)
var gore: Gore                  # blood (null: none)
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


func _sound(cue: String, at: Vector3) -> void:
	events.append({ "kind": "sound", "cue": cue, "at": at })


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
	var normal: Vector3 = hit.get("normal", -dir)
	var kind := _kind(hit.target)
	_shake(0.12 + 0.22 * power)
	if gore:
		gore.burst(point, dir, roundi(16.0 + 55.0 * power), 5.0 + 16.0 * power, kind)
	if hit.target is Zombie and (hit.target as Zombie).alive:
		var z: Zombie = hit.target
		z.hp -= float(a.dmg) * mult(part)
		var pierce := int(a.get("pierce", 0)) > 0
		if pierce:
			a.pierce -= 1
		if z.hp <= 0.0:
			var res := kill(z, part, point, dir, power, { "arrow": a, "no_pin": pierce, "normal": normal })
			return "pierce" if pierce else res
		add_points(POINTS.hit)
		z.hurt(dir, power)
		_wound(hit.get("mesh"), point, normal, kind)
		if pierce:
			return "pierce"
		# a strong arrow can take an arm off (it keeps coming) or a leg (it keeps coming, crawling)
		var def := _def(z, part)
		if power > 0.7 and (def.get("arm", false) and roll.call() < 0.65 or def.get("leg", false) and roll.call() < 0.15):
			sever_live(z, part, dir, power)
		return "stick"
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
	_wound(p.mesh, point, normal, kind)
	return "stick"


## The machete connects: up to `cleave` zombies in the swing arc, closest first, never through walls.
## Returns how many it hit.
func melee_strike(pl: Player, zombies: Array, grid_: WorldGrid) -> int:
	var w := pl.melee
	var hits := Melee.targets(pl.pos, pl.facing, zombies, grid_, w)
	for z: Zombie in hits:
		var dir := Vector3(z.pos.x - pl.pos.x, 0, z.pos.z - pl.pos.z)
		dir = dir.normalized() if dir.length() > 1e-4 else Vector3(sin(pl.facing), 0, cos(pl.facing))
		var torso := z.meshes[z.parts.find("torso")]
		var point := torso.global_position - dir * 0.15
		_sound("machete_hit", point)
		if gore:
			gore.burst(point, dir, 38, 7.0, "zombie")
		z.hp -= float(w.dmg)
		if z.hp > 0.0:
			add_points(POINTS.hit)
			z.hurt(dir, float(w.power))
			_wound(torso, point, -dir, "zombie")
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
	if gore:
		gore.gibs(point, dir, roundi(2.0 + 5.0 * power), 4.0 + 8.0 * power, rd.kind)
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
			if gore:
				var m: MeshInstance3D = rd.part(part).mesh
				gore.spurt(m, m.to_local(point), Vector3.DOWN, 4.0, 25.0, 0.4, rd.kind)
			stats.pinned += 1
			popup("PINNED")
			if not popped:
				_slowmo(0.35)
			result = "pinned"
	if result == "stick" and not rd.part(part).is_empty():
		_wound(rd.part(part).mesh, point, o.get("normal", -dir), rd.kind)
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


## A head bursting: gone in a spray of blood and bits, the neck pumping.
func explode_part(rd: Ragdoll, part: String, dir: Vector3) -> void:
	var p := rd.part(part)
	if p.is_empty() or p.destroyed:
		return
	_sound("head_burst", (p.body as Node3D).global_position)
	if gore:
		var pos := (p.body as Node3D).global_position
		gore.burst(pos, dir, 140, 11.0, rd.kind)
		gore.burst(pos, Vector3.UP, 40, 5.0, rd.kind)
		gore.gibs(pos, dir, 16, 9.0, rd.kind)
		var ang := atan2(dir.x, dir.z)
		for i in 6:
			gore.decal(pos.x + dir.x * randf_range(1, 4) + randf_range(-1, 1), pos.z + dir.z * randf_range(1, 4) + randf_range(-1, 1),
				randf_range(0.25, 0.6), ang, randf_range(1.5, 3.0), rd.kind)
		var joint: Variant = rd.joint_world(part)
		var par := rd.part(p.parent)
		if joint != null and not par.is_empty() and not par.destroyed:
			var pm: MeshInstance3D = par.mesh
			var lp := pm.to_local(joint)
			gore.spurt(pm, lp, lp, 4.5, 110.0, 1.3, rd.kind)
	rd.destroy_part(part)
	_shake(0.5)


## Cut a ragdoll part loose and fling it.
func sever_part(rd: Ragdoll, part: String, dir: Vector3, power: float, label := "DISMEMBERED") -> void:
	var joint: Variant = rd.joint_world(part)
	if joint == null or not rd.sever(part):
		return
	stump_fx(rd.part(rd.part(part).parent).get("mesh"), rd.part(part).mesh, joint, dir, rd.kind)
	var b: RigidBody3D = rd.part(part).body
	var j := (5.0 + 10.0 * power) * b.mass
	rd.impulse(part, Vector3(dir.x * j, j * 0.4, dir.z * j), b.global_position)
	stats.limbs += 1
	if label != "":
		popup(label)


## A limb off a living zombie: it flies, both stumps pump, and the zombie carries on without it.
func sever_live(z: Zombie, part: String, dir: Vector3, power: float) -> Ragdoll:
	var joint := z.joint_world(part)
	var parent_mesh := z.mesh_of(str(z.defs_by[part].get("parent", "")))
	var rd := z.sever(part)
	if rd == null:
		return null
	rd.add_velocity(Vector3(dir.x * (4.0 + 7.0 * power), 2.0 + 2.0 * power, dir.z * (4.0 + 7.0 * power)))
	stump_fx(parent_mesh, rd.part(part).mesh, joint, dir, "zombie")
	stats.limbs += 1
	popup("LEG OFF" if z.defs_by[part].get("leg", false) else "ARM OFF")
	return rd


## Both sides of a cut pump blood, and it sprays where it came apart.
func stump_fx(parent_mesh: Variant, part_mesh: Variant, joint: Vector3, dir: Vector3, kind: String) -> void:
	_sound("splatter", joint)
	if gore == null:
		return
	if is_instance_valid(parent_mesh) and parent_mesh is MeshInstance3D:
		var lp: Vector3 = (parent_mesh as Node3D).to_local(joint)
		gore.spurt(parent_mesh, lp, lp, 3.5, 85.0, 1.1, kind)
	if is_instance_valid(part_mesh) and part_mesh is MeshInstance3D:
		var lp2: Vector3 = (part_mesh as Node3D).to_local(joint)
		gore.spurt(part_mesh, lp2, lp2, 2.0, 45.0, 0.7, kind)
	gore.burst(joint, dir, 45, 7.0, kind)
	gore.gibs(joint, dir, 5, 6.0, kind)


func _wound(mesh: Variant, point: Vector3, normal: Vector3, kind: String) -> void:
	if gore and is_instance_valid(mesh) and mesh is Node3D:
		gore.wound(mesh, point, normal, kind)


static func _kind(target: Object) -> String:
	return (target as Ragdoll).kind if target is Ragdoll else "zombie"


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
