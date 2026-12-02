class_name Dialogue
extends Node
## Spoken lines (the user's, in the Ranger's voice) and their subtitles: one at a time, not positional, on
## a "Voice" bus of their own; the HUD shows `sub` under `who`. LINES: id -> the take, who says it, and its
## subtitles, each from the moment it's said (s into the take: its transcript's word times, less the
## lead-in tidy_takes trimmed) until the next is, the last until END_HOLD after the line's `end`. Game
## calls update() each frame.

const DIR := "res://assets/audio/voice/"
const BUS := "Voice"
const DB := 0.0
const END_HOLD := 1.2
const LINES := {
	# Hallowmere, as the hunter arrives (Game._intro; user: "what could play on the start of this map")
	"hallowmere_intro": { "file": "ranger/hallowmere_intro", "who": "Ranger", "end": 11.6, "subs": [
		[2.04, "Not a soul on the road."],
		[4.34, "No smoke from the chimneys."],
		[6.7, "Even the bloody birds have gone quiet."],
		[9.58, "What in God's name has happened here?"],
	] },
	# the smithy quest (Quests): its doors locked, the key under the smith's cart, the doors open
	"smithy_locked": { "file": "ranger/smithy_locked", "who": "Ranger", "end": 5.97, "subs": [
		[1.77, "Locked."],
		[2.71, "Bloody typical."],
		[4.45, "Must be a key about somewhere."],
	] },
	"smithy_key": { "file": "ranger/smithy_key", "who": "Ranger", "end": 5.44, "subs": [
		[0.0, "What's this, then?"],
		[1.52, "An old iron key."],
		[4.54, "About time."],
	] },
	"smithy_open": { "file": "ranger/smithy_open", "who": "Ranger", "end": 6.32, "subs": [
		[1.06, "There we are."],
		[4.02, "Let's see what the old smith left behind."],
	] },
}

var player: AudioStreamPlayer
var streams := {}               # id -> AudioStream
var line := ""                  # the line being said ("" none)
var sub := ""                   # its subtitle now ("" before the first)
var who := ""
var t := 0.0                    # s into it


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
	player = AudioStreamPlayer.new()
	player.bus = BUS
	player.volume_db = DB
	add_child(player)
	for id: String in LINES:
		var path := DIR + String(LINES[id].file) + ".wav"
		if ResourceLoader.exists(path):
			streams[id] = load(path)


## Say line `id` from the top (cutting off any other). Returns how long it holds the screen (s), 0 if
## there's no such line.
func play(id: String) -> float:
	if not LINES.has(id):
		return 0.0
	line = id
	t = 0.0
	sub = ""
	who = String(LINES[id].who)
	if player and streams.has(id):
		player.stream = streams[id]
		player.play()
	return length(id)


## How long line `id` holds the screen: until its last subtitle goes.
func length(id: String) -> float:
	return float(LINES[id].end) + END_HOLD if LINES.has(id) else 0.0


func stop() -> void:
	line = ""
	sub = ""
	if player:
		player.stop()


func update(dt: float) -> void:
	if line == "":
		return
	t += dt
	var l: Dictionary = LINES[line]
	if t >= float(l.end) + END_HOLD:
		stop()
		return
	sub = ""
	for s: Array in l.subs:
		if t >= float(s[0]):
			sub = String(s[1])
