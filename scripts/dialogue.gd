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
	# raving, before the ale: he talks on, whether anyone's listening or not (Lab.ramble, while the hunter's in the room)
	# raving, before the ale (the user's take, 2026-12-07, cut at its pauses): the first when he walks in,
	# then the rest round and round while the hunter's in the room (Lab.ramble)
	"edmund_first": { "file": "edmund/first", "who": "Brother Edmund", "end": 25.73, "subs": [
		[0.00, "Brother, is that you? Have you brought my supper?"],
		[4.15, "No. No, I don't know your face."],
		[6.97, "Did they send you to listen?"],
		[8.71, "To write down the things I say?"],
		[11.25, "Go on then, write this. Brother Edmund requires a cup of lantern ale."],
		[16.45, "Not another sermon, not another bloody blessing."],
		[19.67, "Just a cup of ale and a moment's peace."],
		[22.89, "Is that truly so much to ask of a dying man?"],
	] },
	"edmund_ramble_01": { "file": "edmund/ramble_01", "who": "Brother Edmund", "end": 7.24, "subs": [
		[0.00, "No, no, no. I have told you already."],
		[3.24, "I will not go back there. You cannot make me."],
		[6.02, "I said I will not!"],
	] },
	"edmund_ramble_02": { "file": "edmund/ramble_02", "who": "Brother Edmund", "end": 15.15, "subs": [
		[0.00, "Oh, where is that wretched ale?"],
		[2.33, "The lantern ale. A single cup."],
		[4.37, "That's all I need. It keeps them quiet for a little while."],
		[8.01, "They don't like it when I drink."],
		[9.95, "They don't like it at all. Perhaps I ought to drink the whole bloody barrel."],
	] },
	"edmund_ramble_03": { "file": "edmund/ramble_03", "who": "Brother Edmund", "end": 13.37, "subs": [
		[0.00, "Thirty years. Thirty years I have knelt before Him."],
		[4.55, "Never missed a prayer, never turned away a hungry man, and this, this is my reward?"],
		[11.25, "Oh, how the heavens must rejoice."],
	] },
	"edmund_ramble_04": { "file": "edmund/ramble_04", "who": "Brother Edmund", "end": 10.63, "subs": [
		[0.00, "The ale. Where is the lantern ale?"],
		[2.89, "There was peace at the bottom of that cup, more peace than I ever found upon my knees."],
		[8.33, "Forgive me, Father. Forgive me."],
	] },
	"edmund_ramble_05": { "file": "edmund/ramble_05", "who": "Brother Edmund", "end": 10.15, "subs": [
		[0.00, "I can feel it moving again, beneath the flesh, behind the eyes."],
		[4.53, "It crawls when I sleep. It whispers when I wake."],
		[8.03, "No, those are my thoughts. Mine!"],
	] },
	"edmund_ramble_06": { "file": "edmund/ramble_06", "who": "Brother Edmund", "end": 12.15, "subs": [
		[0.00, "I must have the ale, the lantern ale."],
		[2.81, "It grows still when I drink it, you see, almost as though it falls asleep."],
		[7.37, "But it always wakes. Oh, merciful God, it always wakes."],
	] },
	"edmund_ramble_07": { "file": "edmund/ramble_07", "who": "Brother Edmund", "end": 11.87, "subs": [
		[0.00, "Brother Edmund is unwell, they said."],
		[2.65, "Brother Edmund requires solitude."],
		[5.65, "Solitude? There are a thousand voices in this bloody cell."],
		[9.67, "Come down here and listen to them yourselves."],
	] },
	"edmund_ramble_08": { "file": "edmund/ramble_08", "who": "Brother Edmund", "end": 12.21, "subs": [
		[0.00, "They even took my lantern ale, the only kindness afforded to me in this miserable place."],
		[6.33, "Said I was indulging the sins of the flesh."],
		[9.19, "If only they knew what dwells within my flesh."],
	] },
	"edmund_ramble_09": { "file": "edmund/ramble_09", "who": "Brother Edmund", "end": 6.77, "subs": [
		[0.00, "A little ale, a little prayer."],
		[2.43, "A little ale, a little prayer."],
		[4.75, "That is how we keep the wickedness away."],
	] },
	"edmund_ramble_10": { "file": "edmund/ramble_10", "who": "Brother Edmund", "end": 9.73, "subs": [
		[0.00, "Brother Thomas never understood."],
		[2.45, "Silly Thomas, always reading, never listening."],
		[5.81, "Can you hear that? No? Of course you cannot."],
		[8.71, "Nobody ever can."],
	] },
	"edmund_ramble_11": { "file": "edmund/ramble_11", "who": "Brother Edmund", "end": 8.33, "subs": [
		[0.00, "Where is the lantern ale? I left it somewhere."],
		[3.35, "Somebody must have taken it."],
		[4.91, "Thieves! Thieves and false prophets, every last one of them."],
	] },
	"edmund_ramble_12": { "file": "edmund/ramble_12", "who": "Brother Edmund", "end": 6.89, "subs": [
		[0.00, "It showed me what I shall become."],
		[2.53, "Oh, such a terrible thing. Such a beautiful, terrible thing."],
	] },
	"edmund_ramble_13": { "file": "edmund/ramble_13", "who": "Brother Edmund", "end": 12.95, "subs": [
		[0.00, "I shall not fit through these bars, you know, not when it is finished with me."],
		[4.31, "The ale! I must have the lantern ale before it happens again."],
		[8.05, "It makes me small, makes me human."],
		[10.71, "I should very much like to remain human."],
	] },
	"edmund_given_stout": { "file": "edmund/given_stout", "who": "Brother Edmund", "end": 7.0, "retake": true, "subs": [
		[0.0, "Oh. Oh, that's... it's quieter."],
		[2.52, "I can think. God bless you, I can think."],
	] },
	"edmund_free": { "file": "edmund/free", "who": "Brother Edmund", "end": 34.9, "retake": true, "subs": [
		[0.0, "Listen, while I've my wits."],
		[2.6, "He burnt the switch on, so it can't be thrown. But my bars feed off the board by the door, with the rest of his works."],
		[9.6, "Follow the copper back from my cage. Throw that one and no other. The others keep his glass and his font."],
		[16.6, "Then the key. It's in his rooms over the church, up the stair in the Lady chapel. His keys to the stair are on his desk, there."],
		[24.6, "He keeps it in his safe. He never wrote the numbers down. He said the lake keeps them for him."],
		[30.4, "And when this door opens, whatever I say after, don't you trust me."],
	] },
	"edmund_wrong": { "file": "edmund/wrong", "who": "Brother Edmund", "end": 4.6, "retake": true, "subs": [
		[0.0, "Not that one! Follow it back from my cage. The copper from my cage."],
	] },
	"edmund_seen": { "file": "edmund/seen", "who": "Brother Edmund", "end": 18.6, "retake": true, "subs": [
		[0.0, "There were others down here. Not men."],
		[3.29, "Tall. Grey. Too many joints in their hands."],
		[6.97, "They looked at me the way a physician does. Kindly, I think."],
		[12.18, "Anselm shouted at them in a tongue I didn't know. Then they stopped coming."],
	] },
	"edmund_power": { "file": "edmund/power", "who": "Brother Edmund", "end": 3.3, "retake": true, "subs": [
		[0.0, "The bars are quiet. Bless you."],
	] },
	"edmund_unlock": { "file": "edmund/unlock", "who": "Brother Edmund", "end": 4.1, "retake": true, "subs": [
		[0.0, "You have it. Open it. Please, open it."],
	] },
	"edmund_out": { "file": "edmund/out", "who": "Brother Edmund", "end": 8.4, "retake": true, "subs": [
		[0.0, "It's open. Air. Real air..."],
		[2.52, "No. The pillars. He left them waiting for me."],
		[6.58, "Run. RUN."],
	] },
	"edmund_turn": { "file": "edmund/turn", "who": "Edmund, the Unfeeling", "end": 4.48, "subs": [
		[0.06, "I CANNOT DIE."],
		[1.9, "HE PROMISED ME."],
	] },
	"edmund_nopain": { "file": "edmund/nopain", "who": "Edmund, the Unfeeling", "end": 2.62, "subs": [
		[0.06, "IT DOES NOT HURT."],
	] },
	"edmund_pain": { "file": "edmund/pain", "who": "Edmund, the Unfeeling", "end": 4.01, "subs": [
		[0.06, "What... what is this?"],
		[2.0, "It HURTS."],
	] },
	"edmund_phase2": { "file": "edmund/phase2", "who": "Edmund, the Unfeeling", "end": 4.12, "subs": [
		[0.06, "I SEE IT NOW."],
		[1.6, "I SEE ALL OF IT."],
	] },
	"edmund_phase3": { "file": "edmund/phase3", "who": "Edmund, the Unfeeling", "end": 4.28, "subs": [
		[0.06, "Let it all come up."],
		[1.58, "LET IT ALL COME UP."],
	] },
	"edmund_death": { "file": "edmund/death", "who": "Brother Edmund", "end": 10.46, "subs": [
		[0.06, "It's quiet."],
		[1.62, "It's so quiet."],
		[3.68, "The grey ones. They were kind to me."],
		[7.36, "Find them."],
		[8.7, "Thank you."],
	] },
	"notes_anselm": { "file": "text/notes_anselm", "who": "Brother Anselm's notes", "end": 29.7, "text_only": true, "subs": [
		[0.0, "Day forty. The Visitors' draught slows it. Withheld, it takes him in hours. I have withheld it."],
		[7.14, "The Visitors want it burned out of the world. Fools. A dead man who obeys wants no wages and no bread."],
		[15.82, "The pillars are ready. If ever he is let out, they wake and give him all of it at once."],
		[24.11, "Let him keep this door for me. The work goes on below."],
	] },
	"notes_study": { "file": "text/notes_study", "who": "Brother Anselm's notes", "end": 22.0, "text_only": true, "subs": [
		[0.0, "The key to the cage is in the safe. Not on me. A man can be made to talk; a lake cannot."],
		[7.4, "I sounded the mere from the boat the summer we raised it, and marked where it lay."],
		[13.6, "Three of the soundings round the place, read as the sun goes. Let them look for the numbers in my books."],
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
