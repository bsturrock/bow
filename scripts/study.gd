class_name Study
extends Node3D
## Brother Anselm's rooms over the chapel, and the way to the cage key (user, 2026-12-07; the rooms are
## StudyDress, the map's `quest.safe`; the stair up is Upstairs, the map's `loft`).
##
## The grille: iron, locked across the foot of the Lady chapel's stair (user: "the office shouldn't be available
## until edmunds door is open"). Anselm's keys lie on his desk in the laboratory (Lab's "ring"), so the rooms open
## only after Edmund's door has: E at the grille with them unlocks it ("grille") and it swings back.
##
## The chart table: E spreads his chart of the mere on screen (LakeChart; "chart"; Game shows it, E or Esc puts it
## down). The safe: E stands him at its three dials ("dials"; Game shows them: Hud.safe); `dial` turns one,
## `try_open` tries them. The combination is the chart's three circled soundings, west to east (`combo`, from the
## plan's seed: new each game). Right, the door swings open ("opened"; Game reveals the key in it, Lab);
## wrong, it clunks ("wrong").
##
## `near` gives the prompt ({ prompt, use, ok }); `events` ({ kind }).

const REACH := 1.3
const GRILLE_REACH := 1.6
const DOOR_T := 1.3
const DIALS := 100              # each dial 0..99

var data := {}
var sfx: Sfx
var plan := {}                  # LakeChart.plan
var combo: Array = []
var dials := [0, 0, 0]
var sel := 0                    # the dial in hand
var has_keys := false           # Anselm's keys carried (Game, from Lab)
var grille_open := false
var opened := false
var tries := 0
var events: Array = []
var shapes := Shapes.new()
var _grille: Node3D
var _grille_t := -1.0
var _door: Node3D
var _door_t := -1.0
var _knobs: Array = []          # dial i -> its knob's Node3D (it turns with the figure)


func setup(quest: Dictionary, sfx_: Sfx, seed_ := -1) -> Study:
	data = quest.get("safe", {})
	sfx = sfx_
	if data.is_empty():
		return self
	var s := seed_
	if s < 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		s = rng.randi() % 1000000
	plan = LakeChart.plan(s)
	combo = plan.combo
	var lf: Dictionary = quest.get("loft", {})
	if not lf.is_empty():
		var low: Array = lf.low
		data.grille = Vector3((low[0] as Vector3).x - 0.7, 0, (low[0] as Vector3).z)   # across the stair's foot
	_build()
	return self


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	if data.has("grille") and not grille_open:
		var g: Vector3 = data.grille
		if Vector2(pos.x - g.x, pos.z - g.z).length() < GRILLE_REACH:
			if has_keys:
				return { "prompt": "UNLOCK THE GRILLE WITH ANSELM'S KEYS", "use": unlock_grille, "ok": true }
			return { "prompt": "A LOCKED GRILLE  ·  ANSELM KEPT THE KEYS IN HIS LABORATORY", "use": func() -> void: _sound("door_try_locked", g), "ok": false }
	if Quests._to_rect(data.chart.rect, pos) < REACH:
		return { "prompt": "STUDY THE CHART", "use": func() -> void: events.append({ "kind": "chart" }), "ok": true }
	if not opened and Quests._to_rect(data.rect, pos) < REACH:
		return { "prompt": "TRY THE SAFE'S DIALS", "use": func() -> void: events.append({ "kind": "dials" }), "ok": true }
	return {}


## Whether the stair's free to climb (Game asks before Upstairs takes him up).
func stair_open() -> bool:
	return grille_open or not data.has("grille")


func unlock_grille() -> void:
	if grille_open or not has_keys:
		return
	grille_open = true
	_grille_t = 0.0
	_sound("key_unlock", data.grille)
	_sound("door_open", data.grille)
	events.append({ "kind": "grille" })


## Dial `i` turned `by` figures (round past 99 to 0).
func dial(i: int, by: int) -> void:
	if opened or i < 0 or i > 2:
		return
	dials[i] = posmod(int(dials[i]) + by, DIALS)
	_sound("glyph_tick", data.at)


func try_open() -> bool:
	if opened:
		return true
	tries += 1
	for i in 3:
		if int(dials[i]) != int(combo[i]):
			_sound("door_try_locked", data.at)
			events.append({ "kind": "wrong" })
			return false
	opened = true
	_door_t = 0.0
	_sound("lock_break", data.at)
	_sound("key_unlock", data.at)
	events.append({ "kind": "opened" })
	return true


func _sound(cue: String, at: Vector3) -> void:
	if sfx:
		sfx.play(cue, at)


## His rooms drawn or not (the safe's door and its dials are in them; the grille's downstairs, always drawn).
func rooms_visible(on: bool) -> void:
	if _door:
		_door.visible = on


func update(dt: float) -> void:
	if data.is_empty():
		return
	for i in _knobs.size():
		var k: Node3D = _knobs[i]
		k.rotation.z = lerp_angle(k.rotation.z, -TAU * float(dials[i]) / DIALS, 1.0 - exp(-dt * 16.0))
	if _door_t >= 0.0 and _door:
		_door_t += dt
		var k := clampf(_door_t / DOOR_T, 0.0, 1.0)
		_door.rotation.y = 1.9 * k * k * (3.0 - 2.0 * k)   # (out, north, on its west hinge)
	if _grille_t >= 0.0 and _grille:
		_grille_t += dt
		var k := clampf(_grille_t / DOOR_T, 0.0, 1.0)
		_grille.rotation.y = 1.7 * k * k * (3.0 - 2.0 * k)


func _build() -> void:
	var mat := Grey.mat("#ffffff", "", true)
	# the safe's door: hung on its west edge, the three dials across it, a brass handle, gilt lines
	var sz: Vector2 = data.size
	var h := float(data.h)
	var front: Vector3 = data.at
	_door = Node3D.new()
	_door.position = Vector3(front.x - sz.x / 2.0 + 0.06, 0, front.z + 0.05)
	add_child(_door)
	var st := Shapes.begin()
	var w := sz.x - 0.12
	shapes.ob(st, Vector3(w / 2.0, 0.12 + (h - 0.2) / 2.0, 0.0), Vector3(w, h - 0.2, 0.06), Vector3.ZERO, "#30333a")
	shapes.ob(st, Vector3(w / 2.0, 0.12 + (h - 0.2) / 2.0, -0.032), Vector3(w - 0.12, h - 0.32, 0.004), Vector3.ZERO, "#8a6a2a")   # gilt line
	shapes.ob(st, Vector3(w / 2.0, 0.12 + (h - 0.2) / 2.0, -0.034), Vector3(w - 0.16, h - 0.36, 0.004), Vector3.ZERO, "#30333a")
	shapes.ob(st, Vector3(w - 0.14, 0.62, -0.06), Vector3(0.04, 0.22, 0.04), Vector3.ZERO, "#b8943a")   # the handle
	shapes.mesh(st, mat, _door)
	for i in 3:   # the dials: a brass bezel each, a knob that turns
		var c := Vector3(w * (0.22 + 0.28 * i), 0.92, -0.04)
		var bz := Shapes.begin()
		shapes.ring(bz, c, Vector3.BACK, 0.07, 0.1, 0.012, Color("#b8943a"), 20)
		shapes.ob(bz, c + Vector3(0, 0.115, -0.005), Vector3(0.012, 0.025, 0.01), Vector3.ZERO, "#e8d8a0")   # the index mark
		shapes.mesh(bz, mat, _door)
		var knob := Node3D.new()
		knob.position = c + Vector3(0, 0, -0.02)
		_door.add_child(knob)
		var kn := Shapes.begin()
		shapes.tube(kn, Vector3.ZERO, Vector3(0, 0, -0.05), 0.062, Color("#2a2b2f"), 16)
		shapes.ob(kn, Vector3(0, 0.05, -0.04), Vector3(0.012, 0.03, 0.01), Vector3.ZERO, "#e8d8a0")   # its pointer
		shapes.mesh(kn, mat, knob)
		_knobs.append(knob)
	# the grille across the stair's foot, hinged at its north end
	if data.has("grille"):
		var g: Vector3 = data.grille
		_grille = Node3D.new()
		_grille.position = Vector3(g.x, 0, g.z - 0.62)
		add_child(_grille)
		var gs := Shapes.begin()
		for k in 9:
			shapes.ob(gs, Vector3(0, 1.1, 0.06 + k * 0.145), Vector3(0.035, 2.2, 0.035), Vector3.ZERO, "#2a2b2f")
		for y: float in [0.12, 1.1, 2.15]:
			shapes.ob(gs, Vector3(0, y, 0.62), Vector3(0.05, 0.05, 1.24), Vector3.ZERO, "#2a2b2f")
		shapes.ob(gs, Vector3(-0.04, 1.05, 1.12), Vector3(0.06, 0.16, 0.1), Vector3.ZERO, "#3a3226")   # the lock
		shapes.mesh(gs, mat, _grille)
	shapes.free_root()
