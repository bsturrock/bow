class_name CodeLock
extends Node3D
## The Undercroft's sealed door, locked by a code of four symbols (user, 2026-12-05: "needs to be a code of some kind
## - 4 symbols or digits", "clue in the church only"). The code's drawn at random each game from six of the old
## signs (SYMS). Four marks are cut in the church above, one for each place in the code: the symbol, and beside it
## notches for its place (one to four). Where each is cut doesn't say which place it is: the notches do. On the open
## book on the lectern, on the saint's plinth, on the font's rim, on the old altar (MapBuilder.quest.code_lock).
## E at one looks closer (Game shows it large). At the door E brings up its four dials (Game: 1-4 turn them, E steps
## back); set right, the lock gives. What's behind it is to come (the insane brother's): it doesn't open yet.
##
## `near` gives the prompt ({ prompt, use, ok }); `events`: "clue" { sym, n }, "dials", "turn" { i, sym }, "solved".

const SYMS := ["sun", "water", "earth", "moon", "flame", "star"]
const REACH := 1.3
const CUT := "#231d16"          # a cut sign: dark in the stone or the page

var data := {}                  # { door: { at, rect }, clues: [{ at, right, up, normal, half }] }
var code: Array = []            # the four symbols, in order
var marks: Array = []           # clue spot i -> which place in the code it shows (0..3)
var dials := [0, 0, 0, 0]       # each dial's symbol (an index into SYMS)
var solved := false
var events: Array = []
var sfx: Sfx
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx, seed_ := -1) -> CodeLock:
	data = quest.get("code_lock", {})
	sfx = sfx_
	var rng := RandomNumberGenerator.new()
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	var pool: Array = SYMS.duplicate()
	for k in 4:   # four different signs
		code.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	marks = [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = marks[i]
		marks[i] = marks[j]
		marks[j] = t
	if not data.is_empty():
		_build()
	return self


func near(pos: Vector3) -> Dictionary:
	if data.is_empty():
		return {}
	var clues: Array = data.clues
	for i in clues.size():
		var c: Vector3 = clues[i].at
		if Vector2(c.x - pos.x, c.z - pos.z).length() < REACH:
			return { "prompt": "LOOK CLOSER", "use": look.bind(i), "ok": true }
	var door: Dictionary = data.door
	if Quests._to_rect(door.rect, pos) < REACH:
		if solved:
			return { "prompt": "THE LOCK HAS GIVEN  ·  IT WILL NOT OPEN YET", "use": func() -> void: pass, "ok": false }
		return { "prompt": "TURN THE DIALS", "use": func() -> void: events.append({ "kind": "dials" }), "ok": true }
	return {}


## A mark looked at: its sign and its place.
func look(i: int) -> void:
	var n: int = marks[i]
	events.append({ "kind": "clue", "sym": code[n], "n": n + 1 })


## Dial `k` turned on to the next sign; the four right, the lock gives.
func turn(k: int) -> void:
	if solved or k < 0 or k > 3:
		return
	dials[k] = (int(dials[k]) + 1) % SYMS.size()
	if sfx:
		sfx.play("glyph_tick", data.door.at)
	events.append({ "kind": "turn", "i": k, "sym": SYMS[dials[k]] })
	if showing() == code:
		solved = true
		if sfx:
			sfx.play("lock_break", data.door.at)
		events.append({ "kind": "solved" })


## What the dials show now (sign ids).
func showing() -> Array:
	return dials.map(func(d: int) -> String: return SYMS[d])


## The marks: each its sign cut, and its notches beside it.
func _build() -> void:
	var st := Shapes.begin()
	var clues: Array = data.clues
	for i in clues.size():
		var cl: Dictionary = clues[i]
		var at: Vector3 = cl.at
		var right: Vector3 = cl.right
		var up: Vector3 = cl.up
		var nrm: Vector3 = cl.normal
		var half: float = cl.half
		var w := half * 0.12
		for s: Dictionary in Glyphs.strokes(code[marks[i]], at, right, up, nrm, half, w, 0.006):
			shapes.ob(st, s.at, s.size, s.rot, CUT)
		for j in int(marks[i]) + 1:   # its place: notches, one to four
			var a := at + right * (half * 1.35 + j * half * 0.25) + up * half * 0.4
			var b := a - up * half * 0.8
			var x := (b - a).normalized()
			var z := x.cross(nrm).normalized()
			shapes.ob(st, (a + b) / 2.0 + nrm * 0.003, Vector3(half * 0.8, 0.006, w), Basis(x, nrm.normalized(), z).get_euler(), CUT)
	shapes.mesh(st, Grey.mat("#ffffff", "", true), self)
	shapes.free_root()
