class_name Crafting
extends Node3D
## Making things (user, 2026-12-03: "need to have a place where items can be built - the first will be the
## lantern which requires a couple parts to be scavenged... crafting table doesn't need a massive quest to
## unlock"). The bench is the millwright's, in the mill's office (MapBuilder._crafting): getting into the mill
## is all it takes. The first thing it makes is the belt lantern, from the groundskeeper's OLD LAMP (on his
## bench in the shed, its glass long gone) and LAMP GLASS (on the bar of the inn: the Drowned Lantern kept
## spares for the lamp it's named for), and LAMP OIL (a stoppered flask in the corner of the fishermen's
## ruined hostel by the lake: they trimmed their lamps there for the night fishing). E takes a part; E at the bench makes what he has the parts for, or
## says what's wanting. Built, the lantern hangs at his belt for good (Player.lantern, HunterRig.lantern).
##
## `near` gives the prompt ({ prompt, use, ok }); `events` ({ kind, ... }): "took" { id, name }, "built" { id,
## name }, "wanting" { id, name, missing }.

const REACH := 1.0
const RECIPES := {
	"lantern": { "name": "BELT LANTERN", "parts": ["lamp", "glass", "oil"] },
}
## Things he takes and keeps that no recipe wants (yet): the tool shed's shovel (user, 2026-12-03: "for later").
const KEPT := ["shovel", "bell"]   # (the gaoler's hand bell: HandBell hangs it in the lift house)
const LIGHT := 2.4               # the belt lantern's light (flicker() scales it)
const TIN := "#6a6a64"
const TIN_DARK := "#3a3a36"

var data := {}                  # MapBuilder.quest.crafting
var parts := {}                 # id -> "lying" | "carried" | "used"
var built := {}                 # recipe id -> true
var events: Array = []
var sfx: Sfx
var items := {}                 # part id -> Node3D where it lies
var known := {}                 # part id -> he knows its room (Game): hidden till then
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx) -> Crafting:
	data = quest.get("crafting", {})
	sfx = sfx_
	for id: String in data.get("parts", {}):
		parts[id] = "lying"
	if not data.is_empty():
		_build_items()
	return self


func carrying() -> Array:
	return parts.keys().filter(func(id: String) -> bool: return parts[id] == "carried")


## The first recipe not built yet (what the bench offers).
func next_recipe() -> String:
	for id: String in RECIPES:
		if not built.has(id):
			return id
	return ""


func missing(recipe: String) -> Array:
	return (RECIPES[recipe].parts as Array).filter(func(id: String) -> bool: return parts.get(id, "") != "carried")


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	for id: String in parts:
		if parts[id] == "lying" and Quests._to_rect(data.parts[id].rect, pos) < REACH:
			return { "prompt": "TAKE THE %s" % data.parts[id].name, "use": take.bind(id), "ok": true }
	if Quests._to_rect(data.bench, pos) < REACH + 0.2:
		var r := next_recipe()
		if r == "":
			return { "prompt": "MILLWRIGHT'S BENCH", "use": func() -> void: pass, "ok": false }
		var ok := missing(r).is_empty()
		return { "prompt": "MAKE THE %s" % RECIPES[r].name if ok else "MILLWRIGHT'S BENCH", "use": make.bind(r), "ok": ok }
	return {}


func take(id: String) -> void:
	if parts.get(id, "") != "lying":
		return
	parts[id] = "carried"
	if sfx:
		sfx.play("key_pickup", data.parts[id].at)
	events.append({ "kind": "took", "id": id, "name": data.parts[id].name })
	_show()


## Make `recipe` if he carries its parts; else say what it wants (what he has yet to find).
func make(recipe: String) -> void:
	var m := missing(recipe)
	if not m.is_empty():
		if sfx:
			sfx.play("shrine_click", data.at)
		events.append({ "kind": "wanting", "id": recipe, "name": RECIPES[recipe].name,
			"missing": m.map(func(id: String) -> String: return String(data.parts[id].name)) })
		return
	for id: String in RECIPES[recipe].parts:
		parts[id] = "used"
	built[recipe] = true
	if sfx:
		sfx.play("lift_fit", data.at)
	events.append({ "kind": "built", "id": recipe, "name": RECIPES[recipe].name })


## Everything made (debug).
func give_all() -> void:
	for r: String in RECIPES:
		for id: String in RECIPES[r].parts:
			parts[id] = "used"
		if not built.has(r):
			built[r] = true
			events.append({ "kind": "built", "id": r, "name": RECIPES[r].name })
	_show()


# ------------------------------------------------------------------ the parts' looks
func _vc() -> ShaderMaterial:
	return Grey.mat("#ffffff", "", true)


func _build_items() -> void:
	for id: String in data.parts:
		var n := Node3D.new()
		n.position = data.parts[id].at
		add_child(n)
		var st := Shapes.begin()
		match id:
			"lamp":   # a tin lamp, its cage empty of glass, its ring on top
				_lamp_body(st, false)
			"shovel":   # leant in the corner: an ash shaft, a D grip, an iron blade on the ground
				var lean := Vector3(0, 0, 0.18)
				shapes.ob(st, Vector3(0.12, 0.75, 0), Vector3(0.035, 1.1, 0.035), lean, "#8a6a42")
				shapes.ob(st, Vector3(0.22, 1.33, 0), Vector3(0.03, 0.03, 0.14), lean, "#6a4a30")
				shapes.ob(st, Vector3(0.0, 0.14, 0), Vector3(0.05, 0.28, 0.22), lean, "#5a5c62")
			"glass":   # a glass chimney on its side
				var g := Shapes.begin()
				shapes.tube(g, Vector3(-0.09, 0.05, 0), Vector3(0.09, 0.05, 0), 0.05, Color("#cfe6e0"), 10)
				shapes.mesh(g, Grey.glass("#a8d8d0", false), n)
				st = null
			"bell":   # the gaoler's hand bell, hung on a nail on the gibbet's post (HandBell)
				shapes.ob(st, Vector3(0, 0.0, -0.04), Vector3(0.02, 0.02, 0.08), Vector3.ZERO, "#2e2f33")   # the nail
				HandBell.model(shapes, st, Vector3(0, -0.01, 0), true)
			"oil":   # a stoppered clay flask, a cord round its neck
				shapes.lathe(st, Vector3.ZERO, [[0.0, 0.0], [0.07, 0.0], [0.085, 0.06], [0.075, 0.14], [0.03, 0.19], [0.025, 0.23], [0.0, 0.23]], Color("#7a5a3e"))
				shapes.ob(st, Vector3(0, 0.25, 0), Vector3(0.035, 0.04, 0.035), Vector3.ZERO, "#8a6a42")
				shapes.ring(st, Vector3(0, 0.2, 0), Vector3(0, 1, 0), 0.028, 0.038, 0.012, Color("#c8b48a"), 10)
		if st:
			shapes.mesh(st, _vc(), n)
		if id == "bell":
			n.scale = Vector3.ONE * 1.8   # (a hand bell's small at the game's distance)
		items[id] = n
		known[id] = true
	shapes.free_root()


## The lamp: a tin base and cap, four wires between, a ring over (glass: a pane of light inside).
func _lamp_body(st: SurfaceTool, glass: bool) -> void:
	shapes.ob(st, Vector3(0, 0.02, 0), Vector3(0.14, 0.04, 0.14), Vector3.ZERO, TIN_DARK)
	shapes.ob(st, Vector3(0, 0.19, 0), Vector3(0.12, 0.035, 0.12), Vector3.ZERO, TIN)
	shapes.ob(st, Vector3(0, 0.225, 0), Vector3(0.07, 0.03, 0.07), Vector3(0, 0.785, 0), TIN)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			shapes.ob(st, Vector3(sx * 0.055, 0.105, sz * 0.055), Vector3(0.012, 0.15, 0.012), Vector3.ZERO, TIN_DARK)
	shapes.ring(st, Vector3(0, 0.27, 0), Vector3(1, 0, 0), 0.025, 0.04, 0.012, Color(TIN), 10)
	if not glass:
		return


func _show() -> void:
	for id: String in items:
		(items[id] as Node3D).visible = parts[id] == "lying" and bool(known.get(id, true))


func update(_dt: float) -> void:
	_show()


## A flame's flicker at time `t` (s): about 1, a slow breath and a quicker waver, now and then a gutter.
static func flicker(t: float) -> float:
	var f := 1.0 + 0.05 * sin(t * 2.3) + 0.04 * sin(t * 7.9 + 1.3) + 0.025 * sin(t * 17.3 + 0.4)
	var gut := maxf(0.0, sin(t * 0.61) * sin(t * 1.37) - 0.8)   # a dip every so often
	return f - gut * 0.6


## The lantern as it hangs at the belt (HunterRig.lantern): the lamp with its glass in, alight, and its light.
static func belt_lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "BeltLantern"
	var sh := Shapes.new()
	var c := Crafting.new()   # for _lamp_body (no data: nothing else)
	var st := Shapes.begin()
	c.shapes = sh
	c._lamp_body(st, true)
	sh.ob(st, Vector3(0, 0.33, 0), Vector3(0.015, 0.1, 0.015), Vector3.ZERO, TIN_DARK)   # the hook to the belt
	sh.mesh(st, Grey.mat("#ffffff", "", true), root)
	var gl := Shapes.begin()
	sh.ob(gl, Vector3(0, 0.105, 0), Vector3(0.085, 0.13, 0.085), Vector3.ZERO, "#ffffff")
	sh.mesh(gl, Grey.glow("#ffc070"), root)
	sh.free_root()
	c.free()
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = Vector3(0, 0.12, 0)
	l.light_color = Color("#ffc27a")
	# wide and even rather than hot at his hip (user, 2026-12-03: "need lantern brighter - not on player but
	# wider effect on environment, with a subtle flicker"): a long range, a flat falloff
	l.light_energy = LIGHT
	l.omni_range = 14.0
	l.omni_attenuation = 0.55
	l.light_specular = 0.0
	l.shadow_enabled = false
	root.add_child(l)
	return root
