class_name HandBell
extends Node3D
## The gaoler's hand bell (user, 2026-12-04: "is there something we can do that would cause the gaoler to spawn
## in the next round?" -> a bell, found elsewhere, "has to be rung in the lift house to work"). He rang it at
## prime with the bread and water (his register). It hangs on a nail on the gibbet's post in the square (Crafting's
## part "bell": E takes it); in the lift house an iron hook by his desk takes it (E: hang it), and from then on E
## there rings it, once a round: if the cog's still on him, he walks the next round (Horde.gaoler_called), and
## far off his keys answer. Off him, nobody answers.
##
## `near` gives { prompt, use, ok }; `events` ({ kind }): "hung", "rung" { answered }.

const REACH := 1.0

var hook := Vector3.INF         # where it hangs (MapBuilder.quest.lift.bell_hook)
var hung := false
var rung_round := -1            # the round it was last rung in (once a round)
var events: Array = []
var sfx: Sfx
var bell_n: Node3D              # the bell on its hook, once hung
var _swing := 0.0               # s left of its swing
var shapes := Shapes.new()


func setup(quest: Dictionary, sfx_: Sfx) -> HandBell:
	sfx = sfx_
	hook = quest.get("lift", {}).get("bell_hook", Vector3.INF)
	if hook != Vector3.INF:
		_build()
	return self


## What E does here: `carrying` the bell (Crafting), `round` the horde's, `wanted` the cog still on him.
func near(pos: Vector3, carrying: bool, round_: int) -> Dictionary:
	if hook == Vector3.INF or Vector2(pos.x - hook.x, pos.z - hook.z).length() > REACH + 0.4:
		return {}
	if not hung:
		return { "prompt": "HANG THE GAOLER'S HAND BELL", "use": hang, "ok": true } if carrying else {}
	if rung_round == round_:
		return { "prompt": "THE BELL HAS BEEN RUNG", "use": func() -> void: pass, "ok": false }
	return { "prompt": "RING THE GAOLER'S HAND BELL", "use": ring.bind(round_), "ok": true }


func hang() -> void:
	if hung:
		return
	hung = true
	bell_n.visible = true
	if sfx:
		sfx.play("lift_fit", hook)
	events.append({ "kind": "hung" })


## Rung: its peal, a swing; Game calls him (or doesn't, if the cog's off him) and has the keys answer.
func ring(round_: int) -> void:
	if not hung or rung_round == round_:
		return
	rung_round = round_
	_swing = 1.6
	if sfx:
		sfx.play("hand_bell", hook)
	events.append({ "kind": "rung" })


func _process(dt: float) -> void:
	if bell_n == null:
		return
	_swing = maxf(0.0, _swing - dt)
	bell_n.rotation.x = sin(_swing * 18.0) * 0.6 * _swing / 1.6


# ------------------------------------------------------------------ its looks
## The iron hook on the wall (always there: an empty hook by the desk), and the bell, shown once hung.
func _build() -> void:
	var mat := Grey.mat("#ffffff", "", true)
	var st := Shapes.begin()
	shapes.ob(st, hook + Vector3(0, 0.12, -0.05), Vector3(0.06, 0.2, 0.03), Vector3.ZERO, "#2e2f33")      # its plate
	shapes.ob(st, hook + Vector3(0, 0.05, 0.03), Vector3(0.025, 0.025, 0.14), Vector3.ZERO, "#2e2f33")   # its arm
	shapes.ob(st, hook + Vector3(0, 0.09, 0.09), Vector3(0.025, 0.08, 0.025), Vector3.ZERO, "#2e2f33")   # turned up
	shapes.mesh(st, mat, self)
	bell_n = Node3D.new()
	bell_n.position = hook + Vector3(0, 0.05, 0.09)
	bell_n.scale = Vector3.ONE * 1.8
	add_child(bell_n)
	var bs := Shapes.begin()
	model(shapes, bs, Vector3(0, -0.02, 0), true)
	shapes.mesh(bs, mat, bell_n)
	bell_n.visible = false
	shapes.free_root()


## The bell: a bronze cup, its lip, a clapper, a turned wooden handle (up, or `hanging` from a loop at its top).
static func model(sh: Shapes, st: SurfaceTool, at: Vector3, hanging := false) -> void:
	var bronze := Color("#9a7a3a")
	var down := -1.0 if hanging else 1.0
	var base := at + Vector3(0, -0.17 if hanging else 0.0, 0)
	sh.lathe(st, base, [[0.0, 0.14], [0.035, 0.14], [0.05, 0.11], [0.06, 0.05], [0.075, 0.01], [0.08, 0.0], [0.07, 0.0]], bronze, 12)
	sh.tube(st, base + Vector3(0, -0.02, 0), base + Vector3(0, 0.06, 0), 0.012, Color("#4a4030"), 6)   # the clapper
	if hanging:
		sh.ring(st, at + Vector3(0, -0.02, 0), Vector3.RIGHT, 0.012, 0.024, 0.01, Color("#4a4030"), 10)
	else:
		sh.tube(st, base + Vector3(0, 0.14, 0), base + Vector3(0, 0.32 * down, 0), 0.018, Color("#6a4a30"), 8)
