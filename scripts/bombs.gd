class_name Bombs
extends Node3D
## Explosive arrows that have lodged (spec "Explosive arrow"; web perks.js arm / bombs): a 0.6 s fuse
## with a fizz and a dull glow under the skin around the wound, then Combat.blast where the head sits,
## with whatever body it is in as the host. The arrow is used up. If the body it rode in is gone before
## the fuse runs out (sunk, freed), it goes off where it last was.

const FUSE := 0.6

var combat: Combat
var arrows: Arrows
var fx: Fx
var zombies: Array = []         # the horde's list (same Array, kept current by the horde)
var corpses: Corpses
var list: Array = []            # { node, t, dmg, surface, last, glow, ember, entry (arrow space) }
var _ember_mesh: SphereMesh
var _ember_mat: StandardMaterial3D


func _init() -> void:
	name = "Bombs"
	_ember_mesh = SphereMesh.new()
	_ember_mesh.radius = 0.035
	_ember_mesh.height = 0.07
	_ember_mesh.radial_segments = 6
	_ember_mesh.rings = 3
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_mat.albedo_color = Color("#ff5a1e")


## An explosive arrow just stuck: `rec` its Arrows stuck record, `a` its flight record.
func arm(rec: Dictionary, a: Dictionary, surface: String) -> void:
	if not a.get("explosive", false):
		return
	var node: Node3D = rec.node
	rec.recoverable = false  # it's going off; nobody pulls it out
	var entry := node.to_local(rec.at as Vector3)
	var back := entry + Vector3(0, 0, -0.1)  # just outside the skin, back along the shaft
	var ember := MeshInstance3D.new()
	ember.mesh = _ember_mesh
	ember.material_override = _ember_mat
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ember.position = entry
	node.add_child(ember)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ff4a1a")
	glow.light_energy = 0.6
	glow.light_specular = 0.0
	glow.omni_range = 1.3
	glow.omni_attenuation = 2.0
	glow.shadow_enabled = false
	glow.position = back
	node.add_child(glow)
	# the arrow's other perks go off with it (Effects: burning, frost, lightning out of the blast)
	var perks := {}
	for k: String in ["burn", "chill", "shock"]:
		if a.get(k, false):
			perks[k] = true
	list.append({ "node": node, "t": 0.0, "dmg": float(a.get("dmg", 45.0)), "surface": surface,
		"last": node.global_position, "glow": glow, "ember": ember, "entry": entry, "perks": perks })
	if combat:
		combat._sound("fuse", node.global_position)


func update(dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		var b: Dictionary = list[i]
		b.t += dt
		# untyped first: the zombie it's in may have been freed (recycled, sunk), and a freed node assigned to
		# a typed variable is a script error, which stalled every bomb after it
		var here := is_instance_valid(b.node) and (b.node as Node3D).is_inside_tree()
		var node: Node3D = b.node if here else null
		var k := minf(1.0, b.t / FUSE)
		if here:
			b.last = node.global_position
			# the glow swells and pulses faster as the fuse burns down
			var pulse := 0.5 + 0.5 * sin(b.t * (14.0 + 40.0 * k))
			(b.glow as OmniLight3D).light_energy = (0.5 + 2.5 * k) * (0.55 + 0.45 * pulse)
			(b.ember as Node3D).scale = Vector3.ONE * (0.8 + 0.6 * k * pulse)
			if fx and randf() < 0.6:
				var at := node.global_transform * (b.entry as Vector3)
				var cols := fx.palette("ember")
				fx.spawn(at, Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 1.6), randf_range(-0.8, 0.8)),
					randf_range(0.015, 0.035), randf_range(0.1, 0.25), cols[randi() % cols.size()], 4.0, 2.0)
		if b.t < FUSE and here:
			continue
		list.remove_at(i)
		var host: Object = Arrows.host_of(node) if here else null
		var at: Vector3 = b.last
		at.y = maxf(at.y, 0.1)
		if here:
			if arrows:
				arrows.consume(node)
			else:
				node.queue_free()
		if combat:
			combat.blast(at, float(b.dmg), host, zombies, corpses, "flesh" if host else str(b.surface), b.perks)


func clear() -> void:
	list.clear()
