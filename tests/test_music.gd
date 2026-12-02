extends RefCounted
## Music: every track loads (not looping on its own), it starts on one, and each next one goes to the
## other player so the two can crossfade; with one track it goes round to itself.


func test_tracks_load_and_take_turns() -> String:
	var m := Music.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(m)
	if m.streams.size() != Music.TRACKS.size():
		return "%d of %d tracks loaded" % [m.streams.size(), Music.TRACKS.size()]
	for s: AudioStream in m.streams:
		if s is AudioStreamMP3 and (s as AudioStreamMP3).loop:
			return "a track loops by itself (no crossfade)"
	var first := m.up
	var t := m.track
	if m.players[first].stream != m.streams[t]:
		return "not started"
	m._next((t + 1) % m.streams.size())
	if m.up == first or m.track != (t + 1) % m.streams.size() or m.players[m.up].stream != m.streams[m.track]:
		return "the next track didn't go to the other player"
	if AudioServer.get_bus_index(Music.BUS) < 0 or AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Music.BUS)) > -25.0:
		return "no quiet music bus"
	m.set_on(false)
	var muted := AudioServer.is_bus_mute(AudioServer.get_bus_index(Music.BUS))
	m.set_on(true)
	m.queue_free()
	return "" if muted else "off didn't mute it"
