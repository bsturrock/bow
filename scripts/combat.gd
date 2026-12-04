class_name Combat
extends RefCounted
## Damage rules (web main.js onArrowHitFlesh / meleeStrike / meleeHit / kill / explodePart /
## severRagdollPart): arrows and the machete against zombies and the bodies they leave, the points they
## pay, kill stats, and what the HUD should shout about it. Game drains `events` each frame:
## { kind: "points", n }, { kind: "popup", text, big }, { kind: "shake", amount }, { kind: "slowmo", t },
## { kind: "sound", cue, at } (an Sfx cue).

const POINTS := { "hit": 10, "kill": 60, "head": 100 }
const DMG_MULT := { "head": 2.6, "vital": 1.0, "limb": 0.55 }
## How often a hard headshot kill bursts the head (user, 2026-12-04: "a headshot animation that doesn't explode
## the head? we lose arrows with the head explosion (but it looks really cool and allows for multiple headshots
## if you line them up"): otherwise the arrow lodges in the skull (there to be taken back) and the head snaps
## back, blood out of it. An arrow that's burst one head bursts every head after it, so a lined-up row still goes.
const HEAD_BURST := 0.4
const PIN_REACH := 3.6          # a wall or tree this far behind a strong kill shot takes the body
const BLAST_R := 2.5            # explosive arrow (spec: smaller than the web's 4.2)
const HOST_MULT := 1.5          # the one it's lodged in takes the blast's centre damage this many times over,
                                # not a certain kill (user: "shouldn't one shot always, especially higher rounds")

var points := 0
var stats := { "kills": 0, "heads": 0, "limbs": 0, "pinned": 0, "earned": 0 }
var kill_spots: Array = []      # where each kill since Game last looked fell (REAPER's souls come from there)
var events: Array = []
var grid: WorldGrid             # for pins (null: nothing to pin to)
var gore: Gore                  # blood (null: none)
var fx: Fx                      # smoke, chips and flashes (null: none)
var effects: Effects            # bow perk statuses (null: arrows do damage only)
var _hush := false              # a blast makes one sound, not a splatter per cut
var roll: Callable = randf      # the dice (tests load them)
var bow: Dictionary = {}        # the player's (THE GAMBLER's streak reads it)
var streak := 0                 # THE GAMBLER: arrow headshot kills in a row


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


func _sound(cue: String, at: Vector3, db := 0.0) -> void:
	if _hush:
		return
	events.append({ "kind": "sound", "cue": cue, "at": at, "db": db })


static func _def(target: Object, part: String) -> Dictionary:
	if target is Zombie:
		return (target as Zombie).defs_by.get(part, {})
	if target is Ragdoll:
		return (target as Ragdoll).part(part).get("def", {})
	return {}


## An arrow (Arrows flight record: power, dmg, pierce) went into `hit` ({ target: Zombie | Ragdoll, part,
## mesh, point, normal }) travelling along `dir`. Returns "stick" (it stays in the body), "pierce" (straight
## through a living one), "pass" (through what's left of a burst head) or "pinned" (it carried the body to
## a wall: `a.pin` = { ragdoll, id }, `a.pin_point` = where it went into the wall). An explosive arrow
## always lodges ("stick"): it never pierces, passes or pins, and leaves the head for the blast.
func arrow_hit(a: Dictionary, hit: Dictionary, dir: Vector3) -> String:
	var power: float = a.power
	var lodge: bool = a.get("explosive", false)
	var part: String = hit.part
	var point: Vector3 = hit.point
	var normal: Vector3 = hit.get("normal", -dir)
	var kind := _kind(hit.target)
	# armour on the part it went into (Armor): it glances off, or punches through for less
	var through := 1.0
	if hit.target is Zombie and (hit.target as Zombie).alive and Armor.covers(hit.target, part):
		var az: Zombie = hit.target
		var ar := Armor.arrow(az, part, a, point, dir)
		_armor_spark(point, normal, ar == "deflect")
		if ar == "deflect":
			if effects and a.get("acid", false):
				effects.acid(az, float(a.dmg), false)   # the acid may get on it all the same
			return "deflect"
		if ar == "through":
			through = float(Armor.KINDS[Armor.piece_kind(az, part, "scrap")].through)
	_shake(0.12 + 0.22 * power)
	if gore:
		gore.burst(point, dir, roundi(16.0 + 55.0 * power), 5.0 + 16.0 * power, kind)
	if hit.target is Zombie and (hit.target as Zombie).alive:
		var z: Zombie = hit.target
		# perks: statuses go on before the damage (a killing blow burns or shatters the body), and
		# lightning jumps on after it
		if effects:
			effects.pre_hit(a, z)
		var dmg0: float = a.dmg
		a.dmg = dmg0 * through
		var res := _arrow_zombie(a, z, part, point, normal, dir, power, lodge, kind)
		a.dmg = dmg0
		if effects:
			effects.post_hit(a, z, point)
		return res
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
	if p.def.get("head", false) and power > 0.55 and not lodge:
		explode_part(rd, part, dir)
		return "pass"
	if p.def.get("limb", false) and p.joint != null and power > 0.6 and roll.call() < 0.5:
		sever_part(rd, part, dir, power)
	_wound(p.mesh, point, normal, kind)
	return "stick"


## GRAVITON's wave through a zombie (GravWaves): the bow's damage to the body (armour doesn't stop gravity), its
## element as an arrow's would, a hard shove the wave's way; a kill is thrown. `shot`: the release (dmg, power,
## burn, chill, shock, acid). Returns true if it killed.
func wave_hit(shot: Dictionary, z: Zombie, dir: Vector3) -> bool:
	if not is_instance_valid(z) or not z.alive:
		return false
	var torso := z.mesh_of("torso")
	var point := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
	var power := float(shot.get("power", 0.9))
	var a := { "dmg": float(shot.get("dmg", 0.0)), "power": power, "burn": shot.get("burn", false),
		"chill": shot.get("chill", false), "shock": shot.get("shock", false), "acid": shot.get("acid", false) }
	if effects:
		effects.pre_hit(a, z)
	if not z.alive:
		return true   # melted by the acid
	_shake(0.08)
	if gore:
		gore.burst(point, dir, 14, 4.0, _kind(z))
	z.hp -= float(a.dmg)
	var killed := z.hp <= 0.0
	if killed:
		kill(z, "torso", point, dir, power, { "no_pin": true })
	else:
		add_points(POINTS.hit)
		z.hurt(dir, power)
	if effects:
		effects.post_hit(a, z, point)
	return killed


## Sparks off armour where an arrow struck it, and its sound: a ringing clang off it, a crunch through it.
func _armor_spark(point: Vector3, normal: Vector3, glanced: bool) -> void:
	_sound("armor_clang" if glanced else "armor_pierce", point)
	if fx:
		var cols := fx.palette("spark")
		for k in (12 if glanced else 6):
			var d := (normal + Gore.rand_dir() * 0.8).normalized()
			fx.spawn(point, d * randf_range(2.0, 5.0), randf_range(0.02, 0.04), randf_range(0.1, 0.3), cols[randi() % cols.size()], 6.0, 2.0)


func _arrow_zombie(a: Dictionary, z: Zombie, part: String, point: Vector3, normal: Vector3, dir: Vector3, power: float,
		lodge: bool, kind: String) -> String:
	z.hp -= float(a.dmg) * (float(a.get("head", DMG_MULT.head)) if part == "head" else mult(part))
	var pierce := int(a.get("pierce", 0)) > 0 and not lodge
	if pierce:
		a.pierce -= 1
	if z.hp <= 0.0:
		var res := kill(z, part, point, dir, power, { "arrow": a, "no_pin": pierce or lodge or bool(a.get("beam", false)), "normal": normal, "lodge": lodge })
		return "pierce" if pierce else res
	add_points(POINTS.hit)
	z.hurt(dir, power)
	_wound(z.mesh_of(part), point, normal, kind)
	if pierce:
		return "pierce"
	# a strong arrow can take an arm off (it keeps coming) or a leg (it keeps coming, crawling)
	var def := _def(z, part)
	if power > 0.7 and (def.get("arm", false) and roll.call() < 0.65 or def.get("leg", false) and roll.call() < 0.15):
		sever_live(z, part, dir, power)
	return "stick"


## Damage from anything but an arrow or a blade: lightning, fire (web hurtZombie). A survivor staggers
## (unless `quiet`); a kill pays `points` and never pins. Returns true if it killed.
func hurt(z: Zombie, dmg: float, dir: Vector3, power := 0.5, o := {}) -> bool:
	if not is_instance_valid(z) or not z.alive:
		return false
	z.hp -= dmg
	if z.hp > 0.0:
		if not o.get("quiet", false):
			z.hurt(dir, power * 0.5)
		return false
	var torso := z.mesh_of("torso")
	kill(z, "torso", torso.global_position if torso else z.pos + Vector3(0, 1.1, 0), dir, power,
		{ "points": int(o.get("points", POINTS.kill)), "no_pin": true, "quiet": o.get("quiet", false) })
	return true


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
		var hit_dmg := float(w.dmg)
		if Armor.covers(z, "torso"):
			# the blade rings off the plate, battering it: little gets through
			Armor.wear_piece(z, "torso", hit_dmg * Armor.MELEE_WEAR, dir)
			_armor_spark(point, -dir, true)
			hit_dmg *= Armor.MELEE_THROUGH
		else:
			_sound("machete_hit", point)
			if gore:
				gore.burst(point, dir, 38, 7.0, "zombie")
		z.hp -= hit_dmg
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


## THE GAMBLER: an arrow kill, `head` or not. Returns the multiplier for its points (the streak, to
## Bow.GAMBLER_MAX); below the neck the streak's lost.
func gamble(head: bool) -> int:
	if not head:
		if streak >= 2:
			popup("STREAK LOST", false)
		streak = 0
		return 1
	streak += 1
	var m := mini(streak, Bow.GAMBLER_MAX)
	if m >= 2:
		popup("x%d" % m, m >= Bow.GAMBLER_MAX)
	return m


## o: { points?, arrow? (its flight record: pins go in it), no_pin?, lodge? (an explosive arrow: the head
## stays for the blast), quiet? (no popup) }. Returns "stick", "pass" (the head burst, the arrow flies on)
## or "pinned".
func kill(z: Zombie, part: String, point: Vector3, dir: Vector3, power: float, o := {}) -> String:
	stats.kills += 1
	kill_spots.append(point)
	if kill_spots.size() > 32:
		kill_spots.pop_front()
	var def := _def(z, part)
	var head: bool = def.get("head", part == "head")
	var pts := int(o.points) if o.has("points") else (POINTS.head if head else POINTS.kill)
	if bool(bow.get("gambler", false)) and o.has("arrow"):
		pts *= gamble(head)
	add_points(pts)
	var rd := z.die(dir, power)
	if effects:
		effects.on_kill(z, rd, dir)   # a burning body keeps burning, a chilled one shatters
	var quiet: bool = o.get("quiet", false)
	if rd == null:
		if not quiet:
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
	var arrow: Dictionary = o.get("arrow", {})
	var burst: bool = head and power > 0.5 and not o.get("lodge", false) and (bool(arrow.get("burst", false)) or float(roll.call()) < HEAD_BURST)
	if burst:
		arrow["burst"] = true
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
		if not p.is_empty() and not p.destroyed and power > 0.5:
			# the head snapped back on its neck, the arrow left in it, blood out of the wound and the back
			var hb: RigidBody3D = p.body
			var j := (6.0 + 10.0 * power) * minf(3.0, hb.mass)
			rd.impulse(part, Vector3(dir.x * j, j * 0.45, dir.z * j), point)
			if gore:
				gore.burst(point + dir * 0.15, dir, roundi(10.0 + 10.0 * power), 4.0 + 4.0 * power, rd.kind)
				var m := p.mesh as Node3D
				if is_instance_valid(m):
					gore.spurt(m, m.to_local(point), m.global_basis.inverse() * (-dir), 1.2, 30.0, 2.5, rd.kind)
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
	if not popped and result == "stick" and not quiet:
		popup("KILL", false)
	if power > 0.9 and roll.call() < 0.18:
		_slowmo(0.3)
	return result


## An explosive arrow goes off at `at` (spec "Explosive arrow"). `host` is the body it was lodged in
## (a Zombie, a Ragdoll, or null in the world): a living one takes HOST_MULT times the centre damage and
## bursts from the inside if that kills it (else it's maimed and thrown); a body on the ground bursts.
## Everything else within
## BLAST_R that no wall shields takes damage falling off with distance (the web's 170 + 2·dmg at the
## centre, 35% at the edge); survivors are thrown back and can lose legs (crawlers) and arms; bodies on
## the ground are flung. `perks` are the arrow's others (burn, chill, shock: Effects). Returns the kills.
func blast(at: Vector3, dmg: float, host: Object, zombies: Array, corpses: Corpses, surface := "earth", perks := {}) -> int:
	# one shake for the blast, and a light one: the heads it bursts add none (user: "very jarring")
	_shake(0.35)
	var host_zombie := host is Zombie and is_instance_valid(host) and (host as Zombie).alive
	var inside := host_zombie or (host is Ragdoll and is_instance_valid(host) and (host as Ragdoll).sinking <= 0.0)
	# one sound for the whole blast: a body bursting, or a charge going off in the ground or a wall
	_sound("blast" if inside else "blast_ground", at)
	var host_rd: Ragdoll = null
	var kills := 0
	var base := 170.0 + 2.0 * dmg
	_hush = true
	if host_zombie:
		# the one it's lodged in takes the worst of it: it bursts if that kills it, else it's maimed and thrown
		var z: Zombie = host
		var torso := z.mesh_of("torso")
		var dir := _away(at, torso.global_position if torso else z.pos)
		for ap: String in z.armor.keys():
			Armor.wear_piece(z, ap, base * HOST_MULT * Armor.BLAST_WEAR, dir)
		if effects and not perks.is_empty():
			effects.blast_hit(z, perks, dmg)
		z.hp -= base * HOST_MULT
		if z.hp <= 0.0:
			kill(z, "torso", at, dir, 0.3, { "points": POINTS.kill, "no_pin": true, "lodge": true, "quiet": true })
			kills += 1
			host_rd = z.corpse
		else:
			add_points(POINTS.hit)
			_maim(z, at, dir, 1.0)
	elif inside:
		host_rd = host
	var shredded: Array = []
	if host_rd:
		shred(host_rd, at, 1.0, true)
		shredded.append(host_rd)
	for item: Variant in zombies:
		if not is_instance_valid(item):
			continue
		var z := item as Zombie
		if not z.alive or z.rise > 0.0 or z == host:
			continue
		var d := Vector2(z.pos.x - at.x, z.pos.z - at.z).length()
		if d > BLAST_R + z.radius or (grid and grid.wall_between(at.x, at.z, z.pos.x, z.pos.z)):
			continue
		var k := maxf(0.0, 1.0 - d / BLAST_R)
		var dir := _away(at, z.pos)
		for ap: String in z.armor.keys():
			Armor.wear_piece(z, ap, base * (0.35 + 0.65 * k) * Armor.BLAST_WEAR, dir)
		if effects and not perks.is_empty():
			effects.blast_hit(z, perks, dmg)
		z.hp -= base * (0.35 + 0.65 * k)
		if z.hp <= 0.0:
			var torso := z.mesh_of("torso")
			kill(z, "torso", torso.global_position if torso else z.pos, dir, 0.3,
				{ "points": POINTS.kill, "no_pin": true, "quiet": true })
			kills += 1
			if z.corpse:
				# thrown a few metres, not across the map
				z.corpse.add_velocity(Vector3(dir.x * 1.5 * k, 1.5 + 2.5 * k, dir.z * 1.5 * k))
				shred(z.corpse, at, 0.4 + 0.6 * k, false)
				shredded.append(z.corpse)
			continue
		add_points(POINTS.hit)
		_maim(z, at, dir, k)
	if corpses:
		for item: Variant in corpses.list:
			if not is_instance_valid(item):
				continue
			var rd := item as Ragdoll
			if rd.sinking > 0.0 or shredded.has(rd):
				continue
			var m := rd.main()
			if m.is_empty() or m.destroyed or m.body == null:
				continue
			var bp := (m.body as Node3D).global_position
			var d := Vector2(bp.x - at.x, bp.z - at.z).length()
			if d > BLAST_R or (grid and grid.wall_between(at.x, at.z, bp.x, bp.z)):
				continue
			var k := 1.0 - d / BLAST_R
			var dir := _away(at, bp)
			rd.wake()
			rd.add_velocity(Vector3(dir.x * 6.0 * k, 2.0 + 4.0 * k, dir.z * 6.0 * k))
	_hush = false
	if gore:
		if inside and host_rd == null:
			# it lived through it: a gout from the wound, not the whole body
			gore.burst(at, Vector3.UP, 90, 8.0, "zombie")
			gore.gibs(at, Vector3.UP, 6, 6.0, "zombie")
		elif inside:
			gore.burst(at, Vector3.UP, 220, 12.0, "zombie")
			gore.burst(at, Vector3.UP, 70, 5.0, "zombie")
			gore.gibs(at, Vector3.UP, 26, 10.0, "zombie")
			for i in 10:
				var a := randf() * TAU
				var r := randf_range(0.4, 2.3)
				gore.decal_from(at, at.x + sin(a) * r, at.z + cos(a) * r, randf_range(0.2, 0.55), a, randf_range(1.6, 3.2), "zombie")
		else:
			gore.decal(at.x, at.z, randf_range(0.7, 0.95), NAN, 1.0, "dirt")
	if fx:
		fx.blast(at, inside, surface)
	if host_rd:
		popup("BURST")
	if effects and not perks.is_empty():
		effects.after_blast(at, perks, dmg, BLAST_R)
	if kills >= 3:
		popup("%d× BURST" % kills)
	return kills


## A blast survivor `k` of the way in (1 at the centre): limbs can go (each leg half the time, a crawler;
## each arm a third), before the shove, so a lost limb doesn't inherit it on top of its own fling; then
## thrown back and staggered.
func _maim(z: Zombie, at: Vector3, dir: Vector3, k: float) -> void:
	for limb in ["legUL", "legUR", "armUL", "armUR"]:
		if z.off.has(limb) or z.mesh_of(limb) == null:
			continue
		if z.mesh_of(limb).global_position.distance_to(at) > BLAST_R:
			continue
		if roll.call() < (0.5 if limb.begins_with("leg") else 0.35):
			sever_live(z, limb, dir, 0.0)
	z.vel += dir * (4.0 + 8.0 * k)
	z.stagger = maxf(z.stagger, 0.5 + k)


## Blown apart from `at`: the head bursts and the limbs come off (most of them from the inside, fewer
## the further out, `k`), and every piece is thrown away from the blast.
func shred(rd: Ragdoll, at: Vector3, k: float, inside: bool) -> void:
	for p: Dictionary in rd.parts:
		if p.destroyed or p.body == null:
			continue
		var b: RigidBody3D = p.body
		var dir := _away(at, b.global_position)
		if p.joint != null:
			if p.def.get("head", false):
				if roll.call() < (0.7 if inside else 0.3 * k):
					explode_part(rd, p.name, dir)
					continue
			elif p.def.get("limb", false) and roll.call() < (0.85 if inside else 0.5 * k):
				sever_part(rd, p.name, dir, 0.9, "")
		b.sleeping = false
		# pieces land a few metres out (any faster and they're off the screen)
		var sp := (3.0 + 3.0 * randf()) * k if inside else 0.0
		b.linear_velocity += Vector3(dir.x * sp, (3.0 + 2.5 * randf()) * k if inside else 0.0, dir.z * sp)
		b.angular_velocity += Gore.rand_dir() * (8.0 if inside else 5.0) * k
		Ragdoll._cap(b)


## Flat direction from `from` to `to` (a random one if they're on top of each other).
static func _away(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if d.length() < 1e-3:
		var a := randf() * TAU
		return Vector3(sin(a), 0.0, cos(a))
	return d.normalized()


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
			gore.decal_from(pos, pos.x + dir.x * randf_range(1, 4) + randf_range(-1, 1), pos.z + dir.z * randf_range(1, 4) + randf_range(-1, 1),
				randf_range(0.25, 0.6), ang, randf_range(1.5, 3.0), rd.kind)
		var joint: Variant = rd.joint_world(part)
		var par := rd.part(p.parent)
		if joint != null and not par.is_empty() and not par.destroyed:
			var pm: MeshInstance3D = par.mesh
			var lp := pm.to_local(joint)
			gore.spurt(pm, lp, lp, 4.5, 110.0, 1.3, rd.kind)
	rd.destroy_part(part)
	if not _hush:
		_shake(0.5)


## Cut a ragdoll part loose and fling it. `kind`: what the stumps spray ("" the body's own; "ice" when
## a frozen one breaks).
func sever_part(rd: Ragdoll, part: String, dir: Vector3, power: float, label := "DISMEMBERED", kind := "") -> void:
	var joint: Variant = rd.joint_world(part)
	if joint == null or not rd.sever(part):
		return
	stump_fx(rd.part(rd.part(part).parent).get("mesh"), rd.part(part).mesh, joint, dir, kind if kind != "" else rd.kind)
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
	if kind != "ice":   # ice breaking has its own sound (Effects.shatter)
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


## The first living zombie a shot along `dir` from `origin` passes within `tol` m of (its torso, on the
## ground plane), out to `reach` m and with no wall between: aiming past one is aiming at it.
static func on_line(zombies: Array, origin: Vector3, dir: Vector3, reach: float, tol: float, grid: WorldGrid = null) -> Zombie:
	var d := Vector2(dir.x, dir.z)
	if d.length() < 1e-4:
		return null
	d = d.normalized()
	var o := Vector2(origin.x, origin.z)
	var best: Zombie = null
	var bt := reach
	for item: Variant in zombies:
		if not is_instance_valid(item):
			continue
		var z := item as Zombie
		if not z.alive or z.rise > 0.0:
			continue
		var torso := z.mesh_of("torso")
		var c := Vector2(torso.global_position.x, torso.global_position.z) if torso else Vector2(z.pos.x, z.pos.z)
		var t := (c - o).dot(d)
		if t < 0.5 or t > bt or (o + d * t).distance_to(c) > tol:
			continue
		if grid and grid.wall_between(o.x, o.y, c.x, c.y):
			continue
		bt = t
		best = z
	return best


## Aim assist: the living zombie whose torso sits within `px` screen pixels of the cursor (closest).
static func assist(mouse: Vector2, zombies: Array, cam: Camera3D, px := 38.0) -> Zombie:
	var best: Zombie = null
	var best_d := px * px
	for z: Zombie in zombies:
		var torso := z.mesh_of("torso") if z.alive else null
		if torso == null:   # dead, or thrown limp in the air
			continue
		var p := torso.global_transform.origin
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
