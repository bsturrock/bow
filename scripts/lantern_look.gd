class_name LanternLook
extends Node3D

const ROPE := Color("#8a7450")
const GLOW := Color("#ffb867")
const GLOW_LIGHT := 0.9
const GLOW_ALPHA := 0.32
const GLOW_RANGE := 3.4
const GLOW_FADE := 0.6
const BREATHE_T := 3.6
const WRAP_X := -0.35
const SOUNDS := {
	"rope_taken": "lantern_rope_creak", "rope_lowered": "lantern_rope_drop", "hatch_barred": "door_try_locked",
	"lantern_taken": "lantern_lift", "unhooked": "lantern_lift", "dipped": "lantern_dip", "died": "lantern_die",
	"lamp_caught": "lantern_lamp_catch", "round_lost": "lantern_lamps_out", "chest_taken": "lantern_chest_lift",
	"chest_returned": "lantern_chest_set", "hung": "lantern_hang", "hooked": "lantern_hang",
}
const LADDER := ["ladder", "attic_hatch"]

var lantern: Lantern
var sfx: Sfx
var cleat_coil: Node3D
var well_rope: Node3D
var glow_light: OmniLight3D
var glow_disc: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _glow := 0.0
var _t := 0.0


func setup(lantern_: Lantern, sfx_: Sfx) -> LanternLook:
	lantern = lantern_
	sfx = sfx_
	var d := lantern.data
	if d.has("cleat"):
		cleat_coil = LanternLook.coil()
		cleat_coil.position = (d.cleat.at as Vector3) + Vector3(0.03, -0.02, 0)
		add_child(cleat_coil)
	if d.has("well"):
		_build_well(d.well.at)
	return self


static func coil() -> Node3D:
	var root := Node3D.new()
	root.name = "RopeCoil"
	var sh := Shapes.new()
	var st := Shapes.begin()
	for k in 3:
		var a := Vector3(1, 0.12 * (k - 1), 0.18 * (k - 1)).normalized()
		sh.ring(st, Vector3(0.012 * k, -0.15 - 0.012 * k, 0.012 * (k - 1)), a, 0.1, 0.124, 0.024, ROPE.darkened(0.06 * k), 14)
	sh.tube(st, Vector3(0.02, -0.26, 0.05), Vector3(0.03, -0.5, 0.09), 0.012, ROPE.darkened(0.1), 6)
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	sh.free_root()
	return root


func _build_well(at: Vector3) -> void:
	well_rope = Node3D.new()
	well_rope.name = "WellRope"
	well_rope.position = Vector3(at.x, 0, at.z)
	add_child(well_rope)
	var sh := Shapes.new()
	var st := Shapes.begin()
	var y := MapBuilder.WELL_WINDLASS_Y
	for k in 3:
		sh.ring(st, Vector3(WRAP_X + 0.03 * (k - 1), y, 0), Vector3(1, 0, 0.08 * (k - 1)).normalized(), 0.086, 0.106, 0.022, ROPE.darkened(0.05 * k), 14)
	sh.tube(st, Vector3(WRAP_X, y - 0.09, 0.0), Vector3(WRAP_X + 0.02, at.y - 0.2, 0.03), 0.013, ROPE, 6)
	sh.ob(st, Vector3(WRAP_X + 0.05, y - 0.08, 0.06), Vector3(0.05, 0.05, 0.04), Vector3(0.4, 0.3, 0.2), "#7a6646")
	sh.mesh(st, Grey.mat("#ffffff", "", true), well_rope)
	sh.free_root()
	well_rope.visible = false
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.disable_fog = true
	_glow_mat.albedo_color = Color(GLOW, 0.0)
	var disc := CylinderMesh.new()
	disc.top_radius = LanternDress.SHAFT_R - 0.04
	disc.bottom_radius = LanternDress.SHAFT_R - 0.04
	disc.height = 0.004
	disc.radial_segments = 24
	glow_disc = MeshInstance3D.new()
	glow_disc.mesh = disc
	glow_disc.material_override = _glow_mat
	glow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow_disc.position = Vector3(at.x, at.y + 0.016, at.z)
	add_child(glow_disc)
	glow_light = Lamp.omni(Vector3(at.x, at.y + 0.35, at.z), GLOW, 0.0, GLOW_RANGE, 1.6)
	add_child(glow_light)


func update(dt: float, night: bool) -> void:
	_t += dt
	if cleat_coil:
		cleat_coil.visible = lantern.rope == "gibbet"
	if well_rope:
		well_rope.visible = lantern.rope == "tied"
	if glow_light == null:
		return
	_glow = move_toward(_glow, 1.0 if lantern.well_glows(night) else 0.0, dt / GLOW_FADE)
	var breath := 0.75 + 0.25 * sin(TAU * _t / BREATHE_T)
	glow_light.light_energy = GLOW_LIGHT * _glow * breath
	glow_light.visible = _glow > 0.0
	glow_disc.visible = _glow > 0.0
	_glow_mat.albedo_color = Color(GLOW, GLOW_ALPHA * _glow * breath)


func glowing() -> bool:
	return glow_disc != null and glow_disc.visible


func heard(e: Dictionary, hunter: Vector3) -> void:
	var cue := String(SOUNDS.get(String(e.kind), ""))
	if String(e.kind) == "climbed":
		cue = "lantern_ladder" if LADDER.has(String(e.to)) else ("lantern_rope_creak" if String(e.to) in ["well", "rope_below"] else "")
	if cue != "" and sfx:
		sfx.play(cue, e.get("at", hunter))
