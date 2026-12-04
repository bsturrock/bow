extends RefCounted
## The Ranger's asides (2026-12-04): once only, never over another line, dropped if they can't be said in time;
## the fight quips rare; the dark lines below by how far in he's gone, not with the lantern.


func _barks() -> Barks:
	var d := Dialogue.new()   # (not in the tree: no sound, only its state)
	return Barks.new(d)


func test_once_waits_for_quiet_and_only_once() -> String:
	var b := _barks()
	var out := ""
	b.dialogue.play("smithy_locked")
	b.once("lift_broken")
	b.update(0.5)
	if b.dialogue.line != "smithy_locked":
		out = "talked over: %s" % b.dialogue.line
	b.dialogue.stop()
	b.update(0.1)
	if out == "" and b.dialogue.line != "lift_broken":
		out = "not said once quiet: '%s'" % b.dialogue.line
	b.dialogue.stop()
	b.once("lift_broken")
	b.update(0.1)
	if out == "" and b.dialogue.line != "":
		out = "said twice"
	b.dialogue.play("smithy_locked")
	b.once("stone_no_shovel")
	for i in 100:
		b.update(0.1)
		b.dialogue.t = 0.0   # (kept talking)
	b.dialogue.stop()
	b.update(0.1)
	if out == "" and b.dialogue.line == "stone_no_shovel":
		out = "said long after its moment"
	b.dialogue.free()
	return out


func test_quips_are_rare() -> String:
	var b := _barks()
	var said := 0
	var t := 0.0
	for i in 2000:   # a kill every 0.5 s for a quarter hour or so
		b.update(0.5)
		t += 0.5
		b.dialogue.stop()
		var before := b._combat_t
		b.killed(false)
		if b._combat_t > before:
			said += 1
			if NIGHT_SAID.has(b.dialogue.line):
				b.dialogue.free()
				return "a night quip by day"
	b.dialogue.free()
	return "" if said >= 2 and said <= int(t / Barks.COMBAT_GAP) + 1 else "%d quips in %.0f s" % [said, t]

const NIGHT_SAID := ["combat_q2", "combat_q5"]


func test_the_dark_below_by_how_far_in() -> String:
	var b := _barks()
	var out := ""
	var at := Vector3(10, 0, 100)
	b.landed_below(at)
	for i in 20:
		b.update(0.1)
	b.dialogue.stop()
	b.below(at + Vector3(3, 0, 0), false)
	b.update(0.1)
	if b.said.has("under_dark"):
		out = "the dark line 3 m in"
	b.below(at + Vector3(8, 0, 0), true)
	if out == "" and b.said.has("under_dark"):
		out = "the dark line with the lantern"
	b.below(at + Vector3(8, 0, 0), false)
	b.update(0.1)
	if out == "" and b.dialogue.line != "under_dark":
		out = "no dark line 8 m in: '%s'" % b.dialogue.line
	b.dialogue.stop()
	b.below(at + Vector3(20, 0, 0), false)
	if out == "" and b.said.has("under_dark_more"):
		out = "the second straight after the first"
	for i in 200:
		b.update(0.1)
	b.below(at + Vector3(20, 0, 0), false)
	if out == "" and not b.said.has("under_dark_more"):
		out = "no second line further in"
	b.dialogue.free()
	return out
