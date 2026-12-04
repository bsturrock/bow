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
	# the monks' journals (the user's lines, 2026-12-02): the one by the shrine (its three steps), and the one
	# in the chapel's vestry (why the heart was taken out)
	"journal_shrine": { "file": "monk/journal_1", "who": "Monk's journal", "end": 17.64, "subs": [
		[0.04, "The Lord will not bestow His gifts upon those who merely ask."],
		[6.62, "First, His heart must be returned,"],
		[10.26, "then His voice must be heard."],
		[13.62, "Finally, the faithful must stand before Him in judgment."],
	] },
	"journal_church": { "file": "monk/journal_2", "who": "Monk's journal", "end": 20.52, "subs": [
		[0.08, "Brother Edmund received the Lord's strength on Tuesday."],
		[4.42, "By Thursday, he could no longer feel pain."],
		[8.08, "On Sunday, we found him tearing at his own flesh,"],
		[11.78, "convinced that he could not die."],
		[15.74, "I've had the groundskeeper remove the heart."],
		[19.3, "I don't know what to do."],
	] },
	# the organ and the priest (the user's takes, 2026-12-03).
	# The organist's notebook on the organ's keydesk: the organ wakes the thing on the altar, by a crank. And
	# Father Aldric's, by him in his cell under the church: why he's there, and why he has the crank.
	# (2026-12-03: the hymn's line added, "when the hymn is sung as the windows tell it": its timing is a guess
	# past the old take's end, till the line's recorded)
	"journal_organ": { "file": "monk/journal_3", "who": "Organist's notebook", "end": 16.4, "retake": true, "subs": [
		[0.08, "Brother Anselm says the Lord stirs only when the organ sings."],
		[5.0, "Forty turns of the crank before matins,"],
		[7.56, "and the light runs from the pipes to the altar."],
		[10.82, "My arms ache."],
		[12.6, "And only when the hymn is sung as the windows tell it."],
	] },
	"journal_priest": { "file": "priest/journal_1", "who": "Father Aldric's journal", "end": 24.81, "retake": true, "subs": [
		[0.0, "They have locked me below with the bones."],
		[3.14, "I took the handle from the organ before vespers,"],
		[6.2, "and the thing upon the altar sleeps."],
		[9.12, "I threw it in the water, where the wheel drinks, when they came to grab me."],   # (2026-12-03; to be re-recorded)
		[12.56, "Let them tear the church apart looking."],
		[15.72, "Brother Anselm screams at the bars for it."],
		[19.22, "Let him scream."],
		[21.06, "God forgive me."],
		[22.78, "I helped them carry it up from the lake."],
	] },
	# the gaoler's register on the desk in the lift house (user, 2026-12-03: "a list of prisoners and reasons for
	# imprisonment... somewhere in the church"): who's in which cell below, and why. Father Aldric's entry is
	# what sends him down for the crank.
	# the deed on Walter Crane's desk in the floodgate house (user, 2026-12-04: "a desk should have some
	# documentation that says the building is owned by" him): read, not spoken
	"deed_floodgate": { "file": "text/deed_floodgate", "who": "A deed, on Walter Crane's desk", "end": 14.0, "text_only": true, "subs": [
		[0.0, "Be it known that the weir house and floodgate at Hallowmere"],
		[3.6, "are held of the parish by Walter Crane, ferryman,"],
		[6.8, "he to keep the gate, the boards and the ferry,"],
		[9.6, "and to render one penny at Michaelmas."],
		[12.0, "Witness: Aldric, priest."],
	] },
	"register_cells": { "file": "monk/register_1", "who": "Register of the penitents' cells", "end": 20.92, "subs": [
		[0.08, "First cell. Walter Crane, ferryman."],
		[3.54, "Spoke against the relic in the square."],
		[6.1, "Second cell. Father Aldric. Defacing the organ."],
		[10.4, "Third cell. Brother Edmund. For his own protection."],
		[16.18, "Bread and water at prime."],
		[18.5, "Do not open the cells after dark."],
	] },
	# the shrine's quest (Shrine.LINES; the user's, 2026-12-02): the heart back in, the bells' energy come, up
	# to it awake for the first time, the first gift
	"shrine_heart": { "file": "ranger/shrine_heart", "who": "Ranger", "end": 7.76, "subs": [
		[0.26, "Stone and metal should not move of their own accord."],
		[4.64, "I fear the brothers mistook something else for God."],
	] },
	"shrine_bells": { "file": "ranger/shrine_bells", "who": "Ranger", "end": 7.92, "subs": [
		[0.18, "Such power from the ringing of bells?"],
		[3.3, "This is no earthly thing."],
		[5.74, "What in God's name have I summoned?"],
	] },
	"shrine_awake": { "file": "ranger/shrine_awake", "who": "Ranger", "end": 4.44, "subs": [
		[0.2, "I should destroy this thing."],
		[2.6, "Why can I not bring myself to?"],
	] },
	"shrine_first_buff": { "file": "ranger/shrine_first_buff", "who": "Ranger", "end": 5.5, "subs": [
		[0.0, "A gift or a curse?"],
		[3.48, "What price shall I pay for this?"],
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
