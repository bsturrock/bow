class_name Dialogue
extends Node

const DIR := "res://assets/audio/voice/"
const BUS := "Voice"
const DB := 0.0
const END_HOLD := 1.2
const LINES := {
	"hallowmere_intro": { "file": "ranger/hallowmere_intro", "who": "Ranger", "end": 11.6, "subs": [
		[2.04, "Not a soul on the road."],
		[4.34, "No smoke from the chimneys."],
		[6.7, "Even the bloody birds have gone quiet."],
		[9.58, "What in God's name has happened here?"],
	] },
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
	"gaoler_bell": { "file": "ranger/gaoler_bell", "who": "Ranger", "end": 4.19, "subs": [
		[0.02, "Keys?"],
		[1.1, "Oh, bloody hell, someone's still on duty."],
	] },
	"lift_broken": { "file": "ranger/lift_broken", "who": "Ranger", "end": 2.22, "subs": [
		[0, "Bloody winch is missing a whole cog?"],
	] },
	"lift_first_ride": { "file": "ranger/lift_first_ride", "who": "Ranger", "end": 5.42, "subs": [
		[0.05, "Never been particularly fond of going underground."],
		[3.45, "Plenty of time for that when I'm dead."],
	] },
	"under_first": { "file": "ranger/under_first", "who": "Ranger", "end": 3.83, "subs": [
		[0, "Dark as a grave in here."],
		[2.42, "Rather fitting, I suppose."],
	] },
	"under_dark": { "file": "ranger/under_dark", "who": "Ranger", "end": 4.3, "subs": [
		[0.95, "A bit of light would do wonders for my chances of living."],
	] },
	"under_dark_more": { "file": "ranger/under_dark_more", "who": "Ranger", "end": 6.84, "subs": [
		[0.03, "Lovely place, very welcoming."],
		[2.77, "Particularly fond of the absolutely bloody nothing I can see."],
	] },
	"key_unread": { "file": "ranger/key_unread", "who": "Ranger", "end": 4.73, "subs": [
		[0.02, "Key to the floodgate, eh?"],
		[2.25, "Wonder what the ferryman did to end up down here."],
	] },
	"key_read": { "file": "ranger/key_read", "who": "Ranger", "end": 5.48, "subs": [
		[0.05, "Thrown in a dungeon for questioning a relic?"],
		[3.11, "Beginning to think the ferryman had the right of it."],
	] },
	"stone_no_shovel": { "file": "ranger/stone_no_shovel", "who": "Ranger", "end": 5.09, "subs": [
		[0.88, "That's quite stuck."],
		[3.12, "Going to need a tool of some sort."],
	] },
	"try_floodgate": { "file": "ranger/try_floodgate", "who": "Ranger", "end": 5.33, "subs": [
		[0.0, "Chained shut."],
		[1.78, "Somebody went to a deal of trouble to keep this wheel from turning."],
	] },
	"race_dry": { "file": "ranger/race_dry", "who": "Ranger", "end": 6.06, "subs": [
		[0.0, "A lever for the water, and not a drop to send."],
		[3.83, "Shut off somewhere upstream, I'd wager."],
	] },
	"wheel_idle": { "file": "ranger/wheel_idle", "who": "Ranger", "end": 4.52, "subs": [
		[0.0, "All that water, and the wheel sits there like a bishop at harvest."],
	] },
	"door_dead": { "file": "ranger/door_dead", "who": "Ranger", "end": 6.59, "subs": [
		[0.0, "No lock, no bar, no handle."],
		[3.47, "Whatever opens this, it isn't a man's shoulder."],
	] },
	"organ_starved": { "file": "ranger/organ_starved", "who": "Ranger", "end": 6.83, "subs": [
		[0.0, "Catches, then dies."],
		[2.41, "Rather like me on a hill."],
		[4.41, "That pipe runs off toward the mill, mind."],
	] },
	"monk_door": { "file": "ranger/monk_door", "who": "Ranger", "end": 5.01, "subs": [
		[0.0, "Four stone brothers standing guard, and not one of them looking the right way."],
	] },
	"padlock_rusted": { "file": "ranger/padlock_rusted", "who": "Ranger", "end": 5.81, "subs": [
		[0.0, "More rust than lock."],
		[2.05, "No key's ever turning that again."],
		[4.37, "It wants a good hiding."],
	] },
	"bench_idle": { "file": "ranger/bench_idle", "who": "Ranger", "end": 7.27, "subs": [
		[0.0, "Half a lantern's worth of plans, and none of the lantern."],
		[4.09, "Wants a lamp, a glass and something to burn."],
	] },
	"back_door": { "file": "ranger/back_door", "who": "Ranger", "end": 2.97, "subs": [
		[0.0, "Barred from the far side."],
		[2.28, "Naturally."],
	] },
	"shrine_marks": { "file": "ranger/shrine_marks", "who": "Ranger", "end": 8.86, "subs": [
		[0.0, "Three marks, lit one after another."],
		[3.42, "Same three as on the bells about the place."],
		[6.39, "It wants a tune, the greedy thing."],
	] },
	"shrine_wrong": { "file": "ranger/shrine_wrong", "who": "Ranger", "end": 5.44, "subs": [
		[0.0, "It didn't care for that."],
		[2.08, "In its own order, then."],
		[3.84, "Fussy, for a god."],
	] },
	"organ_sour": { "file": "ranger/organ_sour", "who": "Ranger", "end": 6.77, "subs": [
		[0.0, "That's not the tune it's after."],
		[2.18, "Somebody painted the right one into the windows, and I'd best learn to read."],
	] },
	"night_first": { "file": "ranger/night_first", "who": "Ranger", "end": 4.57, "subs": [
		[0.06, "Never liked this place in daylight."],
		[2.6, "Like it considerably less now."],
	] },
	"glowing_first": { "file": "ranger/glowing_first", "who": "Ranger", "end": 2.88, "subs": [
		[0.08, "Well, at least I can bloody see them coming."],
	] },
	"night_first_kill": { "file": "ranger/night_first_kill", "who": "Ranger", "end": 3.04, "subs": [
		[0.31, "You were considerably easier to kill this morning."],
	] },
	"night_survived": { "file": "ranger/night_survived", "who": "Ranger", "end": 3.59, "subs": [
		[0.04, "Another night like that, and I'll be joining the bastards."],
	] },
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
	"journal_organ": { "file": "monk/journal_3", "who": "Organist's notebook", "end": 25.84, "subs": [
		[0.0, "Brother Anselm says the Lord stirs only when the organ sings."],
		[4.75, "So I crank."],
		[6.59, "Forty turns before matins, until the pipes glow."],
		[10.59, "My arms ache."],
		[12.75, "Then the hymn."],
		[14.19, "None I was ever taught:"],
		[16.11, "three notes, the three the painted windows show,"],
		[19.47, "read from the tower to the altar."],
		[21.95, "I asked who wrote it."],
		[23.63, "He said, no one I would care to meet."],
	] },
	"journal_priest": { "file": "priest/journal_1", "who": "Father Aldric's journal", "end": 24.61, "subs": [
		[0.0, "They have locked me below with the bones."],
		[3.0, "I took the handle from the organ before vespers,"],
		[5.88, "and the thing upon the altar sleeps."],
		[8.52, "I threw it in the water, where the wheel drinks, when they came for me."],
		[13.0, "Let them tear the church apart looking."],
		[15.8, "Brother Anselm screams at the bars for it."],
		[18.68, "Let him scream."],
		[20.68, "God forgive me."],
		[22.44, "I helped them carry it up from the lake."],
	] },
	"deed_floodgate": { "file": "text/deed_floodgate", "who": "A deed, on Walter Crane's desk", "end": 14.0, "text_only": true, "subs": [
		[0.0, "Be it known that the weir house and floodgate at Hallowmere"],
		[3.6, "are held of the parish by Walter Crane, ferryman,"],
		[6.8, "he to keep the gate, the boards and the ferry,"],
		[9.6, "and to render one penny at Michaelmas."],
		[12.0, "Witness: Aldric, priest."],
	] },
	"inn_rooms": { "file": "text/inn_rooms", "who": "The room list, behind the bar", "end": 28.6, "text_only": true, "subs": [
		[0.0, "Upstairs, north room: pilgrims. Four to a bed, paid in advance."],
		[4.8, "Next along: the blacksmith, by the month. Not to hammer after dark."],
		[9.8, "South room: the gentleman with the cough. Paid to Friday."],
		[14.2, "Small room: the maids. Knock."],
		[17.2, "Corner room: not to let. Do not ask."],
		[20.6, "The groundskeeper: owes for nine. Let him sleep in his shed."],
		[24.8, "He wears the key to it on his belt."],
	] },
	"note_ferryman": { "file": "text/note_ferryman", "who": "A note, hidden in the straw", "end": 50.6, "text_only": true, "subs": [
		[0.0, "Brother Anselm came again tonight. The gate is to stand open,"],
		[4.4, "day and night, so the wheel turns for his Lord."],
		[7.7, "Thirty years I have kept this water. I know what the lake gives up, and what it keeps."],
		[13.9, "My father kept this water before me. The night the hostel burned, he said, there were two lights on the mere."],
		[22.2, "What they hauled out of it is no relic. It does not pray. It hums."],
		[26.9, "Since the wheel began turning, the eels float belly up and the dog will not cross the yard."],
		[33.4, "Our Lord was laid in a tomb, not dragged up out of the mud."],
		[37.6, "Whatever answers Anselm's prayers, it is not God."],
		[41.1, "Tomorrow I chain the gate and keep the key on me. Let him call it heresy."],
		[46.3, "If it be heresy to fear the Devil, then I am a heretic. W.C."],
	] },
	"register_cells": { "file": "monk/register_1", "who": "Register of the penitents' cells", "end": 20.92, "subs": [
		[0.08, "First cell. Walter Crane, ferryman."],
		[3.54, "Spoke against the relic in the square."],
		[6.1, "Second cell. Father Aldric. Defacing the organ."],
		[10.4, "Third cell. Brother Edmund. For his own protection."],
		[16.18, "Bread and water at prime."],
		[18.5, "Do not open the cells after dark."],
	] },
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
	"edmund_free": { "file": "edmund/free", "who": "Brother Edmund", "end": 29.12, "subs": [
		[0.00, "Ahh. There he is."],
		[3.75, "The man I was. Brief fellow."],
		[7.35, "Anselm turned this lock himself, and took the key up his little stair,"],
		[11.91, "where he keeps all he loves: his sums, his soundings, and nothing that breathes."],
		[18.95, "His own keys lie on that desk. A man never robbed grows careless."],
		[24.44, "And brother, when this door opens, believe nothing I say."],
	] },
	"edmund_bars": { "file": "edmund/bars", "who": "Brother Edmund", "end": 11.68, "subs": [
		[0.00, "Five little lamps upon the rail."],
		[2.87, "Each one eats a man, and then it sleeps."],
		[6.79, "I have counted, brother."],
		[8.63, "I have never once seen all five asleep."],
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
	"notes_anselm_works": { "file": "text/notes_anselm_works", "who": "Brother Anselm's ledger", "end": 44.5, "text_only": true, "subs": [
		[0.0, "I told them the year. They did not believe me. They had lain in the mere sixty years and thought it one night."],
		[8.0, "The Visitors raised these walls in a single night. I watched the copper grow along the stone like ivy, and the lights wake in the glass."],
		[17.0, "They wanted a place to study the sickness, far from the village, and a man of the place to help them. I was glad to be that man."],
		[25.5, "They meant to burn it out of the world. Step by step they showed me how, and every step showed me something better."],
		[33.5, "The brothers fear the place, so I have painted the Word on every wall and nailed Christ to the tallest pillar. Now they call it a chapel."],
		[40.0, "The Visitors are gone. The house they built is mine."],
	] },
	"notes_study": { "file": "text/notes_study", "who": "Brother Anselm's notes", "end": 26.6, "text_only": true, "subs": [
		[0.0, "The key to the cage is in the safe. Not on me. A man can be made to talk; a lake cannot."],
		[7.4, "I was ten when I saw it fall, and was whipped for saying so."],
		[12.0, "I sounded the mere from the boat the summer we raised it, and marked where it lay."],
		[18.2, "Three of the soundings round the place, read as the sun goes. Let them look for the numbers in my books."],
	] },
	"notes_anselm_last": { "file": "text/notes_anselm_last", "who": "A torn page", "end": 17.6, "text_only": true, "subs": [
		[0.0, "A page torn from his notes, under the font:"],
		[4.06, "Their vessel still lies in the lake. While it does, they can undo the work."],
		[10.43, "I go below, to what the old brothers walled up the year it fell. Let them come for me there."],
	] },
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
	"lantern_hook": { "file": "ranger/lantern_hook", "who": "Ranger", "end": 4.84, "subs": [
		[0.0, "An inn called the Drowned Lantern, and all it can show for it is a hook."],
	] },
	"lantern_well_glow": { "file": "ranger/lantern_well_glow", "who": "Ranger", "end": 4.4, "subs": [
		[0.0, "Wells don't glow."],
		[2.13, "I have looked down a great many wells."],
	] },
	"lantern_well_dry": { "file": "ranger/lantern_well_dry", "who": "Ranger", "end": 5.86, "subs": [
		[0.0, "A long way down, and nothing to hold on to."],
		[4.0, "I have had postings like that."],
	] },
	"lantern_board": { "file": "ranger/lantern_board", "who": "Ranger", "end": 10.2, "subs": [
		[0.0, "Thomas Wick, lamplighter."],
		[2.54, "For the burning of the pilgrims' house, and the theft of the alms."],
		[6.7, "Hanged at midsummer."],
		[8.62, "They do love a holiday."],
	] },
	"lantern_rope": { "file": "ranger/lantern_rope", "who": "Ranger", "end": 3.12, "subs": [
		[0.0, "She won't miss it."],
		[1.46, "There's nobody left to row her."],
	] },
	"lantern_found": { "file": "ranger/lantern_found", "who": "Ranger", "end": 5.67, "subs": [
		[0.0, "The lantern's dark, and the puddle's lit."],
		[3.38, "Somebody has that the wrong way round."],
	] },
	"lantern_woken": { "file": "ranger/lantern_woken", "who": "Ranger", "end": 2.21, "subs": [
		[0.0, "That was a wall a moment ago."],
	] },
	"lantern_dry": { "file": "ranger/lantern_dry", "who": "Ranger", "end": 4.29, "subs": [
		[0.0, "Out."],
		[0.95, "The only lamp I ever met that drowns in air."],
	] },
	"lantern_reeve": { "file": "ranger/lantern_reeve", "who": "Ranger", "end": 6.92, "subs": [
		[0.0, "Caught in the act, and by a lamp."],
		[3.17, "I know that look."],
		[4.84, "Usually I'm the one holding the lamp."],
	] },
	"lantern_chest": { "file": "ranger/lantern_chest", "who": "Ranger", "end": 5.65, "subs": [
		[0.0, "Scallop shells."],
		[1.65, "Pilgrims' silver."],
		[3.41, "I knew it was too heavy to be honest."],
	] },
	"lantern_chain": { "file": "ranger/lantern_chain", "who": "Ranger", "end": 4.73, "subs": [
		[0.0, "A chain of office."],
		[1.93, "Of course."],
		[3.13, "It is always one of ours."],
	] },
	"lantern_attic": { "file": "ranger/lantern_attic", "who": "Ranger", "end": 9.34, "subs": [
		[0.0, "Dead drunk and locked in, the very hour they swore he was at the fire."],
		[5.65, "I have hanged men on less."],
		[7.81, "I hope they were guiltier."],
	] },
	"lantern_maypole": { "file": "ranger/lantern_maypole", "who": "Ranger", "end": 4.09, "subs": [
		[0.0, "It was a maypole."],
		[1.65, "They kept the post and changed the use."],
	] },
	"lantern_day": { "file": "ranger/lantern_day", "who": "Ranger", "end": 4.85, "subs": [
		[0.0, "A lamplighter works at night."],
		[2.53, "So, it seems, does his lamp."],
	] },
	"lantern_gutter": { "file": "ranger/lantern_gutter", "who": "Ranger", "end": 4.35, "subs": [
		[0.0, "It gutters."],
		[1.6, "Something in this village is still owed."],
	] },
	"lantern_hung": { "file": "ranger/lantern_hung", "who": "Ranger", "end": 4.9, "subs": [
		[0.0, "The court of Hallowmere finds for the lamplighter."],
		[3.35, "It regrets the delay."],
	] },
	"lantern_morning": { "file": "ranger/lantern_morning", "who": "Ranger", "end": 4.97, "subs": [
		[0.0, "Twenty years in the king's service."],
		[2.74, "First verdict I ever enjoyed."],
	] },
}

var player: AudioStreamPlayer
var streams := {}
var line := ""
var sub := ""
var who := ""
var heard := {}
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
