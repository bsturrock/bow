class_name Effects
extends Node3D

const POINTS_KILL := 60
const BURN_T := 4.0
const BURN_TICK := 0.25
const CHILL_T := 3.5
const CHILL_SLOW := 0.45
const FREEZE_T := 2.6
const STUN_T := 0.9
const MAJOR := 0.15
const MINOR := 0.25
const MAJOR_PLUS := 0.25
const MINOR_PLUS := 0.35
const IGNITE_CHANCE := MAJOR + MINOR
const FREEZE_CHANCE := MAJOR
const SLOW_CHANCE := MINOR
const ARC_CHANCE := MAJOR + MINOR
const STUN_CHANCE := MAJOR
const FLARES := 3
const FLARE_REACH := 7.0
const FLARE_T := 0.45
const EXPLODE_CHANCE := 0.3
const PYRE_T := 4.0
const ACID_T := 3.0
const ACID_DPS := 0.3
const ACID_TICK := 0.3
const BLEED_TICK := 0.25
const MELT_CHANCE := FREEZE_CHANCE
const CORRODE_CHANCE := SLOW_CHANCE
const MELT_T := 1.5
const VOID_T := 8.0
const VOID_R := 3.4
const VOID_DMG := 1.1
const VOID_DELAY := 0.14
const HOLE_T := 2.8
const HOLE_R := 8.0
const HOLE_PULL := 7.0
const HOLE_DPS := 0.5
const PATCH_T := 3.5
const PATCH_R := 0.75
const PATCH_TICK := 0.35
const PATCH_DMG := 0.1
const MAX_PATCHES := 90
const SHRAP_R := 6.0
const SHRAP_DMG := 0.45
const ELEMENT_FX := { "ember": "fire", "rime": "ice", "livewire": "zap", "acid": "acid", "void": "void" }
const BOLT_SEG := 9
const BOLT_MAX := 1200
const STRANDS := [
	[0.045, "#ffffff", 1.0],
	[0.09, "#8fc6ff", 0.8],
	[0.16, "#3d6dff", 0.45],
]
const BODY_PARTS := ["torso", "head", "armUL", "armUR", "armLL", "armLR", "legUL", "legUR", "legLL", "legLR"]

var combat: Combat
var fx: Fx
var gore: Gore
var grid: WorldGrid
var zombies: Array = []
var arrows: Arrows
var bow: Dictionary = {}
var bow_tip: Callable
var pyres: Array = []
var melts: Array = []
var bolts: Array = []
var bolt_mm: MultiMesh
var _crust_mesh: BoxMesh
var _crust_mat: Material
var _shell_mat: Material
var _mote_t := 0.0
var roll: Callable = randf
var flames: Array = []
var _blast_took := {}
var bursts: Array = []
var holes: Array = []
var patches: Array = []
var _patch_mesh: CylinderMesh
var shards: Array = []
var _shard_mats: Array = []


func _init() -> void:
	name = "Effects"
	bolt_mm = MultiMesh.new()
	bolt_mm.transform_format = MultiMesh.TRANSFORM_3D
	bolt_mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	bolt_mm.mesh = box
	bolt_mm.instance_count = BOLT_MAX
	bolt_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = bolt_mm
	mi.material_override = BhMat.make(BhMat.info({ "kind": "basic", "flat": false, "blend": "add", "depthWrite": false,
		"fog": false }), true, false, false, [])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e4, -100, -1e4), Vector3(2e4, 200, 2e4))
	add_child(mi)
	_crust_mesh = BoxMesh.new()
	_crust_mesh.size = Vector3.ONE
	_crust_mat = BhMat.make(BhMat.info({ "color": "#c6f3ff", "emissive": "#2a7090", "emissiveIntensity": 1.0,
		"opacity": 0.8, "transparent": true }), false, false, false, [])
	_shell_mat = BhMat.make(BhMat.info({ "color": "#d8f8ff", "emissive": "#4aa8cc", "emissiveIntensity": 1.0,
		"opacity": 0.6, "transparent": true, "depthWrite": false }), false, false, false, [])


func prewarm(at: Vector3) -> void:
	var warm: Array = []
	for mat: Material in [_crust_mat, _shell_mat]:
		var m := _ice(mat)
		m.position = at + Vector3(0, -0.4, 0)
		m.scale = Vector3.ONE * 0.05
		add_child(m)
		warm.append(m)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	for m: MeshInstance3D in warm:
		if is_instance_valid(m):
			m.queue_free()


func pre_hit(a: Dictionary, z: Zombie) -> void:
	if not z.alive:
		return
	var plus := plus_of(a)
	if a.get("burn", false):
		ember(z, float(a.dmg), false, true, plus)
	if a.get("chill", false):
		rime(z, false, plus)
	if a.get("acid", false):
		acid(z, float(a.dmg), true, plus)
	if a.get("void", false):
		void_hit(z, float(a.dmg), plus)


func plus_of(a: Dictionary) -> bool:
	return bool(a.get("element_plus", bow.get("element_plus", false)))


func void_hit(z: Zombie, dmg: float, plus := false) -> void:
	var r: float = roll.call()
	if r < _any(plus):
		mark(z, dmg, r < _major(plus))


func mark(z: Zombie, dmg: float, hole := false) -> void:
	if not z.alive:
		return
	if z.void_mark <= 0.0 and fx:
		fx.burst(z.pos + Vector3(0, 1.1, 0), 10, { "colors": "void", "speed": 1.5, "up": 0.5, "size": [0.04, 0.09], "life": [0.3, 0.6] })
	z.void_mark = VOID_T
	z.void_dmg = maxf(z.void_dmg, dmg)
	z.void_hole = z.void_hole or hole


func acid(z: Zombie, dmg: float, melts := true, plus := false) -> void:
	var r: float = roll.call()
	if r < _major(plus):
		if melts and not z.heavy:
			melt(z)
		else:
			corrode(z, dmg)
	elif r < _any(plus):
		corrode(z, dmg)


func corrode(z: Zombie, dmg: float) -> void:
	if z.acid <= 0.0 and combat:
		combat._sound("acid_hiss", z.pos + Vector3(0, 1.0, 0))
	z.acid = ACID_T
	z.acid_dps = maxf(z.acid_dps, dmg * ACID_DPS)


func bleed(z: Zombie, dmg: float, points: int) -> void:
	if not z.alive:
		return
	var left := z.bleed_dps * z.bleed if z.bleed > 0.0 else 0.0
	z.bleed = Melee.BLEED_T
	z.bleed_dps = (left + dmg) / Melee.BLEED_T
	z.bleed_points = points


func melt(z: Zombie) -> void:
	if not z.alive:
		return
	if z.heavy:
		corrode(z, z.max_hp * 0.002)
		return
	z.melting = true
	if combat == null:
		return
	combat._sound("acid_melt", z.pos + Vector3(0, 0.8, 0))
	combat.hurt(z, z.hp + 1.0, Vector3.UP, 0.1, { "points": POINTS_KILL, "quiet": true })


func post_hit(a: Dictionary, z: Zombie, point: Vector3) -> void:
	if not a.get("shock", false):
		return
	var r: float = roll.call()
	var plus := plus_of(a)
	if r >= _any(plus):
		return
	var locked := r < _major(plus)
	if locked and z.alive:
		stun(z, STUN_T)
	chain(point, z, a, float(a.dmg), 4, 6.0, false, locked)
	if combat:
		combat._sound("zap", point)


static func _major(plus: bool) -> float:
	return MAJOR_PLUS if plus else MAJOR


static func _any(plus: bool) -> float:
	return _major(plus) + (MINOR_PLUS if plus else MINOR)


func ember(z: Zombie, dmg: float, quiet := false, flare := true, plus := false) -> void:
	var r: float = roll.call()
	if r >= _any(plus):
		return
	ignite(z, dmg, quiet)
	if r < _major(plus) and flare:
		flare_from(z, dmg)


func flare_from(z: Zombie, dmg: float) -> void:
	var torso := z.mesh_of("torso")
	var from := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
	var near: Array = []
	for item: Variant in zombies:
		if not is_instance_valid(item):
			continue
		var o := item as Zombie
		if o == z or not o.alive or o.rise > 0.0:
			continue
		var d := Vector2(o.pos.x - z.pos.x, o.pos.z - z.pos.z).length()
		if d < FLARE_REACH and not (grid and grid.wall_between(z.pos.x, z.pos.z, o.pos.x, o.pos.z)):
			near.append([d, o])
	near.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	for k in mini(FLARES, near.size()):
		flames.append({ "a": from, "z": near[k][1], "t": 0.0, "dmg": dmg })
	if not near.is_empty() and combat:
		combat._sound("ignite", from)


func _flames(dt: float) -> void:
	for i in range(flames.size() - 1, -1, -1):
		var f: Dictionary = flames[i]
		f.t = float(f.t) + dt
		var z: Zombie = f.z if is_instance_valid(f.z) else null
		if z == null or not z.alive:
			flames.remove_at(i)
			continue
		var torso := z.mesh_of("torso")
		var to := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
		var k := clampf(float(f.t) / FLARE_T, 0.0, 1.0)
		var a: Vector3 = f.a
		var p := a.lerp(to, k) + Vector3(0, sin(k * PI) * (0.6 + 0.12 * a.distance_to(to)), 0)
		if fx:
			var cols := fx.palette("fire")
			for _n in 3:
				fx.spawn(p + Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf_range(-0.06, 0.06)),
					Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 0.8), randf_range(-0.3, 0.3)), randf_range(0.06, 0.13),
					randf_range(0.18, 0.35), cols[randi() % cols.size()], -1.0, 2.0)
		if k >= 1.0:
			ignite(z, float(f.dmg))
			if fx:
				fx.burst(to, 16, { "speed": 3.0, "up": 1.5, "colors": "fire", "size": [0.05, 0.12], "life": [0.2, 0.5], "drag": 3.0 })
			flames.remove_at(i)


func rime(z: Zombie, quiet := false, plus := false) -> void:
	var r: float = roll.call()
	if r < _major(plus):
		freeze(z, quiet)
	elif r < _any(plus):
		chill(z, quiet)


func on_kill(z: Zombie, rd: Ragdoll, dir: Vector3) -> void:
	if rd and z.melting:
		rd.start_sink()
		melts.append({ "rd": rd, "t": 0.0 })
	elif rd:
		if z.burn > 0.0:
			pyres.append({ "rd": rd, "t": PYRE_T })
		if z.chill > 0.0 or z.frozen > 0.0:
			shatter(rd, dir, z.frozen > 0.0)
	if z.void_mark > 0.0:
		bursts.append({ "at": z.pos + Vector3(0, 1.0, 0), "dmg": z.void_dmg, "hole": z.void_hole, "t": VOID_DELAY })
	z.void_mark = 0.0
	z.void_dmg = 0.0
	z.void_hole = false
	z.burn = 0.0
	z.chill = 0.0
	z.frozen = 0.0
	z.shock = 0.0
	z.acid = 0.0
	z.bleed = 0.0


func blast_hit(z: Zombie, perks: Dictionary, dmg: float) -> void:
	if perks.get("burn", false):
		ember(z, dmg, true, false, plus_of(perks))
		if z.burn > 0.0:
			_blast_took.burn = true
	if perks.get("chill", false):
		rime(z, true, plus_of(perks))
		if z.chill > 0.0:
			_blast_took.chill = true


func after_blast(at: Vector3, perks: Dictionary, dmg: float, reach: float) -> void:
	if perks.get("shock", false):
		var r: float = roll.call()
		if r < _any(plus_of(perks)):
			chain(at, null, perks, dmg, 5, reach + 3.0, true, r < _major(plus_of(perks)))
	if _blast_took.get("burn", false) and combat:
		combat._sound("ignite", at)
	if perks.get("chill", false):
		if _blast_took.get("chill", false) and combat:
			combat._sound("freeze", at)
		if fx:
			fx.burst(at, 60, { "speed": 8.0, "up": 1.0, "colors": "ice", "size": [0.05, 0.14], "life": [0.4, 1.0], "drag": 2.5 })
	_blast_took.clear()


func ignite(z: Zombie, dmg: float, quiet := false) -> void:
	if not z.alive:
		return
	if z.burn <= 0.0 and combat and not quiet:
		combat._sound("ignite", z.pos)
	z.burn = BURN_T
	z.burn_dps = maxf(z.burn_dps, 10.0 + 0.28 * dmg)
	if z.chill > 0.0 or z.frozen > 0.0:
		z.chill = 0.0
		z.frozen = 0.0
		uncrust(z)


func chill(z: Zombie, quiet := false) -> void:
	if not z.alive:
		return
	z.burn = 0.0
	if z.chill <= 0.0 and z.frozen <= 0.0 and combat and not quiet:
		combat._sound("freeze", z.pos, -6.0)
	z.chill = maxf(z.chill, CHILL_T)
	crust(z, 7)


func freeze(z: Zombie, quiet := false) -> void:
	if not z.alive:
		return
	z.burn = 0.0
	z.chill = maxf(z.chill, CHILL_T)
	if z.heavy:
		return
	if z.frozen <= 0.0:
		if combat and not quiet:
			combat._sound("freeze", z.pos)
		encase(z)
	z.frozen = FREEZE_T
	crust(z, 18)


func stun(z: Zombie, t: float) -> void:
	z.stagger = maxf(z.stagger, t)
	z.shock = maxf(z.shock, t)


func crust(z: Zombie, n: int) -> void:
	var avail: Array = BODY_PARTS.filter(func(k: String) -> bool: return z.idx.has(k) and z.mesh_of(k) != null)
	while z.crust.size() < n and not avail.is_empty():
		var k: String = avail[randi() % avail.size()]
		var sz: Vector3 = z.half[z.idx[k]] * 2.0
		var v := Vector3(randf_range(-0.5, 0.5) * sz.x, randf_range(-0.5, 0.5) * sz.y, randf_range(-0.5, 0.5) * sz.z)
		var ax := randi() % 3
		v[ax] = (1.0 if randf() < 0.5 else -1.0) * sz[ax] * 0.5
		var m := _ice(_crust_mat)
		m.position = v
		m.rotation = Vector3(randf() * 3.0, randf() * 3.0, randf() * 3.0)
		m.scale = Vector3.ONE * randf_range(0.1, 0.19) * (1.25 if n > 8 else 1.0)
		z.mesh_of(k).add_child(m)
		z.crust.append(m)


func encase(z: Zombie) -> void:
	for k: String in BODY_PARTS:
		if not z.idx.has(k) or z.mesh_of(k) == null:
			continue
		var sz: Vector3 = z.half[z.idx[k]] * 2.0
		var m := _ice(_shell_mat)
		m.scale = Vector3(sz.x * 1.3 + 0.04, sz.y * 1.15 + 0.04, sz.z * 1.3 + 0.04)
		m.rotation = Vector3(randf_range(-0.1, 0.1), randf_range(-0.2, 0.2), randf_range(-0.1, 0.1))
		z.mesh_of(k).add_child(m)
		z.crust.append(m)
	if fx:
		fx.burst(z.pos + Vector3(0, 1, 0), 30, { "speed": 2.5, "up": 1.5, "colors": "ice", "size": [0.05, 0.11],
			"life": [0.4, 0.9], "drag": 2.0 })


func uncrust(z: Zombie) -> void:
	for m: Variant in z.crust:
		if is_instance_valid(m):
			(m as Node).queue_free()
	z.crust.clear()


func _ice(mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _crust_mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func shatter(rd: Ragdoll, dir: Vector3, frozen: bool) -> void:
	var m := rd.main()
	var at: Vector3 = (m.body as Node3D).global_position if not m.is_empty() and m.body else rd.global_position
	if fx:
		fx.burst(at, 70 if frozen else 35, { "speed": 6.0, "up": 3.0, "colors": "ice", "size": [0.05, 0.16],
			"life": [0.5, 1.2], "grav": 12.0, "drag": 1.0 })
	if gore:
		gore.gibs(at, dir, 14 if frozen else 6, 7.0, "ice")
	if combat:
		combat._sound("shatter", at)
		for p: Dictionary in rd.parts:
			if p.destroyed or p.joint == null or p.body == null or p.name == m.get("name", ""):
				continue
			if randf() < (0.85 if frozen else (0.4 if p.def.get("limb", false) else 0.0)):
				var away := Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)).normalized()
				combat.sever_part(rd, p.name, away, 0.6, "", "ice")
		if frozen:
			combat.popup("SHATTERED")


func chain(from: Vector3, first: Zombie, perks: Dictionary, dmg: float, hops: int, reach: float, sound := true, lock := false) -> int:
	var hit: Array = [first] if first else []
	var last := from
	var n := 0
	for _hop in hops:
		var best: Zombie = null
		var bd := reach
		for item: Variant in zombies:
			if not is_instance_valid(item):
				continue
			var z := item as Zombie
			if not z.alive or z.rise > 0.0 or hit.has(z):
				continue
			var d := Vector2(z.pos.x - last.x, z.pos.z - last.z).length()
			if d < bd and not (grid and grid.wall_between(last.x, last.z, z.pos.x, z.pos.z)):
				bd = d
				best = z
		if best == null:
			break
		hit.append(best)
		var torso := best.mesh_of("torso")
		var to := torso.global_position if torso else best.pos + Vector3(0, 1.1, 0)
		bolt(last, to)
		if fx:
			fx.burst(to, 14, { "speed": 4.0, "up": 1.0, "colors": "zap", "size": [0.03, 0.07], "life": [0.15, 0.35], "drag": 4.0 })
		if perks.get("burn", false):
			ember(best, dmg, false, false, plus_of(perks))
		if perks.get("chill", false):
			rime(best, false, plus_of(perks))
		if perks.get("void", false):
			void_hit(best, dmg, plus_of(perks))
		if lock:
			stun(best, STUN_T)
		var dir := Vector3(to.x - last.x, 0.0, to.z - last.z)
		dir = dir.normalized() if dir.length() > 1e-4 else Vector3.FORWARD
		if combat:
			combat.hurt(best, 0.6 * dmg + 15.0, dir, 0.45, { "points": POINTS_KILL })
		last = to
		n += 1
	if n > 0 or first:
		if combat and sound:
			combat._sound("zap", from)
		if fx:
			fx.flash(from, Color("#7fb8ff"), 9.0, 0.2)
	return n


func bolt(a: Vector3, b: Vector3, life := 0.24, sparks := true) -> void:
	var strands: Array = []
	for _s in STRANDS.size():
		var arr := PackedVector3Array()
		arr.resize(BOLT_SEG)
		strands.append(arr)
	var bl := { "a": a, "b": b, "strands": strands, "t": 0.0, "jit": 0.0, "life": life }
	_jitter(bl)
	bolts.append(bl)
	if not sparks or fx == null:
		return
	var cols := fx.palette("zap")
	var l := a.distance_to(b)
	var s := 0.0
	while s < l:
		var w := a.lerp(b, s / l) + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
		fx.spawn(w, Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)), randf_range(0.05, 0.1),
			randf_range(0.1, 0.25), cols[randi() % cols.size()], 0.0, 1.0)
		s += 0.18
	fx.burst(b, 10, { "speed": 4.0, "up": 2.0, "colors": "zap", "size": [0.04, 0.09], "life": [0.15, 0.35], "grav": 9.0 })


func _jitter(bl: Dictionary) -> void:
	var a: Vector3 = bl.a
	var b: Vector3 = bl.b
	var amp := minf(0.45, 0.12 + a.distance_to(b) * 0.06)
	for k in STRANDS.size():
		var arr: PackedVector3Array = bl.strands[k]
		var last := BOLT_SEG - 1
		for i in BOLT_SEG:
			var t := float(i) / last
			var e := 0.0 if i == 0 or i == last else amp * (0.55 if k == 0 else 1.0) * sqrt(sin(PI * t))
			arr[i] = a.lerp(b, t) + Vector3(randf_range(-e, e), randf_range(-e, e), randf_range(-e, e))
		bl.strands[k] = arr


func _draw_bolts() -> void:
	var n := 0
	for bl: Dictionary in bolts:
		var k := maxf(0.0, 1.0 - float(bl.t) / float(bl.life))
		var flick := 0.6 + 0.4 * randf()
		for s in STRANDS.size():
			var w: float = STRANDS[s][0]
			var col: Color = Color(String(STRANDS[s][1])).srgb_to_linear() * float(STRANDS[s][2]) * k * flick
			col.a = 1.0
			var arr: PackedVector3Array = bl.strands[s]
			for i in BOLT_SEG - 1:
				if n >= BOLT_MAX:
					break
				var p0 := arr[i]
				var p1 := arr[i + 1]
				var l := p0.distance_to(p1)
				if l < 1e-4:
					continue
				var zax := (p1 - p0) / l
				var xax := zax.cross(Vector3.UP)
				xax = xax.normalized() if xax.length() > 1e-3 else Vector3.RIGHT
				var yax := zax.cross(xax)
				bolt_mm.set_instance_transform(n, Transform3D(Basis(xax * w, yax * w, zax * (l + w * 0.6)), (p0 + p1) / 2.0))
				bolt_mm.set_instance_color(n, col)
				n += 1
	bolt_mm.visible_instance_count = n


func update(dt: float) -> void:
	for item: Variant in zombies:
		if not is_instance_valid(item):
			continue
		var z := item as Zombie
		if z.alive:
			if z.air == null:
				_statuses(z, dt)
	_update_pyres(dt)
	_update_melts(dt)
	for i in range(bolts.size() - 1, -1, -1):
		var bl: Dictionary = bolts[i]
		bl.t += dt
		bl.jit -= dt
		if bl.jit <= 0.0:
			bl.jit = 0.035
			_jitter(bl)
		if bl.t >= bl.life:
			bolts.remove_at(i)
	_draw_bolts()
	_trails(dt)
	_flames(dt)
	_void(dt)
	_patches(dt)
	_shards(dt)


func _void(dt: float) -> void:
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b.t = float(b.t) - dt
		if float(b.t) > 0.0:
			continue
		bursts.remove_at(i)
		var at: Vector3 = b.at
		if b.hole:
			_open_hole(at, float(b.dmg))
		if fx:
			fx.burst(at, 46, { "colors": "void", "speed": 7.0, "up": 1.0, "size": [0.05, 0.14], "life": [0.25, 0.6], "drag": 3.0 })
			fx.flash(at, Color("#a46aff"), 4.0, 0.35, VOID_R * 2.5)
		if combat:
			combat._sound("rift_shot", at)
			for item: Variant in zombies.duplicate():
				if not is_instance_valid(item):
					continue
				var z := item as Zombie
				if not z.alive:
					continue
				var d := Vector2(z.pos.x - at.x, z.pos.z - at.z).length()
				if d > VOID_R or (grid and grid.wall_between(at.x, at.z, z.pos.x, z.pos.z)):
					continue
				var dir := (z.pos - at).normalized() if d > 0.05 else Vector3.UP
				combat.hurt(z, float(b.dmg) * VOID_DMG * (1.0 - 0.5 * d / VOID_R), dir, 0.7)
	for i in range(holes.size() - 1, -1, -1):
		var h: Dictionary = holes[i]
		h.t = float(h.t) + dt
		var at: Vector3 = h.at
		var k := clampf(float(h.t) / 0.3, 0.0, 1.0) * clampf((HOLE_T - float(h.t)) / 0.4, 0.0, 1.0)
		var n: Node3D = h.node
		if is_instance_valid(n):
			n.scale = Vector3.ONE * maxf(0.01, k)
			n.rotate_y(dt * 5.0)
		if float(h.t) >= HOLE_T:
			if is_instance_valid(n):
				n.queue_free()
			holes.remove_at(i)
			if fx:
				fx.burst(at, 30, { "colors": "void", "speed": 5.0, "up": 0.5, "size": [0.05, 0.12], "life": [0.2, 0.5] })
			continue
		h.tick = float(h.tick) - dt
		var bite := float(h.tick) <= 0.0
		if bite:
			h.tick = 0.25
		for item: Variant in zombies.duplicate():
			if not is_instance_valid(item):
				continue
			var z := item as Zombie
			if not z.alive or z.air or z.rise > 0.0 or z.frozen > 0.0 or z.heavy:
				continue
			var to := Vector3(at.x - z.pos.x, 0, at.z - z.pos.z)
			var d := to.length()
			if d > HOLE_R:
				continue
			if d > 0.5:
				var sp := maxf(1.5, HOLE_PULL * (1.0 - d / HOLE_R))
				var np := z.pos + to / d * minf(sp * dt, d - 0.5)
				z.pos = grid.resolve(np, z.radius) if grid else np
				z.vel = Vector3.ZERO
				z.stagger = maxf(z.stagger, 0.12)
			if bite and d < 1.4 and combat:
				combat.hurt(z, float(h.dmg) * HOLE_DPS * 0.25, Vector3.UP, 0.0, { "quiet": true })
		if fx and randf() < 0.9:
			for j in 3:
				var a := randf() * TAU
				var r := randf_range(2.0, HOLE_R * 0.8)
				var p := at + Vector3(cos(a) * r, randf_range(-0.6, 0.8), sin(a) * r)
				var cols := fx.palette("void")
				fx.spawn(p, (at - p).normalized() * r * 2.2 + Vector3(-sin(a), 0, cos(a)) * 3.0, randf_range(0.04, 0.09), 0.45,
					cols[randi() % cols.size()], 0.0, 0.5)


func _open_hole(at: Vector3, dmg: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 16
	sm.rings = 8
	core.mesh = sm
	core.material_override = Grey.mat("#05030a")
	n.add_child(core)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.95
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = Grey.glow("#a46aff")
	ring.rotation = Vector3(0.35, 0, 0.2)
	n.add_child(ring)
	n.scale = Vector3.ONE * 0.01
	holes.append({ "at": at, "dmg": dmg, "t": 0.0, "tick": 0.0, "node": n })
	if combat:
		combat._sound("graviton", at)


func patch(at: Vector3, el: String, a: Dictionary) -> void:
	if not Bow.PERKS.has(el):
		return
	if patches.size() >= MAX_PATCHES:
		var old: Dictionary = patches.pop_front()
		if is_instance_valid(old.node):
			(old.node as Node3D).queue_free()
	if _patch_mesh == null:
		_patch_mesh = CylinderMesh.new()
		_patch_mesh.top_radius = PATCH_R
		_patch_mesh.bottom_radius = PATCH_R
		_patch_mesh.height = 0.02
		_patch_mesh.radial_segments = 10
		_patch_mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = _patch_mesh
	mi.material_override = Grey.glow(String(Bow.PERKS[el].color))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, 0.02, 0)
	mi.rotation.y = randf() * TAU
	add_child(mi)
	patches.append({ "at": at, "el": el, "dmg": float(a.get("dmg", 0.0)), "t": PATCH_T, "tick": randf() * PATCH_TICK, "node": mi })


func _patches(dt: float) -> void:
	for i in range(patches.size() - 1, -1, -1):
		var p: Dictionary = patches[i]
		p.t = float(p.t) - dt
		var mi: Node3D = p.node
		if float(p.t) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			patches.remove_at(i)
			continue
		var k := clampf(float(p.t) / 0.8, 0.0, 1.0)
		if is_instance_valid(mi):
			mi.scale = Vector3(k, 1.0, k)
		var at: Vector3 = p.at
		if fx and randf() < dt * 3.0:
			var cols := fx.palette(String(ELEMENT_FX.get(p.el, "spark")))
			fx.spawn(at + Vector3(randf_range(-0.5, 0.5), 0.05, randf_range(-0.5, 0.5)), Vector3(0, randf_range(0.6, 1.4), 0), randf_range(0.03, 0.07),
				randf_range(0.4, 0.8), cols[randi() % cols.size()], -0.2, 1.0)
		p.tick = float(p.tick) - dt
		if float(p.tick) > 0.0:
			continue
		p.tick = PATCH_TICK
		for item: Variant in zombies.duplicate():
			if not is_instance_valid(item):
				continue
			var z := item as Zombie
			if not z.alive or z.air:
				continue
			if Vector2(z.pos.x - at.x, z.pos.z - at.z).length() > PATCH_R + z.radius:
				continue
			var dmg := float(p.dmg)
			match String(p.el):
				"ember":
					if z.burn <= 0.0:
						ignite(z, dmg, true)
				"rime":
					chill(z, true)
				"livewire":
					stun(z, 0.3)
					if randf() < 0.3:
						bolt(at + Vector3(0, 0.1, 0), z.pos + Vector3(0, 1.0, 0), 0.12, false)
				"acid":
					corrode(z, dmg)
				"void":
					mark(z, dmg)
			if combat:
				combat.hurt(z, dmg * PATCH_DMG, Vector3.ZERO, 0.0, { "quiet": true })


func shrapnel(a: Dictionary, point: Vector3, dir: Vector3) -> void:
	var f := Vector3(dir.x, 0, dir.z)
	if f.length_squared() < 1e-4:
		return
	f = f.normalized()
	var dmg := float(a.get("dmg", 0.0)) * SHRAP_DMG
	for k in 9:
		var d := f.rotated(Vector3.UP, randf_range(-0.42, 0.42))
		_shard(point, d * randf_range(14.0, 18.0) + Vector3(0, randf_range(-0.5, 1.2), 0))
	if fx:
		var cols := fx.palette("spark")
		for k in 10:
			fx.spawn(point, f.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(3.0, 7.0) + Vector3(0, randf_range(0.0, 2.0), 0),
				randf_range(0.03, 0.06), randf_range(0.2, 0.4), cols[randi() % cols.size()], 6.0, 2.0)
	if combat:
		combat._sound("armor_pierce", point)
	for item: Variant in zombies.duplicate():
		if not is_instance_valid(item):
			continue
		var z := item as Zombie
		if not z.alive:
			continue
		var to := Vector3(z.pos.x - point.x, 0, z.pos.z - point.z)
		var along := to.dot(f)
		if along < 0.6 or along > SHRAP_R:
			continue
		var lat := (to - f * along).length()
		if lat > 0.45 + along * 0.4:
			continue
		if combat:
			combat.hurt(z, dmg * (1.0 - 0.4 * along / SHRAP_R), f, 0.45)


func _shard(at: Vector3, v: Vector3) -> void:
	if _shard_mats.is_empty():
		for c: Array in [[Color(1, 1, 0.96), 0.95], [Color(1, 0.97, 0.85), 0.35]]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.disable_fog = true
			m.albedo_color = Color(c[0].r, c[0].g, c[0].b, c[1])
			_shard_mats.append(m)
	var n := Node3D.new()
	for part: Array in [[Vector3(0.035, 0.035, 0.6), 0], [Vector3(0.1, 0.1, 0.8), 1]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.material_override = _shard_mats[part[1]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	add_child(n)
	n.position = at
	shards.append({ "node": n, "vel": v, "t": 0.0, "life": SHRAP_R / v.length() })
	_aim_shard(shards[-1])


func _aim_shard(s: Dictionary) -> void:
	var n: Node3D = s.node
	var v: Vector3 = s.vel
	if v.length_squared() > 1e-4:
		n.basis = Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT)


func _shards(dt: float) -> void:
	for i in range(shards.size() - 1, -1, -1):
		var s: Dictionary = shards[i]
		s.t = float(s.t) + dt
		var n: Node3D = s.node
		if float(s.t) >= float(s.life) or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			shards.remove_at(i)
			continue
		s.vel = (s.vel as Vector3) + Vector3(0, -6.0, 0) * dt
		n.position += (s.vel as Vector3) * dt
		_aim_shard(s)
		var k := 1.0 - float(s.t) / float(s.life)
		n.scale = Vector3(1.0, 1.0, 0.4 + 0.6 * k)


func _statuses(z: Zombie, dt: float) -> void:
	if z.void_mark > 0.0:
		z.void_mark -= dt
		if z.void_mark <= 0.0:
			z.void_dmg = 0.0
			z.void_hole = false
		elif fx and randf() < dt * (6.0 if z.void_hole else 3.0):
			var cols := fx.palette("void")
			fx.spawn(z.pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.6, 1.6), randf_range(-0.25, 0.25)), Vector3(0, 0.6, 0),
				randf_range(0.03, 0.07), 0.5, cols[randi() % cols.size()], -0.3, 1.0)
	if z.acid > 0.0:
		z.acid -= dt
		if fx and randf() < 0.6:
			var torso := z.mesh_of("torso")
			var t := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
			var cols := fx.palette("acid" if randf() < 0.6 else "fume")
			fx.spawn(t + Vector3(randf_range(-0.25, 0.25), randf_range(-0.5, 0.5), randf_range(-0.25, 0.25)),
				Vector3(randf_range(-0.2, 0.2), randf_range(0.3, 1.0), randf_range(-0.2, 0.2)), randf_range(0.05, 0.12),
				randf_range(0.4, 0.8), cols[randi() % cols.size()], -0.3, 1.5, 0.2)
		z.acid_tick += dt
		if z.acid_tick >= ACID_TICK:
			z.acid_tick -= ACID_TICK
			for ap: String in z.armor.keys():
				if not Armor.wear_piece(z, ap, z.acid_dps * ACID_TICK * Armor.ACID_WEAR):
					Armor._show_wear(z.armor[ap], true)
			if combat and combat.hurt(z, z.acid_dps * ACID_TICK, Vector3.UP, 0.1, { "points": POINTS_KILL, "quiet": true }):
				return
	if z.bleed > 0.0 and _bleeding(z, dt):
		return
	if z.burn > 0.0:
		z.burn -= dt
		if fx:
			var torso := z.mesh_of("torso")
			var t := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
			var cols := fx.palette("fire")
			z.flame_t += dt * 110.0 * z.body_scale
			while z.flame_t >= 1.0:
				z.flame_t -= 1.0
				fx.spawn(t + Vector3(randf_range(-0.25, 0.25), randf_range(-0.45, 0.6), randf_range(-0.25, 0.25)),
					Vector3(randf_range(-0.3, 0.3), randf_range(1.4, 3.0), randf_range(-0.3, 0.3)), randf_range(0.1, 0.24),
					randf_range(0.22, 0.5), cols[randi() % cols.size()], -1.0, 2.2)
			if randf() < 0.25:
				var sm := fx.palette("smoke")
				fx.spawn(t + Vector3(0, 0.8, 0), Vector3(randf_range(-0.2, 0.2), randf_range(1.0, 1.8), randf_range(-0.2, 0.2)),
					randf_range(0.12, 0.22), randf_range(0.8, 1.4), sm[randi() % sm.size()], -0.5, 1.5, 0.3)
		z.burn_tick += dt
		if z.burn_tick >= BURN_TICK:
			z.burn_tick -= BURN_TICK
			if combat and combat.hurt(z, z.burn_dps * BURN_TICK, Vector3.UP, 0.2, { "points": POINTS_KILL, "quiet": true }):
				return
	if z.frozen > 0.0:
		z.frozen -= dt
		if z.frozen <= 0.0:
			z.frozen = 0.0
			z.chill = maxf(z.chill, 1.2)
			uncrust(z)
			crust(z, 5)
			if fx:
				fx.burst(z.pos + Vector3(0, 1, 0), 16, { "speed": 2.0, "up": 1.0, "colors": "ice", "size": [0.05, 0.1],
					"life": [0.3, 0.6], "grav": 8.0 })
			if combat:
				combat._sound("shatter", z.pos)
	if z.chill > 0.0:
		z.chill -= dt
		if fx and randf() < 0.45:
			var cols := fx.palette("ice")
			fx.spawn(Vector3(z.pos.x + randf_range(-0.3, 0.3), randf_range(0.3, 1.6) * z.body_scale, z.pos.z + randf_range(-0.3, 0.3)),
				Vector3(0, randf_range(-0.3, 0.1), 0), randf_range(0.05, 0.1), randf_range(0.4, 0.9), cols[randi() % cols.size()], 0.0, 1.0)
		if z.chill <= 0.0 and z.frozen <= 0.0:
			z.chill = 0.0
			uncrust(z)
	if z.shock > 0.0:
		z.shock = maxf(0.0, z.shock - dt)
		if fx and randf() < 0.5:
			var torso := z.mesh_of("torso")
			var t := torso.global_position if torso else z.pos + Vector3(0, 1.1, 0)
			var cols := fx.palette("zap")
			fx.spawn(t + Vector3(randf_range(-0.25, 0.25), randf_range(-0.3, 0.4), randf_range(-0.25, 0.25)),
				Vector3(randf_range(-2, 2), randf_range(-1, 2), randf_range(-2, 2)), randf_range(0.04, 0.08),
				randf_range(0.08, 0.2), cols[randi() % cols.size()], 4.0, 3.0)
			var head := z.mesh_of("head")
			var leg := z.mesh_of("legLL" if randf() < 0.5 else "legLR")
			if head and leg and randf() < 0.25:
				bolt(head.global_position, leg.global_position, 0.1, false)


func _bleeding(z: Zombie, dt: float) -> bool:
	var step := minf(dt, z.bleed)
	z.bleed -= dt
	z.bleed_tick += step
	if z.bleed <= 0.0:
		z.bleed = 0.0
	if z.bleed_tick < BLEED_TICK and z.bleed > 0.0:
		return false
	var dmg := z.bleed_dps * z.bleed_tick
	z.bleed_tick = 0.0
	if gore:
		var torso := z.mesh_of("torso")
		gore.burst(torso.global_position if torso else z.pos + Vector3(0, 1.0, 0), Vector3.DOWN, 3, 1.5, "zombie")
	if z.bleed <= 0.0:
		z.bleed_dps = 0.0
	return combat != null and combat.hurt(z, dmg, Vector3.UP, 0.05, { "points": z.bleed_points, "quiet": true })


func _update_melts(dt: float) -> void:
	for i in range(melts.size() - 1, -1, -1):
		var m: Dictionary = melts[i]
		m.t += dt
		var rd: Ragdoll = m.rd if is_instance_valid(m.rd) else null
		if rd == null or m.t >= MELT_T:
			if rd:
				rd.queue_free()
			melts.remove_at(i)
			continue
		var k := clampf(m.t / MELT_T, 0.0, 1.0)
		for part: Dictionary in rd.parts:
			var mesh: Node3D = part.mesh
			if mesh == null or not is_instance_valid(mesh):
				continue
			mesh.scale = Vector3(1.0 + 0.3 * k, maxf(0.05, 1.0 - k), 1.0 + 0.3 * k) * maxf(0.2, 1.0 - 0.6 * k * k)
			if fx and randf() < 0.5 * (1.0 - k * 0.5):
				var cols := fx.palette("acid" if randf() < 0.5 else "fume")
				fx.spawn(mesh.global_position + Vector3(randf_range(-0.15, 0.15), 0.05, randf_range(-0.15, 0.15)),
					Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.6), randf_range(-0.3, 0.3)), randf_range(0.08, 0.2),
					randf_range(0.5, 1.1), cols[randi() % cols.size()], -0.4, 1.4, 0.35)


func _update_pyres(dt: float) -> void:
	for i in range(pyres.size() - 1, -1, -1):
		var p: Dictionary = pyres[i]
		p.t -= dt
		var rd: Ragdoll = p.rd if is_instance_valid(p.rd) else null
		if p.t <= 0.0 or rd == null or rd.sinking > 0.0:
			pyres.remove_at(i)
			continue
		if fx == null:
			continue
		var k := minf(1.0, float(p.t) / 1.5)
		var cols := fx.palette("fire")
		for part: Dictionary in rd.parts:
			if part.destroyed or part.body == null or randf() > 0.35 * k:
				continue
			var b := (part.body as Node3D).global_position
			fx.spawn(b + Vector3(randf_range(-0.12, 0.12), 0.05, randf_range(-0.12, 0.12)),
				Vector3(randf_range(-0.2, 0.2), randf_range(0.8, 2.0), randf_range(-0.2, 0.2)), randf_range(0.09, 0.2),
				randf_range(0.25, 0.5), cols[randi() % cols.size()], -1.0, 2.0)


func _trails(dt: float) -> void:
	if arrows == null or fx == null:
		return
	for a: Dictionary in arrows.flying:
		var kinds: Array = []
		for k: Array in [["burn", "fire"], ["chill", "ice"], ["shock", "zap"], ["acid", "acid"], ["explosive", "spark"]]:
			if a.get(k[0], false):
				kinds.append(k[1])
		if kinds.is_empty():
			continue
		var stp: Vector3 = a.vel * dt
		for _k in mini(3, 1 + floori(stp.length() / 0.6)):
			var nm: String = kinds[randi() % kinds.size()]
			var cols := fx.palette(nm)
			var t := randf()
			fx.spawn(a.pos - stp * t + Vector3(randf_range(-0.04, 0.04), randf_range(-0.04, 0.04), randf_range(-0.04, 0.04)),
				Vector3(0, 0.6 if nm == "fire" else (-0.3 if nm == "acid" else 0.0), 0), randf_range(0.03, 0.06), randf_range(0.12, 0.28),
				cols[randi() % cols.size()], 0.0, 2.0)


func _motes(dt: float) -> void:
	if fx == null or not bow_tip.is_valid() or (bow.get("perks", []) as Array).is_empty():
		return
	var cols: Array = Bow.perk_colors(bow)
	_mote_t -= dt
	while _mote_t <= 0.0:
		_mote_t += 0.03
		var at: Vector3 = bow_tip.call()
		if at == Vector3.INF:
			return
		fx.spawn(at + Vector3(randf_range(-0.08, 0.08), randf_range(-0.55, 0.15), randf_range(-0.08, 0.08)),
			Vector3(randf_range(-0.2, 0.2), randf_range(0.3, 0.8), randf_range(-0.2, 0.2)), randf_range(0.03, 0.06),
			randf_range(0.35, 0.8), Color(String(cols[randi() % cols.size()])).srgb_to_linear(), 0.0, 1.5)


func clear() -> void:
	pyres.clear()
	bursts.clear()
	for h: Dictionary in holes:
		if is_instance_valid(h.node):
			(h.node as Node3D).queue_free()
	holes.clear()
	for p: Dictionary in patches:
		if is_instance_valid(p.node):
			(p.node as Node3D).queue_free()
	patches.clear()
	for sd: Dictionary in shards:
		if is_instance_valid(sd.node):
			(sd.node as Node3D).queue_free()
	shards.clear()
	bolts.clear()
	bolt_mm.visible_instance_count = 0
