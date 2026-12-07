class_name Music
extends Node
## Quiet background music: one after another and round again, each crossfading into the next over FADE seconds
## (a single track crossfades into its own start). Not positional, on its own "Music" bus, which sits low
## under the game, its top end down: ambience, not a score.

const DIR := "res://assets/audio/music/"
const TRACKS := ["beneath_the_old_stones", "beneath_the_old_stones_2"]
## A boss fight's own (the user's, 2026-12-06: Edmund): it takes over (`boss`), round and round, the bus brought up
## out of the background (BOSS_DB) for it, till the fight's done (`boss_end`).
const BOSS := "ruin_of_the_sanctum"
const BOSS_DB := -9.0            # (user: "music needs to be louder": was -17)
const BUS := "Music"
# the tracks are mastered loud (about -17.5 dB RMS): this puts them near -45, under the footsteps (about
# -40) and well under hits and blasts: in the background, never over the sound effects
const BUS_DB := -27.0
const SHELF_HZ := 3000.0        # and their top end down, out of the way of the crackles and impacts
const SHELF_DB := -6.0
const FADE := 4.0
const SILENT := -60.0

var streams: Array = []
var players: Array[AudioStreamPlayer] = []
var track := -1                 # index into streams of the one playing
var up := 0                     # which of the two players carries it
var on := true
var _fading := false
var boss_stream: AudioStream
var in_boss := false


func _ready() -> void:
	name = "Music"
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, BUS_DB)
		var shelf := AudioEffectHighShelfFilter.new()
		shelf.cutoff_hz = SHELF_HZ
		shelf.gain = db_to_linear(SHELF_DB)
		AudioServer.add_bus_effect(i, shelf)
	for t: String in TRACKS:
		for ext: String in [".mp3", ".ogg", ".wav"]:
			if ResourceLoader.exists(DIR + t + ext):
				var s: AudioStream = load(DIR + t + ext)
				if s is AudioStreamMP3:
					(s as AudioStreamMP3).loop = false   # we go round ourselves, with a crossfade
				elif s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = false
				streams.append(s)
				break
	for ext: String in [".mp3", ".ogg", ".wav"]:
		if ResourceLoader.exists(DIR + BOSS + ext):
			boss_stream = load(DIR + BOSS + ext)
			if boss_stream is AudioStreamMP3:
				(boss_stream as AudioStreamMP3).loop = false
			break
	for k in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = SILENT
		add_child(p)
		players.append(p)
	if not streams.is_empty():
		_next(randi() % streams.size())


func _process(_dt: float) -> void:
	if streams.is_empty() or not on:
		return
	var p := players[up]
	if in_boss:   # round again into its own start
		if not p.playing or p.stream.get_length() - p.get_playback_position() < FADE and not _fading:
			_play(boss_stream)
		return
	if not p.playing:
		_next((track + 1) % streams.size())
		return
	var left: float = p.stream.get_length() - p.get_playback_position()
	if left < FADE and not _fading:
		_next((track + 1) % streams.size())


## The boss's track in over whatever's playing, the bus up for it.
func boss() -> void:
	if in_boss or boss_stream == null:
		return
	in_boss = true
	_play(boss_stream)
	_bus_to(BOSS_DB)


## The fight's over: back to the quiet ones, the bus back down.
func boss_end() -> void:
	if not in_boss:
		return
	in_boss = false
	_next((track + 1) % maxi(1, streams.size()))
	_bus_to(BUS_DB)


func _bus_to(db: float) -> void:
	var i := AudioServer.get_bus_index(BUS)
	var from := AudioServer.get_bus_volume_db(i)
	create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(i, v), from, db, FADE)


## Start track `i` on the other player, fading it in while the one that was playing fades out.
func _next(i: int) -> void:
	if streams.is_empty():
		return
	track = i
	_play(streams[i])


## `s` in on the other player, fading in while the one that was playing fades out.
func _play(s: AudioStream) -> void:
	var old := players[up]
	up = 1 - up
	var p := players[up]
	p.stream = s
	p.volume_db = SILENT
	p.play()
	_fading = true
	var tw := create_tween().set_parallel()
	tw.tween_property(p, "volume_db", 0.0, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		tw.tween_property(old, "volume_db", SILENT, FADE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		old.stop()
		_fading = false)


## Music on or off (the debug panel).
func set_on(v: bool) -> void:
	on = v
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not v)
