extends RefCounted
## Spoken lines: each has its take, about as long as its subtitles run; the subtitles come in as they're
## said, one after another, and go when the line's done.

const DT := 1.0 / 60.0


func _dialogue() -> Dialogue:
	var d := Dialogue.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(d)
	return d


func test_every_line_has_its_take() -> String:
	var d := _dialogue()
	var err := ""
	for id: String in Dialogue.LINES:
		if bool(Dialogue.LINES[id].get("text_only", false)) or bool(Dialogue.LINES[id].get("retake", false)):
			continue   # written (or rewritten), waiting for the user's take
		if not d.streams.has(id):
			err = "no take for %s" % id
			break
		var take_s := (d.streams[id] as AudioStream).get_length()
		if absf(take_s - float(Dialogue.LINES[id].end)) > 0.6:
			err = "%s: the take runs %.2f s, its subtitles end at %.2f" % [id, take_s, float(Dialogue.LINES[id].end)]
	d.queue_free()
	return err


func test_subtitles_follow_the_line() -> String:
	var d := _dialogue()
	var id := "hallowmere_intro"
	var hold := d.play(id)
	var subs: Array = Dialogue.LINES[id].subs
	var seen: Array = []
	var t := 0.0
	var err := ""
	while d.line != "" and t < 30.0:
		d.update(DT)
		t += DT
		if t < float(subs[0][0]) - DT and d.sub != "":
			err = "a subtitle before he speaks: %s" % d.sub
		if d.sub != "" and (seen.is_empty() or seen[-1][1] != d.sub):
			seen.append([t, d.sub])
	if err == "" and seen.size() != subs.size():
		err = "%d subtitles shown, %d in the line" % [seen.size(), subs.size()]
	for i in mini(seen.size(), subs.size()):
		if err == "" and (seen[i][1] != subs[i][1] or absf(float(seen[i][0]) - float(subs[i][0])) > 2.0 * DT):
			err = "subtitle %d: %s at %.2f s, want %s at %.2f" % [i, seen[i][1], seen[i][0], subs[i][1], subs[i][0]]
	if err == "" and (absf(t - hold) > 2.0 * DT or d.sub != ""):
		err = "the line held %.2f s (want %.2f), subtitle after: '%s'" % [t, hold, d.sub]
	d.queue_free()
	return err
