class_name Music
extends Node
## Quiet background music (the user's tracks, assets/audio/music): one after another and round again,
## each crossfading into the next over FADE seconds (a single track crossfades into its own start). Not
## positional, on its own "Music" bus, which sits low under the game, its top end down: ambience, not a score.

const DIR := "res://assets/audio/music/"
const TRACKS := ["beneath_the_old_stones", "beneath_the_old_stones_2"]
const BUS := "Music"
# the tracks are mastered loud (about -17.5 dB RMS): this puts them near -45, under the footsteps (about
# -40) and well under hits and blasts (user: "really in the background, not overshadowing sound effects";
# then "a touch" up from -30)
const BUS_DB := -27.0
const SHELF_HZ := 3000.0        # and their top end down, out of the way of the crackles and impacts
const SHELF_DB := -6.0
const FADE := 4.0
const SILENT := -60.0

var streams: Array = []         # AudioStream per track that loaded
var players: Array[AudioStreamPlayer] = []
var track := -1                 # index into streams of the one playing
var up := 0                     # which of the two players carries it
var on := true                  # the debug panel can turn it off
var _fading := false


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
	if not p.playing:
		_next((track + 1) % streams.size())
		return
	var left: float = p.stream.get_length() - p.get_playback_position()
	if left < FADE and not _fading:
		_next((track + 1) % streams.size())


## Start track `i` on the other player, fading it in while the one that was playing fades out.
func _next(i: int) -> void:
	var old := players[up]
	up = 1 - up
	track = i
	var p := players[up]
	p.stream = streams[i]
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
