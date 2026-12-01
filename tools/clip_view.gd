extends SceneTree
## Contact sheets of the baked zombie clips in the slice: six zombies per clip at evenly spaced
## phases, seen from the game's iso camera and from the side. Windowed (screenshots need a GPU):
##   godot --path . --resolution 1280x800 -s res://tools/clip_view.gd -- --out <dir> [--stride 1.3]

const CENTER := Vector3(4, 0, 18)
const N := 6

var slice: Slice
var clips: ZombieClips
var looks: Array = []


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _pivots(look: Node3D) -> Dictionary:
	var out := {}
	for p in clips.parts:
		out[p] = look.find_child("P_" + p, true, false)
	return out


func pose(look: Node3D, name: String, t: float, stride := 1.0) -> void:
	var s := clips.sample(name, t, stride)
	var piv := _pivots(look)
	for i in clips.parts.size():
		(piv[clips.parts[i]] as Node3D).quaternion = s.q[i]
	(piv.torso as Node3D).position = s.hip


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := ProjectSettings.globalize_path("res://compare/clips")
	var stride := 1.0
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out = args[i + 1]
		if args[i] == "--stride" and i + 1 < args.size():
			stride = float(args[i + 1])
	DirAccess.make_dir_recursive_absolute(out)
	slice = Slice.new()
	root.add_child(slice)
	clips = ZombieClips.load_file()
	var src := Slice.load_glb(Slice.DIR + "zombies.glb")
	slice.dress(src)
	var kinds := src.find_children("Z*", "", true, false)
	# glTF import makes names unique across the file (P_torso2...): strip the suffix per look
	for n in src.find_children("*", "", true, false):
		var nm := String(n.name)
		if nm.begins_with("P_") or nm.begins_with("M_"):
			n.name = nm.rstrip("0123456789")
	var iso := IsoCamera.new()
	root.add_child(iso)
	var side := Camera3D.new()
	side.projection = Camera3D.PROJECTION_ORTHOGONAL
	side.size = 4.4
	root.add_child(side)
	for i in N:
		var look: Node3D = (kinds[i % kinds.size()] as Node3D).duplicate()
		root.add_child(look)
		looks.append(look)
	for name: String in clips.clips:
		var len_: float = clips.info(name).length
		for view in ["iso", "side"]:
			for i in N:
				var look: Node3D = looks[i]
				var t := len_ * i / (N if clips.info(name).loop else N - 1)
				pose(look, name, t, stride)
				if view == "iso":
					iso.snap(CENTER)
					iso.zoom = 0.42
					iso._apply()
					look.position = CENTER + iso.global_transform.basis.x * (i - (N - 1) * 0.5) * 1.25
				else:
					look.position = CENTER + Vector3(0, 0, (i - (N - 1) * 0.5) * 1.15)
			if view == "iso":
				iso.make_current()
				slice.set_view_globals(iso, CENTER + Vector3(0, 1.1, 0), CENTER, CENTER)
			else:
				side.look_at_from_position(CENTER + Vector3(12, 3.0, 0), CENTER + Vector3(0, 0.95, 0), Vector3.UP)
				side.make_current()
				slice.set_view_globals(side, CENTER + Vector3(0, 1.1, 0), CENTER, CENTER)
			slice.update(0.016, CENTER)
			for f in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, name, view])
			print("shot ", name, " ", view)
	quit()
