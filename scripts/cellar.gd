class_name Cellar
extends Node3D
## The Drowned Lantern's cellar. Round the back of the inn, on the graveyard side behind the woodpile, two slanted
## doors against its west wall (MapBuilder._cellar, InnDress._round_back). E opens them; E again takes him down.
## The cellar is built off the map like the Undercroft (InnDress.cellar), so going down is a short walk into the
## dark: the screen goes black, he's moved to the foot of the stair below, and it comes up again with the light
## underground. E at the foot of the stair brings him back up the same way.
##
## `near` gives the prompt ({ prompt, use, ok }); `events` ({ kind,... }) tell Game what happened: "opened", "start"
## { to }, "swap" { to, at } (move him now: the screen is black), "landed" { to }.

const REACH := 1.0
const FADE := 0.32              # s to black, and back
const HOLD := 0.22              # s held black, his steps on the stair
const PIPE := "lake_pipe"        # the brewhouse pipe's lights' area (Slice.area_dim): out till the mill's power runs
const OAK := "#4a3626"
const IRON := "#2a2b2f"

var data := {}                  # MapBuilder.quest.cellar
var opened := false
var below := false
var t := -1.0                   # s into a trip, -1 at rest
var going := ""
var events: Array = []
var sfx: Sfx
var _swapped := false
var _leaves: Array[Node3D] = []
var powered := false            # the mill's running (Game sets it from Mill)
var glow := 0.0                 # how lit the pipe's joints are, eased to `powered`
var _glow_node: Node3D
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx) -> Cellar:
	data = quest.get("cellar", {})
	sfx = sfx_
	if not data.is_empty():
		_build_doors()
		_build_glow()
	return self


func busy() -> bool:
	return t >= 0.0


func near(pos: Vector3) -> Dictionary:
	if data.is_empty() or busy():
		return {}
	if not below and Quests._to_rect(data.hatch, pos) < REACH:
		if not opened:
			return { "prompt": "OPEN THE CELLAR DOORS", "use": open, "ok": true }
		return { "prompt": "GO DOWN", "use": go.bind("down"), "ok": true }
	if below and Quests._to_rect(data.stair, pos) < REACH:
		return { "prompt": "CLIMB OUT", "use": go.bind("up"), "ok": true }
	return {}


func open() -> void:
	if opened:
		return
	opened = true
	_show()
	if sfx:
		sfx.play("door_open", data.top)
	events.append({ "kind": "opened" })


func go(to: String) -> void:
	if busy() or (to == "down") == below:
		return
	if to == "down" and not opened:
		open()
	going = to
	t = 0.0
	_swapped = false
	if sfx:
		sfx.play("step_wood", data.top if to == "down" else data.foot)
	events.append({ "kind": "start", "to": to })


func update(dt: float) -> void:
	glow = move_toward(glow, 1.0 if powered else 0.0, dt * 0.6)
	if _glow_node:
		_glow_node.visible = glow > 0.02
	if not busy():
		return
	t += dt
	if not _swapped and t >= FADE:
		_swapped = true
		below = going == "down"
		if sfx:
			sfx.play("step_wood", data.foot if below else data.top)
		events.append({ "kind": "swap", "to": going, "at": data.foot if below else data.top })
	if t >= FADE * 2.0 + HOLD:
		t = -1.0
		events.append({ "kind": "landed", "to": going })


## How black the screen is (Hud.dark).
func dark() -> float:
	if not busy():
		return 0.0
	if t < FADE:
		return smoothstep(0.0, 1.0, t / FADE)
	if t < FADE + HOLD:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (t - FADE - HOLD) / FADE)


## 0 above ground, 1 in the cellar (Weather.under).
func under() -> float:
	return 1.0 if below else 0.0


## The lake pipe's joints in the brewhouse (InnDress._brewhouse), lit once the mill's power runs.
func _build_glow() -> void:
	var by_col := {}
	for gd: Dictionary in data.get("glow", []):
		var col := String(gd.color)
		if not by_col.has(col):
			by_col[col] = Shapes.begin()
		var r: Array = gd.rect
		var y0 := float(gd.y0)
		var h := float(gd.h)
		shapes.ob(by_col[col], Vector3((float(r[0]) + float(r[2])) / 2.0, y0 + h / 2.0, (float(r[1]) + float(r[3])) / 2.0),
			Vector3(float(r[2]) - float(r[0]), h, float(r[3]) - float(r[1])), Vector3.ZERO, "#ffffff")
	if by_col.is_empty():
		return
	_glow_node = Node3D.new()
	add_child(_glow_node)
	for col: String in by_col:
		shapes.mesh(by_col[col], Grey.glow(col), _glow_node)
	_glow_node.visible = false


## The two leaves, hinged on the inn's wall, sloping down to the kerb; they swing up and back against the wall
## when opened. Below them, the dark of the stair.
func _build_doors() -> void:
	var h: Array = data.hatch
	var x0 := float(h[0])
	var x1 := float(h[2]) - 0.02
	var z0 := float(h[1])
	var z1 := float(h[3])
	var run := x1 - x0
	var drop := 0.5
	var slope := atan2(drop, run)
	var dark := Shapes.begin()
	shapes.ob(dark, Vector3((x0 + x1) / 2.0, 0.02, (z0 + z1) / 2.0), Vector3(run, 0.02, z1 - z0), Vector3.ZERO, "#0c0a08")
	for k in 4:   # the first steps down, going into the black
		shapes.ob(dark, Vector3(x0 + 0.3 + k * 0.3, -0.05 - k * 0.1, (z0 + z1) / 2.0), Vector3(0.3, 0.06, z1 - z0 - 0.1), Vector3.ZERO,
			["#3a342e", "#2a2622", "#1c1a18", "#100e0c"][k])
	shapes.mesh(dark, Grey.mat("#ffffff", "", true), self)
	var half := (z1 - z0) / 2.0
	for side in 2:
		var hinge := Node3D.new()
		var zc := z0 + half * (side + 0.5)
		hinge.position = Vector3(x1, 0.3 + drop, zc)
		add_child(hinge)
		var leaf := Node3D.new()
		leaf.rotation = Vector3(0, 0, slope)
		hinge.add_child(leaf)
		var st := Shapes.begin()
		var len_ := sqrt(run * run + drop * drop)
		shapes.ob(st, Vector3(-len_ / 2.0, 0.03, 0), Vector3(len_, 0.06, half - 0.03), Vector3.ZERO, OAK)
		for k in 4:   # its planks' seams
			shapes.ob(st, Vector3(-len_ / 2.0, 0.065, -half / 2.0 + (k + 0.5) * half / 4.0), Vector3(len_ - 0.04, 0.006, 0.012), Vector3.ZERO, "#2e2216")
		for f: float in [0.2, 0.8]:   # iron straps, a ring
			shapes.ob(st, Vector3(-len_ * f, 0.07, 0), Vector3(0.06, 0.012, half - 0.08), Vector3.ZERO, IRON)
		shapes.ring(st, Vector3(-len_ + 0.18, 0.08, (-0.15 if side == 0 else 0.15)), Vector3(0, 1, 0), 0.04, 0.055, 0.015, Color(IRON), 10)
		shapes.mesh(st, Grey.mat("#ffffff", "", true), leaf)
		_leaves.append(leaf)
	shapes.free_root()
	_show()


func _show() -> void:
	for i in _leaves.size():
		var leaf := _leaves[i]
		var h := leaf.get_parent() as Node3D
		if opened:   # swung up over the hinge and back against the wall, the two opening apart
			h.rotation = Vector3(0, 0, 0)
			leaf.rotation = Vector3(0, 0, -PI / 2.0 + 0.15)
		else:
			var h_: Array = data.hatch
			leaf.rotation = Vector3(0, 0, atan2(0.5, float(h_[2]) - 0.02 - float(h_[0])))
