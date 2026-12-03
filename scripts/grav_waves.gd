class_name GravWaves
extends Node3D
## GRAVITON's waves (user, 2026-12-03: "shoots gravity waves that go through all enemies... no arrow, but does
## damage to all zombies it hits"). A wave leaves the bow along the ground, a bowed band of warped light
## widening as it goes (W0 to W1 across RANGE), and hits every living zombie it sweeps over once (Combat.wave_hit:
## the bow's damage, the bow's element, a hard shove), and flings the bodies on the ground. It passes through
## them all; a wall between the bow and one keeps that one out of it.

const SPEED := 24.0             # m/s
const RANGE := 15.0             # m
const W0 := 0.6                 # m either side of its line at the release
const W1 := 2.8                 # and at RANGE
const BODY := 0.35              # a zombie's reach into it
const POWER := 0.9              # impact: it throws what it kills
const FAR := 0.25               # its strength (damage, shove) at RANGE, of the release's
const SLOW := 0.35              # and its speed there (user, 2026-12-03: "disappates strength and speed as it gets
                                # farther away - completely disappates at a certain distance or when it hits a wall")
const DIE_T := 0.25             # s to fade where it breaks on a wall
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(0.56, 0.49, 1.0, 1.0);
uniform float fade = 1.0;
void fragment() {
	float edge = smoothstep(0.0, 0.3, 1.0 - abs(UV.x * 2.0 - 1.0));
	float up = 1.0 - UV.y;                      // brightest at the ground
	float ripple = 0.55 + 0.45 * sin(UV.x * 38.0 - TIME * 24.0 + UV.y * 9.0);
	float rim = smoothstep(0.75, 1.0, up) * 0.8;
	ALBEDO = mix(col.rgb, vec3(1.0), rim * 0.6) * 1.6;
	ALPHA = clamp(edge * (up * up * ripple + rim) * fade, 0.0, 1.0);
}
"""

var flying: Array = []          # { nodes: [MeshInstance3D], origin, dir (flat), d, hit: [], shot }
var zombies: Array = []         # Horde's
var corpses: Callable           # func() -> Array of Ragdoll (null: none)
var grid: WorldGrid
var combat: Combat
var fx: Fx
var _mesh: ArrayMesh
var _mats := {}


func _init() -> void:
	_mesh = _band()


## The band: a curve bowed forward at its middle, 1 m either side (scaled to the wave's width), 1.9 m tall.
static func _band() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		var x0 := -1.0 + 2.0 * i / n
		var x1 := -1.0 + 2.0 * (i + 1) / n
		var z0 := 0.35 * (1.0 - x0 * x0)
		var z1 := 0.35 * (1.0 - x1 * x1)
		var a := Vector3(x0, 0.02, z0)
		var b := Vector3(x1, 0.02, z1)
		var c := Vector3(x1, 1.9, z1 - 0.25)
		var d := Vector3(x0, 1.9, z0 - 0.25)
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		for v: Array in [[a, Vector2(u0, 1)], [b, Vector2(u1, 1)], [c, Vector2(u1, 0)], [a, Vector2(u0, 1)], [c, Vector2(u1, 0)], [d, Vector2(u0, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


func _mat(c: Color, alpha: float) -> ShaderMaterial:
	var key := "%s/%s" % [c.to_html(), alpha]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SHADER
		m.shader = sh
		m.set_shader_parameter("col", Color(c, alpha))
		_mats[key] = m
	return _mats[key]


static func half_width(d: float) -> float:
	return lerpf(W0, W1, clampf(d / RANGE, 0.0, 1.0))


## Its strength `d` m out, 1 at the bow to FAR at RANGE.
static func strength(d: float) -> float:
	return lerpf(1.0, FAR, clampf(d / RANGE, 0.0, 1.0))


static func speed_at(d: float) -> float:
	return SPEED * lerpf(1.0, SLOW, clampf(d / RANGE, 0.0, 1.0))


## A release: one wave, or a fan of `shot.shots` (SPLINTERSHOT) Arrows.FAN wide.
func volley(origin: Vector3, dir: Vector3, shot: Dictionary) -> Dictionary:
	var n := maxi(1, int(shot.get("shots", 1)))
	var out := {}
	for k in n:
		var d := dir.rotated(Vector3.UP, (float(k) / (n - 1) - 0.5) * Arrows.FAN * 1.6) if n > 1 else dir
		var w := fire(origin, d, shot)
		if k == (n - 1) >> 1:
			out = w
	return out


func fire(origin: Vector3, dir: Vector3, shot: Dictionary) -> Dictionary:
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 1e-4 else Vector3.FORWARD
	var c := Color(String(shot.get("color", "#8f7dff")))
	var nodes: Array = []
	# one band (user, 2026-12-03: "maybe just one wave"; it had two fainter echoes behind it)
	for layer: Array in [[0.0, 1.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = _mat(c, layer[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("lag", layer[0])
		add_child(mi)
		nodes.append(mi)
	var w := { "nodes": nodes, "origin": Vector3(origin.x, 0.0, origin.z), "dir": flat, "d": 0.0, "hit": [], "shot": shot }
	flying.append(w)
	_place(w)
	return w


func _place(w: Dictionary) -> void:
	var basis := Basis.looking_at(-w.dir, Vector3.UP)   # the band's +z (its bow) along the wave's way
	var fade := (1.0 - smoothstep(RANGE * 0.6, RANGE, float(w.d))) * (float(w.die) / DIE_T if w.has("die") else 1.0)
	for mi: MeshInstance3D in w.nodes:
		var d := maxf(0.0, float(w.d) - float(mi.get_meta("lag")))
		var hw := half_width(d)
		mi.transform = Transform3D(basis.scaled(Vector3(hw, 1.0 + 0.15 * sin(d * 3.0), 1.0)), (w.origin as Vector3) + (w.dir as Vector3) * d)
		mi.visible = d > 0.05
		(mi.material_override as ShaderMaterial).set_shader_parameter("fade", fade)


## Is a point (flat) inside the band the wave swept this frame, between `d0` and `d1` along it?
static func swept(origin: Vector3, dir: Vector3, d0: float, d1: float, at: Vector3, reach := BODY) -> bool:
	var rel := Vector3(at.x - origin.x, 0, at.z - origin.z)
	var along := rel.dot(dir)
	if along < d0 - reach or along > d1 + reach or along < -reach:
		return false
	return (rel - dir * along).length() <= half_width(along) + reach


func update(dt: float) -> void:
	for i in range(flying.size() - 1, -1, -1):
		var w: Dictionary = flying[i]
		if w.has("die"):
			# broken on a wall: fading where it stopped, hitting nothing more
			w.die = float(w.die) - dt
			_place(w)
			if float(w.die) <= 0.0:
				_drop(i)
			continue
		var d0: float = w.d
		w.d = minf(RANGE, d0 + speed_at(d0) * dt)
		var o: Vector3 = w.origin
		var dir: Vector3 = w.dir
		if grid:
			var a := o + dir * d0
			var hit := grid.ray_segment(Vector3(a.x, 0.5, a.z), Vector3(o.x, 0.5, o.z) + dir * float(w.d))
			if grid.wall_between(a.x, a.z, o.x + dir.x * float(w.d), o.z + dir.z * float(w.d)):
				# up against a wall: it goes no farther than the wall
				var stop := float(w.d)
				if not hit.is_empty() and String(hit.collider.kind) in ["building", "stone"]:
					stop = d0 + (float(w.d) - d0) * float(hit.t)
				w.d = stop
				w.die = DIE_T
		for item: Variant in zombies:
			if not is_instance_valid(item):
				continue
			var z := item as Zombie
			if not z.alive or z.rise > 0.0 or w.hit.has(z):
				continue
			if not swept(o, dir, d0, w.d, z.pos):
				continue
			if grid and grid.wall_between(o.x, o.z, z.pos.x, z.pos.z):
				continue
			w.hit.append(z)
			if combat:
				var k := strength((z.pos - o).dot(dir))
				var s: Dictionary = (w.shot as Dictionary).duplicate()
				s.dmg = float(s.get("dmg", 0.0)) * k
				s.power = float(s.get("power", POWER)) * k
				combat.wave_hit(s, z, dir)
		if corpses.is_valid():
			for rd: Variant in corpses.call():
				if not is_instance_valid(rd) or w.hit.has(rd):
					continue
				var r := rd as Ragdoll
				var tp := r.part("torso")
				if tp.is_empty() or not is_instance_valid(tp.body):
					continue
				var at: Vector3 = (tp.body as Node3D).global_position
				if swept(o, dir, d0, w.d, at, 0.6):
					w.hit.append(rd)
					r.wake()
					var k := strength((at - o).dot(dir))
					r.add_velocity((dir * 5.0 + Vector3(0, 2.5, 0)) * k)
		if fx and randf() < 0.9:
			# dust thrown up along its front
			for k in 3:
				var side := dir.cross(Vector3.UP)
				var p := o + dir * float(w.d) + side * randf_range(-1.0, 1.0) * half_width(w.d)
				fx.spawn(p, dir * randf_range(1.0, 3.0) + Vector3(0, randf_range(0.5, 1.5), 0), randf_range(0.05, 0.1),
					randf_range(0.3, 0.6), Color(0.45, 0.42, 0.5, 0.5) if k > 0 else Color(String(w.shot.get("color", "#8f7dff"))), 2.0, 2.0)
		_place(w)
		if w.d >= RANGE:
			_drop(i)


func _drop(i: int) -> void:
	for mi: Node in flying[i].nodes:
		mi.queue_free()
	flying.remove_at(i)


func clear() -> void:
	for w in flying:
		for mi: Node in w.nodes:
			mi.queue_free()
	flying.clear()
