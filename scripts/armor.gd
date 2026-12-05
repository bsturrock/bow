class_name Armor
extends RefCounted
## Armour on zombies, piece by piece: on the head, the torso, and the limbs' upper and lower halves, each its
## own piece with its own strength. An arrow into an armoured part glances off (a clang, sparks; it still chips
## the piece) unless it's hard enough to punch through (the bow's impact: Velocity, RIFT), and then the body
## takes some of it. A piece that's taken all it can falls off with a clatter, and that part is bare from then
## on. The worse a piece gets the darker and looser it hangs. Two kinds: SCRAP (junk: buckets, a barrel lid,
## sheet metal) on ordinary zombies, a random amount of it ("some only a helmet, some a couple pieces, some a
## bunch"), and PLATE, knights' full harness, tougher and harder to punch through ("knights are always done up
## fully"). ACID eats it (Effects), blasts batter it (Combat.blast), the machete knocks it about
## (Combat.melee_strike). Data on the zombie: `z.armor` = { part: { kind, hp, max, node } }.

const PARTS := ["head", "torso", "armUL", "armUR", "armLL", "armLR", "legUL", "legUR", "legLL", "legLR"]
const KINDS := {
	# hp: x the wave's base health; pen: the impact an arrow needs to punch through; chip: what a glancing
	# arrow takes off it (x its damage); through: what the body takes from one that punches through
	"scrap": { "hp": 0.8, "pen": 0.7, "chip": 0.5, "through": 0.6 },
	"plate": { "hp": 2.0, "pen": 0.85, "chip": 0.3, "through": 0.5 },
}
const PEN_WEAR := 0.8           # x its damage: what an arrow punching through takes off the piece
const BEAM_WEAR := 0.2          # x: a RIFT beam goes through, but hardly marks it (it mustn't make armour nothing)
const ACID_WEAR := 2.5          # x the arrow's damage, on top: ACID eats it
const BLAST_WEAR := 1.5         # x a blast's damage to the body: what each piece in reach takes
const MELEE_WEAR := 1.2         # x the machete's damage, to the piece it strikes
const MELEE_THROUGH := 0.3      # x: what the body under it takes
const SCRAP_COLS := ["#5a4636", "#6b3f24", "#55524a", "#3f4447", "#704a2c", "#4c4a3a"]   # rust, tin, galvanised
const PLATE_COL := "#5d6368"    # old steel, gone dull
const PLATE_DARK := "#33373a"
const FALL_LIFE := 14.0         # s a fallen piece lies about before it's cleared


## Scrap for an ordinary zombie: how much is a roll (a helmet alone the likeliest, now and then a lot).
static func scrap_parts(r: float, rng: Callable = randf) -> Array:
	var n := 1 if r < 0.4 else (randi_range_with(rng, 2, 3) if r < 0.75 else randi_range_with(rng, 4, 7))
	var pool: Array = []
	for p: String in PARTS:
		var w := 12.0 if p == "head" else (4.0 if p == "torso" else 1.0)
		pool.append([float(rng.call()) / w, p])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return pool.slice(0, n).map(func(e: Array) -> String: return String(e[1]))


static func randi_range_with(rng: Callable, lo: int, hi: int) -> int:
	return lo + mini(int(float(rng.call()) * (hi - lo + 1)), hi - lo)


## Dress `z` in `kind` on `parts`, strong in proportion to `base_hp` (the wave's).
static func dress(z: Zombie, kind: String, parts: Array, base_hp: float) -> void:
	var k: Dictionary = KINDS[kind]
	var shapes := Shapes.new()
	for p: String in parts:
		var i := z.parts.find(p)
		if i < 0 or z.meshes[i] == null:
			continue
		var m: MeshInstance3D = z.meshes[i]
		var h: Vector3 = z.half[i]
		var node := Node3D.new()
		node.name = "Armor_" + p
		m.add_child(node)
		var col := PLATE_COL if kind == "plate" else String(SCRAP_COLS[randi() % SCRAP_COLS.size()])
		var mat := BhMat.make(BhMat.info({ "color": "#ffffff" }), true, false, true, [])
		var st := Shapes.begin()
		_build(shapes, st, p, h, kind, col)
		var mi := shapes.mesh(st, mat, node)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.rotation = Vector3(randf_range(-0.06, 0.06), randf_range(-0.1, 0.1), randf_range(-0.06, 0.06))
		var hp := base_hp * float(k.hp)
		z.armor[p] = { "kind": kind, "hp": hp, "max": hp, "node": node, "mat": mat, "rest": node.rotation }


static func _build(s: Shapes, st: SurfaceTool, p: String, h: Vector3, kind: String, col: String) -> void:
	var plate := kind == "plate"
	var dark := PLATE_DARK if plate else "#3a3530"
	match p:
		"head":
			if plate:
				# a great helm: a box over the head, a slit for the eyes, a ridge down the crown
				s.ob(st, Vector3(0, h.y * 0.1, 0), h * 2.0 * Vector3(1.22, 1.2, 1.22), Vector3.ZERO, col)
				s.ob(st, Vector3(0, h.y * 0.25, h.z * 1.24), Vector3(h.x * 1.8, h.y * 0.16, 0.02), Vector3.ZERO, "#101010")
				s.ob(st, Vector3(0, h.y * 1.3, 0), Vector3(h.x * 0.25, h.y * 0.2, h.z * 2.3), Vector3.ZERO, dark)
				for side: float in [-1.0, 1.0]:   # breaths
					s.ob(st, Vector3(side * h.x * 0.5, -h.y * 0.3, h.z * 1.24), Vector3(0.02, 0.05, 0.02), Vector3.ZERO, "#101010")
			elif randf() < 0.5:
				# a bucket, upside down, its rim and its handle
				s.ob(st, Vector3(0, h.y * 0.55, 0), h * 2.0 * Vector3(1.2, 0.85, 1.2), Vector3.ZERO, col)
				s.ob(st, Vector3(0, -h.y * 0.25, 0), h * 2.0 * Vector3(1.32, 0.08, 1.32), Vector3.ZERO, dark)
				s.ob(st, Vector3(0, -h.y * 0.5, h.z * 1.2), Vector3(h.x * 2.2, 0.025, 0.025), Vector3.ZERO, dark)
			else:
				# a cooking pot, tipped, its handle off one side
				s.ob(st, Vector3(0, h.y * 0.75, 0), h * 2.0 * Vector3(1.25, 0.6, 1.25), Vector3(0, 0, 0.12), col)
				s.ob(st, Vector3(h.x * 1.6, h.y * 0.9, 0), Vector3(h.x * 1.2, 0.04, 0.06), Vector3(0, 0, 0.12), dark)
		"torso":
			if plate:
				# a breastplate and backplate, a ridge down the front, a skirt of lames under it
				s.ob(st, Vector3.ZERO, h * 2.0 * Vector3(1.2, 1.02, 1.3), Vector3.ZERO, col)
				s.ob(st, Vector3(0, h.y * 0.75, h.z * 1.32), Vector3(0.04, h.y * 0.45, 0.03), Vector3.ZERO, dark)
				# a crusader's tabard over it, front and back, rotted ragged at the hem, the cross faded
				for side: float in [1.0, -1.0]:
					s.ob(st, Vector3(0, -h.y * 0.35, side * h.z * 1.36), Vector3(h.x * 1.7, h.y * 1.7, 0.025), Vector3.ZERO, "#5e2420")
					s.ob(st, Vector3(0, -h.y * 0.25, side * h.z * 1.39), Vector3(h.x * 0.22, h.y * 1.0, 0.02), Vector3.ZERO, "#a89878")
					s.ob(st, Vector3(0, h.y * 0.05, side * h.z * 1.39), Vector3(h.x * 1.0, h.y * 0.18, 0.02), Vector3.ZERO, "#a89878")
					for r in 4:
						s.ob(st, Vector3(h.x * (-0.6 + 0.4 * r), -h.y * (1.25 + 0.12 * (r % 2)), side * h.z * 1.36),
							Vector3(h.x * 0.3, h.y * 0.25, 0.025), Vector3(0, 0, randf_range(-0.3, 0.3)), "#4e1e1a")
				for k in 3:
					s.ob(st, Vector3(0, -h.y * (1.05 + 0.18 * k), 0), h * 2.0 * Vector3(1.25 + 0.04 * k, 0.09, 1.32 + 0.04 * k), Vector3.ZERO,
						col if k % 2 == 0 else dark)
			else:
				# a barrel lid or a car door strapped on the front, rivets round it, a strap behind
				var w := h.x * 2.0 * randf_range(1.0, 1.25)
				var t := h.y * 2.0 * randf_range(0.65, 0.95)
				s.ob(st, Vector3(0, h.y * 0.05, h.z * 1.1), Vector3(w, t, 0.04), Vector3(0, 0, randf_range(-0.15, 0.15)), col)
				for k in 4:
					s.ob(st, Vector3((-1.0 if k % 2 == 0 else 1.0) * w * 0.4, (-1.0 if k < 2 else 1.0) * t * 0.4, h.z * 1.1 + 0.025),
						Vector3(0.025, 0.025, 0.02), Vector3.ZERO, dark)
				s.ob(st, Vector3(0, h.y * 0.3, 0), h * 2.0 * Vector3(1.08, 0.1, 1.08), Vector3.ZERO, "#3b2a1c")
				if randf() < 0.5:   # and one behind
					s.ob(st, Vector3(0, 0, -h.z * 1.1), Vector3(w * 0.8, t * 0.8, 0.04), Vector3.ZERO, String(SCRAP_COLS[randi() % SCRAP_COLS.size()]))
		_:
			var upper := p.begins_with("armU") or p.begins_with("legU")
			if plate:
				# a tube of plate down the limb; a flared cop at the shoulder, the elbow, the knee
				s.ob(st, Vector3.ZERO, h * 2.0 * Vector3(1.3, 0.95, 1.3), Vector3.ZERO, col)
				var cap := Vector3(0, h.y * 0.85 if upper else h.y * 0.9, 0)
				var sz := h * 2.0 * Vector3(1.7 if p.begins_with("armU") else 1.45, 0.3, 1.7 if p.begins_with("armU") else 1.45)
				s.ob(st, cap, sz, Vector3.ZERO, dark if not p.begins_with("armU") else col)
			else:
				# a band of sheet metal wired round it
				var len := randf_range(0.5, 0.8)
				s.ob(st, Vector3(0, randf_range(-0.2, 0.2) * h.y, 0), h * 2.0 * Vector3(1.3, len, 1.3), Vector3(0, randf_range(-0.4, 0.4), 0), col)
				s.ob(st, Vector3(0, h.y * len * 0.9, 0), h * 2.0 * Vector3(1.38, 0.05, 1.38), Vector3.ZERO, "#2a2622")


static func covers(z: Zombie, part: String) -> bool:
	return z.armor.has(part)


static func piece_kind(z: Zombie, part: String, or_else: String) -> String:
	return String(z.armor.get(part, {}).get("kind", or_else))


## An arrow `a` into armoured `part`: "deflect" (it glances off) or "through" (it punches in; `a.dmg` is
## lowered for the body: Combat puts it back). Wears the piece either way; it may fall off.
static func arrow(z: Zombie, part: String, a: Dictionary, point: Vector3, dir: Vector3, roll: Callable = randf) -> String:
	var pc: Dictionary = z.armor[part]
	var k: Dictionary = KINDS[pc.kind]
	var dmg := float(a.dmg)
	var wear := 0.0
	var res := "deflect"
	var shred := float(a.get("shred", 1.0))
	if not a.get("explosive", false) and not a.get("beam", false) and float(roll.call()) < float(a.get("bypass", 0.0)):
		# Velocity: it finds a gap (a seam, a strap, the edge of a plate) and goes into him as if it weren't there
		wear_piece(z, part, dmg * float(k.chip) * 0.25 * shred, dir)
		return "bypass"
	if a.get("explosive", false):
		res = "lodge"   # a charge's head lodges in the joints of it: the blast does the rest
		wear = dmg * float(k.chip)
	elif a.get("beam", false) or float(a.power) >= float(k.pen):
		res = "through"
		wear = dmg * (BEAM_WEAR if a.get("beam", false) else PEN_WEAR)
	else:
		wear = dmg * float(k.chip)
	if a.get("acid", false):
		wear += dmg * ACID_WEAR
	wear_piece(z, part, wear * shred, dir)
	return res


## Take `amount` off a piece; at nothing it falls off (thrown along `dir`). Returns true if it fell.
static func wear_piece(z: Zombie, part: String, amount: float, dir := Vector3.ZERO) -> bool:
	if not z.armor.has(part):
		return false
	var pc: Dictionary = z.armor[part]
	pc.hp = float(pc.hp) - amount
	if float(pc.hp) <= 0.0:
		fall(z, part, dir)
		return true
	_show_wear(pc)
	return false


## Darker, and hanging looser, the worse it gets (and greener while acid's on it: Effects tints it).
static func _show_wear(pc: Dictionary, acid := false) -> void:
	var k := clampf(float(pc.hp) / float(pc.max), 0.0, 1.0)
	var c := Color(1, 1, 1).lerp(Color(0.45, 0.4, 0.36), 1.0 - k)
	if acid:
		c = c.lerp(Color(0.8, 0.85, 0.45), 0.2)   # a sickly film on it, not the zombie's own green
	(pc.mat as ShaderMaterial).set_shader_parameter("albedo", c)
	var loose := (1.0 - k) * (1.0 - k)
	var rest: Vector3 = pc.rest
	(pc.node as Node3D).rotation = rest + Vector3(0.35 * loose, 0.0, 0.5 * loose * (1.0 if rest.y >= 0.0 else -1.0))


## The piece comes away: a loose body of its own, thrown off, clattering; cleared after a while.
static func fall(z: Zombie, part: String, dir := Vector3.ZERO) -> void:
	var pc: Dictionary = z.armor[part]
	z.armor.erase(part)
	var node: Node3D = pc.node
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var host := z.get_parent()
	if host == null:
		node.queue_free()
		return
	var gt := node.global_transform
	var b := RigidBody3D.new()
	b.collision_layer = PhysicsWorld.LAYER_BODY
	b.collision_mask = PhysicsWorld.LAYER_WORLD | PhysicsWorld.LAYER_GROUND
	b.mass = 0.6 if pc.kind == "scrap" else 1.4
	var aabb := AABB()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", false, false):
		aabb = mi.mesh.get_aabb() if aabb.size == Vector3.ZERO else aabb.merge(mi.mesh.get_aabb())
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (aabb.size * gt.basis.get_scale()).max(Vector3.ONE * 0.04)
	cs.shape = bs
	cs.position = aabb.get_center() * gt.basis.get_scale()
	b.add_child(cs)
	host.add_child(b)
	b.global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
	node.reparent(b, true)
	var out := dir.normalized() if dir.length() > 1e-4 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	b.linear_velocity = out * randf_range(1.5, 3.0) + Vector3(0, randf_range(2.0, 3.5), 0)
	b.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	b.get_tree().create_timer(FALL_LIFE).timeout.connect(b.queue_free)
	z.armor_fell.append({ "part": part, "at": gt.origin, "kind": pc.kind })
