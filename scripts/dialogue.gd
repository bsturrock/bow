class_name Dialogue
extends Node
## Spoken lines and their subtitles: one at a time, not positional, on a "Voice" bus of their own; the HUD
## shows `sub` under `who`. LINES: id -> the take, who says it, and its subtitles, each from the moment
## it's said (s into the take: its transcript's word times, less the lead-in tidy_takes trimmed) until the
## next is, the last until END_HOLD after the line's `end`. Game calls update each frame.

const DIR := "res://assets/audio/voice/"
const BUS := "Voice"
const DB := 0.0
const END_HOLD := 1.2
const LINES := {
	# Hallowmere, as the hunter arrives (Game._intro)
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
	# the Ranger, more of him his hand bell rung and, a beat after, his keys
	# answer far off (Game)
	"gaoler_bell": { "file": "ranger/gaoler_bell", "who": "Ranger", "end": 4.19, "subs": [
		[0.02, "Keys?"],
		[1.1, "Oh, bloody hell, someone's still on duty."],
	] },
	# E at the lift's winch with the cog still gone
	"lift_broken": { "file": "ranger/lift_broken", "who": "Ranger", "end": 2.22, "subs": [
		[0, "Bloody winch is missing a whole cog?"],
	] },
	# the first ride down
	"lift_first_ride": { "file": "ranger/lift_first_ride", "who": "Ranger", "end": 5.42, "subs": [
		[0.05, "Never been particularly fond of going underground."],
		[3.45, "Plenty of time for that when I'm dead."],
	] },
	# down in the Undercroft for the first time
	"under_first": { "file": "ranger/under_first", "who": "Ranger", "end": 3.83, "subs": [
		[0, "Dark as a grave in here."],
		[2.42, "Rather fitting, I suppose."],
	] },
	# the Undercroft without the lantern, a way in (Barks.UNDER_DARK m)
	"under_dark": { "file": "ranger/under_dark", "who": "Ranger", "end": 4.3, "subs": [
		[0.95, "A bit of light would do wonders for my chances of living."],
	] },
	# and further in (Barks.UNDER_DARK_MORE m)
	"under_dark_more": { "file": "ranger/under_dark_more", "who": "Ranger", "end": 6.84, "subs": [
		[0.03, "Lovely place, very welcoming."],
		[2.77, "Particularly fond of the absolutely bloody nothing I can see."],
	] },
	# the floodgate key taken, the register not read yet
	"key_unread": { "file": "ranger/key_unread", "who": "Ranger", "end": 4.73, "subs": [
		[0.02, "Key to the floodgate, eh?"],
		[2.25, "Wonder what the ferryman did to end up down here."],
	] },
	# the floodgate key taken, the gaoler's register already read
	"key_read": { "file": "ranger/key_read", "who": "Ranger", "end": 5.48, "subs": [
		[0.05, "Thrown in a dungeon for questioning a relic?"],
		[3.11, "Beginning to think the ferryman had the right of it."],
	] },
	# the stone in the mill's pulley, tried by hand
	"stone_no_shovel": { "file": "ranger/stone_no_shovel", "who": "Ranger", "end": 5.09, "subs": [
		[0.88, "That's quite stuck."],
		[3.12, "Going to need a tool of some sort."],
	] },
	# the first night round starts
	"night_first": { "file": "ranger/night_first", "who": "Ranger", "end": 4.57, "subs": [
		[0.06, "Never liked this place in daylight."],
		[2.6, "Like it considerably less now."],
	] },
	# the first night round: the first of its dead with their eyes lit, close
	"glowing_first": { "file": "ranger/glowing_first", "who": "Ranger", "end": 2.88, "subs": [
		[0.08, "Well, at least I can bloody see them coming."],
	] },
	# the first kill of the first night round
	"night_first_kill": { "file": "ranger/night_first_kill", "who": "Ranger", "end": 3.04, "subs": [
		[0.31, "You were considerably easier to kill this morning."],
	] },
	# the first night round over
	"night_survived": { "file": "ranger/night_survived", "who": "Ranger", "end": 3.59, "subs": [
		[0.04, "Another night like that, and I'll be joining the bastards."],
	] },
	# the combat quips: one now and then on a kill, at random, rarely (Barks.COMBAT_*); q2 and q5 speak of the
	# night, so only in the night rounds
	"combat_q1": { "file": "ranger/combat_q1", "who": "Ranger", "end": 1.98, "subs": [
		[0.07, "Should have been a bloody fisherman."],
	] },
	"combat_q2": { "file": "ranger/combat_q2", "who": "Ranger", "end": 4.56, "subs": [
		[0.07, "Twenty years in the king's service, never had a night quite like this."],
	] },
	"combat_q3": { "file": "ranger/combat_q3", "who": "Ranger", "end": 3.82, "subs": [
		[0.07, "Come on then, I've had worse than you."],
		[2.81, "Not many, mind."],
	] },
	"combat_q4": { "file": "ranger/combat_q4", "who": "Ranger", "end": 4.42, "subs": [
		[0.07, "If I live through this, I'm finding myself a very dull profession."],
	] },
	"combat_q5": { "file": "ranger/combat_q5", "who": "Ranger", "end": 2.94, "subs": [
		[0.07, "Mother always said nothing good happened after sundown."],
	] },
	"combat_q6": { "file": "ranger/combat_q6", "who": "Ranger", "end": 3.2, "subs": [
		[0.07, "There better be a bloody good ale waiting for me in heaven."],
	] },
	# the monks' journals: the one by the shrine (its three steps), and the one in the chapel's vestry (why
	# the heart was taken out)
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
	# the organ and the priest. The organist's notebook on the organ's keydesk: the organ wakes the thing on
	# the altar, by a crank. And Father Aldric's, by him in his cell under the church: why he's there, and why
	# he has the crank.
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
		[9.12, "I threw it in the water, where the wheel drinks, when they came to grab me."],
		[12.56, "Let them tear the church apart looking."],
		[15.72, "Brother Anselm screams at the bars for it."],
		[19.22, "Let him scream."],
		[21.06, "God forgive me."],
		[22.78, "I helped them carry it up from the lake."],
	] },
	# the gaoler's register on the desk in the lift house: who's in which cell below, and why. Father Aldric's
	# entry is what sends him down for the crank. the deed on Walter Crane's desk in the floodgate house: read,
	# not spoken
	"deed_floodgate": { "file": "text/deed_floodgate", "who": "A deed, on Walter Crane's desk", "end": 14.0, "text_only": true, "subs": [
		[0.0, "Be it known that the weir house and floodgate at Hallowmere"],
		[3.6, "are held of the parish by Walter Crane, ferryman,"],
		[6.8, "he to keep the gate, the boards and the ferry,"],
		[9.6, "and to render one penny at Michaelmas."],
		[12.0, "Witness: Aldric, priest."],
	] },
	# Walter Crane's note, hidden under the straw of his pallet in the floodgate house: why he chained his own
	# gate shut, and so why he's in the first cell with its key. Read, not spoken.
	"note_ferryman": { "file": "text/note_ferryman", "who": "A note, hidden in the straw", "end": 42.3, "text_only": true, "subs": [
		[0.0, "Brother Anselm came again tonight. The gate is to stand open,"],
		[4.4, "day and night, so the wheel turns for his Lord."],
		[7.7, "Thirty years I have kept this water. I know what the lake gives up, and what it keeps."],
		[13.9, "What they hauled out of it is no relic. It does not pray. It hums."],
		[18.6, "Since the wheel began turning, the eels float belly up and the dog will not cross the yard."],
		[25.1, "Our Lord was laid in a tomb, not dragged up out of the mud."],
		[29.3, "Whatever answers Anselm's prayers, it is not God."],
		[32.8, "Tomorrow I chain the gate and keep the key on me. Let him call it heresy."],
		[38.0, "If it be heresy to fear the Devil, then I am a heretic. W.C."],
	] },
	"register_cells": { "file": "monk/register_1", "who": "Register of the penitents' cells", "end": 20.92, "subs": [
		[0.08, "First cell. Walter Crane, ferryman."],
		[3.54, "Spoke against the relic in the square."],
		[6.1, "Second cell. Father Aldric. Defacing the organ."],
		[10.4, "Third cell. Brother Edmund. For his own protection."],
		[16.18, "Bread and water at prime."],
		[18.5, "Do not open the cells after dark."],
	] },
	# Brother Edmund (Lab, Edmund), in his cage in Anselm's laboratory and after: text only till the user records
	# them (files under voice/edmund/ drop in by name). And Anselm's notes, read on his desk.
	"edmund_first": { "file": "edmund/first", "who": "Brother Edmund", "end": 16.4, "retake": true, "subs": [
		[0.0, "Who's there? You're not Anselm. Thank God, you're not Anselm."],
		[4.45, "He's gone. There's a way down out of here, under the chapel. He barred the door and took it."],
		[12.35, "Please. Don't go. It's so loud in here."],
	] },
	"edmund_needs": { "file": "edmund/needs", "who": "Brother Edmund", "end": 18.4, "retake": true, "subs": [
		[0.0, "It hums. The sickness. It came up out of the lake in that ship, and he put it in me on purpose."],
		[9.06, "Three things. Bring me three things and I can think again."],
		[13.89, "The brewer's dark ale. My beads. My psalter. Please."],
	] },
	"edmund_need_stout": { "file": "edmund/need_stout", "who": "Brother Edmund", "end": 13.1, "retake": true, "subs": [
		[0.0, "The brewer's dark. Old Thomas brewed it with the lake water."],
		[4.83, "The ship bleeds something into the lake. Not the sickness. Something against it. His ale is full of it."],
	] },
	"edmund_need_beads": { "file": "edmund/need_beads", "who": "Brother Edmund", "end": 10.4, "retake": true, "subs": [
		[0.0, "My beads. Anselm tore them off me the first night, in the cell."],
		[5.6, "He said I wouldn't need prayers where I was going."],
	] },
	"edmund_need_psalter": { "file": "edmund/need_psalter", "who": "Brother Edmund", "end": 8.1, "retake": true, "subs": [
		[0.0, "My psalter. It's in the vestry, on the desk."],
		[4.06, "I need to read words that are mine."],
	] },
	"edmund_given_stout": { "file": "edmund/given_stout", "who": "Brother Edmund", "end": 9.7, "retake": true, "subs": [
		[0.0, "Oh. Oh, that's... it's quieter."],
		[2.52, "They were trying to help, you know. The ones from the ship. It was never them."],
	] },
	"edmund_given_beads": { "file": "edmund/given_beads", "who": "Brother Edmund", "end": 7.0, "retake": true, "subs": [
		[0.0, "Ave Maria, gratia plena... I remember how it goes."],
		[4.06, "I remember who I was."],
	] },
	"edmund_given_psalter": { "file": "edmund/given_psalter", "who": "Brother Edmund", "end": 7.0, "retake": true, "subs": [
		[0.0, "Out of the depths have I cried unto thee."],
		[4.06, "Out of the depths. Yes."],
	] },
	"edmund_free": { "file": "edmund/free", "who": "Brother Edmund", "end": 31.1, "retake": true, "subs": [
		[0.0, "Listen, while I've my wits. The ones from the ship came to take the sickness back."],
		[6.75, "Anselm learned all they'd teach him. Then he turned on them."],
		[11.58, "He doesn't want a cure. He wants it to obey. The dead, doing as they're told, forever."],
		[18.72, "The pillars feed it into me. Break the lights at their tops, all three, and the cage will fall."],
		[26.63, "And whatever I say after, don't you trust me."],
	] },
	"edmund_pylon": { "file": "edmund/pylon", "who": "Brother Edmund", "end": 2.9, "retake": true, "subs": [
		[0.0, "Yes. That's it. Go on."],
	] },
	"edmund_out": { "file": "edmund/out", "who": "Brother Edmund", "end": 10.3, "retake": true, "subs": [
		[0.0, "Air. Real air. I'd forgotten..."],
		[2.52, "No. It isn't gone. He fed me too much of it. It's coming up."],
		[8.51, "Run. RUN."],
	] },
	"edmund_turn": { "file": "edmund/turn", "who": "Edmund, the Unfeeling", "end": 3.3, "retake": true, "subs": [
		[0.0, "I CANNOT DIE. HE PROMISED ME."],
	] },
	"edmund_nopain": { "file": "edmund/nopain", "who": "Edmund, the Unfeeling", "end": 2.5, "retake": true, "subs": [
		[0.0, "IT DOES NOT HURT."],
	] },
	"edmund_pain": { "file": "edmund/pain", "who": "Edmund, the Unfeeling", "end": 3.3, "retake": true, "subs": [
		[0.0, "What... what is this? It HURTS."],
	] },
	"edmund_phase2": { "file": "edmund/phase2", "who": "Edmund, the Unfeeling", "end": 4.8, "retake": true, "subs": [
		[0.0, "Come out of the glass, brothers. He made you too."],
	] },
	"edmund_phase3": { "file": "edmund/phase3", "who": "Edmund, the Unfeeling", "end": 4.8, "retake": true, "subs": [
		[0.0, "Let it all come up. LET IT ALL COME UP."],
	] },
	"edmund_death": { "file": "edmund/death", "who": "Brother Edmund", "end": 9.1, "retake": true, "subs": [
		[0.0, "It's quiet. It's so quiet."],
		[2.52, "Find them. The ones from the ship. They can stop him."],
		[7.35, "Thank you."],
	] },
	"notes_anselm": { "file": "text/notes_anselm", "who": "Brother Anselm's notes", "end": 29.3, "text_only": true, "subs": [
		[0.0, "Day forty. The Visitors' draught slows it. Withheld, it takes him in hours. I have withheld it."],
		[7.14, "He feels nothing while the pillars feed him. He weeps when they stop. Fear is useful."],
		[13.89, "The Visitors want it burned out of the world. Fools. A dead man who obeys wants no wages and no bread."],
		[22.57, "They would not be told. I have dealt with them. The work goes on below."],
	] },
	"notes_anselm_last": { "file": "text/notes_anselm_last", "who": "A torn page", "end": 17.6, "text_only": true, "subs": [
		[0.0, "A page torn from his notes, under the font:"],
		[4.06, "Their vessel still lies in the lake. While it does, they can undo the work."],
		[10.43, "I go below, to what the first brothers sealed away. Let them come for me there."],
	] },
	# the shrine's quest (Shrine.LINES): the heart back in, the bells' energy come, up to it awake for the
	# first time, the first gift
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
var heard := {}                 # lines played at least once (Barks: has he read the register?)
var t := 0.0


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
	heard[id] = true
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
