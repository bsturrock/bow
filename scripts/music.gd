class_name Music
extends Node

const DIR := "res://assets/audio/music/"
const TRACKS := ["beneath_the_old_stones", "beneath_the_old_stones_2"]
const BOSS := "ruin_of_the_sanctum"
const BOSS_DB := -9.0
const PIECE_DB := -15.0
const BUS := "Music"
const BUS_DB := -27.0
const SHELF_HZ := 3000.0
const SHELF_DB := -6.0
const FADE := 4.0
const SILENT := -60.0

var streams: Array = []
var players: Array[AudioStreamPlayer] = []
var track := -1
var rng := RandomNumberGenerator.new()
var up := 0
var on := true
var _fading := false
var boss_stream: AudioStream
var in_boss := false
var piece_stream: AudioStream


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
					(s as AudioStreamMP3).loop = false
				elif s is AudioStreamOggVorbis:
					(s as AudioStreamOggVorbis).loop = false
				streams.append(s)
				break
	boss_stream = Music.load_piece(BOSS)
	for k in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = SILENT
		add_child(p)
		players.append(p)
	if not streams.is_empty():
		_next(rng.randi() % streams.size())


func _process(_dt: float) -> void:
	if streams.is_empty() or not on:
		return
	var p := players[up]
	if piece_stream:
		return
	if in_boss:
		if not p.playing or p.stream.get_length() - p.get_playback_position() < FADE and not _fading:
			_play(boss_stream)
		return
	if not p.playing:
		_next((track + 1) % streams.size())
		return
	var left: float = p.stream.get_length() - p.get_playback_position()
	if left < FADE and not _fading:
		_next((track + 1) % streams.size())


func boss() -> void:
	if in_boss or boss_stream == null:
		return
	in_boss = true
	_play(boss_stream)
	_bus_to(BOSS_DB)


func boss_end() -> void:
	if not in_boss:
		return
	in_boss = false
	_next((track + 1) % maxi(1, streams.size()))
	_bus_to(BUS_DB)


func piece(s: AudioStream) -> void:
	if s == null or piece_stream:
		return
	piece_stream = s
	_play(s)
	_bus_to(PIECE_DB)


func piece_falls_away(over: float) -> void:
	if piece_stream == null:
		return
	var p := players[up]
	create_tween().tween_property(p, "volume_db", SILENT, over).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func piece_end() -> void:
	if piece_stream == null:
		return
	piece_stream = null
	_bus_to(BOSS_DB if in_boss else BUS_DB)
	if in_boss:
		_play(boss_stream)
	else:
		_next((track + 1) % maxi(1, streams.size()))


static func load_piece(id: String) -> AudioStream:
	for ext: String in [".mp3", ".ogg", ".wav"]:
		if ResourceLoader.exists(DIR + id + ext):
			var s: AudioStream = load(DIR + id + ext)
			if s is AudioStreamMP3:
				(s as AudioStreamMP3).loop = false
			return s
	return null


func _bus_to(db: float) -> void:
	var i := AudioServer.get_bus_index(BUS)
	var from := AudioServer.get_bus_volume_db(i)
	create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(i, v), from, db, FADE)


func _next(i: int) -> void:
	if streams.is_empty():
		return
	track = i
	_play(streams[i])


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


func set_on(v: bool) -> void:
	on = v
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), not v)
