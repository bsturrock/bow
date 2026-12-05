class_name Offerings
extends Node3D
## Offerings for the shrine (user, 2026-12-05: "certain items can be placed on the shrine and when you roll you are
## guaranteed to get a certain buff. Feather for the stamina one... innocuous items around the map"). Each of the
## shrine's gifts has its thing, lying where nobody would look twice at it: a crow's feather under the gibbet
## (Pilgrim's Stride), a hand mirror on the wake room's basin (The Vigil), an egg in the burnt house's ashes (Second
## Rising)... E takes one; laid on the awake shrine (Shrine.lay), the next judgement offers that gift and no other.
##
## `near` gives the prompt ({ prompt, use, ok }); `events`: "took" { id, name }.

const REACH := 1.0
## buff id -> what it's offered with. `at` is in the map (MapBuilder.quest.offerings).
const ITEMS := {
	"flesh": "LAMB'S FLEECE",
	"stride": "CROW'S FEATHER",
	"vigil": "HAND MIRROR",
	"rising": "EGG",
	"gleaning": "SHEAF OF BARLEY",
	"wrath": "SHARD OF STAINED GLASS",
	"quickened": "POT OF HONEY",
	"tithe": "SILVER COIN",
	"lucy": "PAIR OF SPECTACLES",
	"gambler": "PAIR OF DICE",
	"watch": "SPYGLASS",
}

var data := {}                  # buff id -> { name, at: Vector3, rect }
var state := {}                 # buff id -> "lying" | "carried" | "laid"
var events: Array = []
var sfx: Sfx
var nodes := {}                 # buff id -> Node3D where it lies
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx) -> Offerings:
	data = quest.get("offerings", {})
	sfx = sfx_
	for id: String in data:
		state[id] = "lying"
	_build()
	return self


func near(pos: Vector3) -> Dictionary:
	for id: String in data:
		if state[id] == "lying" and Quests._to_rect(data[id].rect, pos) < REACH:
			return { "prompt": "TAKE THE %s" % data[id].name, "use": take.bind(id), "ok": true }
	return {}


func take(id: String) -> void:
	if state.get(id, "") != "lying":
		return
	state[id] = "carried"
	if nodes.has(id):
		(nodes[id] as Node3D).visible = false
	if sfx:
		sfx.play("key_pickup", data[id].at)
	events.append({ "kind": "took", "id": id, "name": data[id].name })


## The offerings he carries (buff ids).
func carried() -> Array:
	return state.keys().filter(func(id: String) -> bool: return state[id] == "carried")


## Laid on the shrine: gone from his hands.
func lay(id: String) -> void:
	if state.get(id, "") == "carried":
		state[id] = "laid"


func _build() -> void:
	for id: String in data:
		var n := Node3D.new()
		n.position = data[id].at
		n.rotation.y = fposmod(float(hash(id) % 628) / 100.0, TAU)
		add_child(n)
		var st := Shapes.begin()
		match id:
			"flesh":   # a fleece, folded
				shapes.ob(st, Vector3(0, 0.04, 0), Vector3(0.5, 0.08, 0.36), Vector3.ZERO, "#e8e0cc")
				shapes.ob(st, Vector3(0.05, 0.09, 0.02), Vector3(0.38, 0.04, 0.28), Vector3(0, 0.2, 0), "#d8cfb8")
			"stride":   # a black feather: its quill, the vane either side
				shapes.ob(st, Vector3(0, 0.01, 0), Vector3(0.36, 0.01, 0.012), Vector3.ZERO, "#c8c0b0")
				shapes.ob(st, Vector3(0.04, 0.012, 0.025), Vector3(0.28, 0.008, 0.045), Vector3(0, 0.08, 0), "#16161a")
				shapes.ob(st, Vector3(0.04, 0.012, -0.022), Vector3(0.26, 0.008, 0.04), Vector3(0, -0.08, 0), "#1e1e24")
			"vigil":   # a hand mirror, face up
				shapes.ring(st, Vector3(0, 0.012, 0), Vector3.UP, 0.0, 0.08, 0.02, Color("#b8c8d0"), 12)
				shapes.ring(st, Vector3(0, 0.01, 0), Vector3.UP, 0.08, 0.095, 0.02, Color("#8a7040"), 12)
				shapes.ob(st, Vector3(0.15, 0.01, 0), Vector3(0.12, 0.02, 0.025), Vector3.ZERO, "#8a7040")
			"rising":   # an egg, speckled, in the ash
				shapes.lathe(st, Vector3.ZERO, [[0.0, 0.0], [0.03, 0.006], [0.042, 0.03], [0.036, 0.06], [0.02, 0.078], [0.0, 0.082]], Color("#e6dccb"), 10)
			"gleaning":   # a sheaf of barley, tied
				for k in 7:
					shapes.ob(st, Vector3(0, 0.04, -0.06 + k * 0.02), Vector3(0.6, 0.02, 0.02), Vector3(0, 0.05 * (k - 3), 0), "#c8a860")
				shapes.ob(st, Vector3(0.0, 0.05, 0), Vector3(0.05, 0.06, 0.18), Vector3.ZERO, "#7a5a3a")
				shapes.ob(st, Vector3(0.32, 0.045, 0), Vector3(0.1, 0.05, 0.16), Vector3.ZERO, "#d8bc70")
			"wrath":   # a shard of the church's glass, red and blue
				shapes.ob(st, Vector3(0, 0.008, 0), Vector3(0.16, 0.012, 0.1), Vector3(0, 0.5, 0), "#9a2030")
				shapes.ob(st, Vector3(0.07, 0.009, 0.05), Vector3(0.08, 0.012, 0.07), Vector3(0, -0.3, 0), "#2a4aa0")
			"quickened":   # a pot of honey, its cloth tied over
				shapes.lathe(st, Vector3.ZERO, [[0.0, 0.0], [0.06, 0.0], [0.075, 0.06], [0.06, 0.12], [0.0, 0.12]], Color("#a8743a"), 10)
				shapes.ob(st, Vector3(0, 0.125, 0), Vector3(0.14, 0.015, 0.14), Vector3(0, 0.4, 0), "#d8cfb8")
			"tithe":   # a silver coin
				shapes.ring(st, Vector3(0, 0.004, 0), Vector3.UP, 0.0, 0.035, 0.008, Color("#d8d8dc"), 12)
			"lucy":   # a pair of spectacles, folded
				for sx: float in [-0.045, 0.045]:
					shapes.ring(st, Vector3(sx, 0.006, 0), Vector3.UP, 0.025, 0.033, 0.008, Color("#6a5a3a"), 10)
					shapes.ring(st, Vector3(sx, 0.005, 0), Vector3.UP, 0.0, 0.025, 0.004, Color("#c8d8e0"), 10)
				shapes.ob(st, Vector3(0, 0.007, 0), Vector3(0.03, 0.006, 0.006), Vector3.ZERO, "#6a5a3a")
			"gambler":   # two bone dice
				shapes.ob(st, Vector3(-0.03, 0.02, 0), Vector3(0.04, 0.04, 0.04), Vector3(0, 0.4, 0), "#e8e0cc")
				shapes.ob(st, Vector3(0.035, 0.02, 0.02), Vector3(0.04, 0.04, 0.04), Vector3(0, -0.3, 0), "#e8e0cc")
			"watch":   # a brass spyglass, drawn out
				shapes.tube(st, Vector3(-0.18, 0.03, 0), Vector3(0.0, 0.03, 0), 0.028, Color("#8a7040"), 8)
				shapes.tube(st, Vector3(0.0, 0.03, 0), Vector3(0.16, 0.03, 0), 0.022, Color("#a8884a"), 8)
		shapes.mesh(st, Grey.mat("#ffffff", "", true), n)
		n.scale = Vector3.ONE * 1.6   # (read at the game's distance)
		nodes[id] = n
	shapes.free_root()
