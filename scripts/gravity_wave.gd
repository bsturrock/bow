class_name GravityWave
extends Node3D
## A gravity wave out from the hunter (Heaven's Wrath when he's struck, Second Rising as he gets up; user,
## 2026-12-02: "less electricity and more gravity/purple/shockwave"): a purple ring racing out along the
## ground, a lens of warped air swelling and gone, and the ground heaving in a ring as it passes (BhMat's
## bh_quake: flat ground lifts, a trough behind the crest). Game throws the zombies (Zombie.launch).

const SPEED := 15.0             # m/s the ring runs out
const PAST := 4.0               # m it carries on past the reach, fading
const HEAVE := 0.55             # m the ground lifts at the crest, at the start
const VOID := Color("#9a5aff")

var waves: Array = []           # { at, t, reach, ring, lens }
var _ring_mesh: TorusMesh
var _lens_mesh: SphereMesh


func _init() -> void:
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.82
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 48
	_ring_mesh.ring_segments = 6
	_lens_mesh = SphereMesh.new()
	_lens_mesh.radius = 1.0
	_lens_mesh.height = 2.0
	_lens_mesh.radial_segments = 24
	_lens_mesh.rings = 12


static func _mat(col: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.albedo_color = Color(col, a)
	return m


## A wave out from `at`, reaching `reach` m with full force.
func burst(at: Vector3, reach: float) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.material_override = _mat(VOID, 0.9)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(at.x, 0.15, at.z)
	add_child(ring)
	var lens := MeshInstance3D.new()
	lens.mesh = _lens_mesh
	lens.material_override = _mat(Color("#c8a0ff"), 0.3)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.position = Vector3(at.x, 0.9, at.z)
	add_child(lens)
	waves.append({ "at": at, "t": 0.0, "reach": reach, "ring": ring, "lens": lens })


func _process(dt: float) -> void:
	var quake := Vector4.ZERO
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		w.t = float(w.t) + dt
		var r := float(w.t) * SPEED
		var end := float(w.reach) + PAST
		var k := clampf(r / end, 0.0, 1.0)
		var ring: MeshInstance3D = w.ring
		var lens: MeshInstance3D = w.lens
		ring.scale = Vector3(r + 0.2, 1.0 + 2.5 * (1.0 - k), r + 0.2)
		(ring.material_override as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - k)
		var lk := clampf(float(w.t) / 0.35, 0.0, 1.0)
		lens.scale = Vector3.ONE * (0.6 + 3.2 * lk)
		lens.scale.y *= 0.6
		(lens.material_override as StandardMaterial3D).albedo_color.a = 0.3 * (1.0 - lk)
		var at: Vector3 = w.at
		var h := HEAVE * (1.0 - k) * (1.0 - k)
		if h > quake.w:
			quake = Vector4(at.x, at.z, r, h)
		if k >= 1.0:
			ring.queue_free()
			lens.queue_free()
			waves.remove_at(i)
	RenderingServer.global_shader_parameter_set("bh_quake", quake)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("bh_quake", Vector4.ZERO)
