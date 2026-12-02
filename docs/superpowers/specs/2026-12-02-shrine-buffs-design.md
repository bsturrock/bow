# The shrine and the hunter's buffs: design

**Status:** from the user's brief (2026-12-02, with a concept picture: a hooded figure at a stone block
with a great brass wheel in its face). Choices the brief left open are marked *(mine)*, for the user to
change.

## What this adds

1. **The shrine** in the orchard: a dormant open-air shrine with an alien machine in its altar. A quest
   wakes it; then, for points, it gives the hunter a buff, one of two drawn at random.
2. **Buffs:** player buffs (not the bow's: those are the perks, for the Odditron later). Unlimited, no
   duplicates, each dearer than the last.

## The quest

The monk's journal by the shrine gives the three steps:

> The Lord will not bestow His gifts upon those who merely ask. First, His heart must be returned. Then
> His voice must be heard. Finally, the faithful must stand before Him in judgment.

1. **The dormant shrine** (orchard, south-west, backed onto the river, facing east so the camera sees its
   face; in a clearing among the apple trees about 20 m off the path). A stone plinth and altar block, a
   brass wheel in its face with an empty socket at its hub, gears at its corners, three dark symbol plates
   over the wheel, candles (unlit), offerings (apples, bread, a bowl, a chalice, flowers), two candle posts.
   E: a faint mechanical click, nothing else. Beside it a stone lectern with the open journal: E plays the
   user's line of it (a monk's voice, subtitled).
2. **The groundskeeper's shed** *(mine: the graveyard's north-east corner, by the chapel: the monastery's
   grounds)*. Timber, closed, vines over it; its doorway is choked with them (a locked gate: it blocks
   feet and eyes). Three machete blows clear them off its door *(mine)*, which stays shut: then E opens it
   and it drops like the others (user). Inside: tools, firewood, a bench, and the
   power cell, a metal capsule whose light pulses now and then in changing colours. E takes it (a HUD icon
   while carried).
   - **The second journal** (the user's line, 2026-12-02: "in the church somewhere"): on a writing desk in
     the chapel's vestry, why the monks took the heart out: "Brother Edmund received the Lord's strength on
     Tuesday. By Thursday, he could no longer feel pain. On Sunday, we found him tearing at his own flesh,
     convinced that he could not die. I've had the groundskeeper remove the heart. I don't know what to do."
3. **Placing it** (E at the shrine with it): the candles light one after another, the wheel and gears
   start turning, the three symbols light in a random order (left to right) on three big bronze medallions
   in an altarpiece over the altar (user: the first, small plates were hard to see), a low hum starts. Powered,
   still locked.
4. **The bells.** Under each bell the monks carved its symbol:
   - **Sun:** the church bell, rung by its rope in the chapel tower; the sun is carved in the floor under it.
   - **Water:** the lake bell, in a frame at the end of the jetty, its symbol on the stone under it.
   - **Earth:** the graveyard bell, in a frame before the charnel house, likewise.
   Ring them (E) in the shrine's order. A right one: the shrine answers (heard across the map, from its
   direction) and its symbol flares and stays bright. A wrong one: a discordant answer and the sequence
   starts over. Bells rung before the shrine is powered, or after it wakes, just ring.
5. **The third bell:** energy bursts up out of the bell and arcs high across the sky to the shrine; when it
   lands the shrine wakes (heard everywhere: a popup, THE SHRINE AWAKENS).

## Using the shrine

E ("STAND IN JUDGEMENT", the price): the points go, the hunter is held in place facing it; the machine
whirs, the wheel spins up, lightning plays over it; two glyph cards cycle through the buffs' glyphs and
settle, one after the other (about 2 s), on two different buffs he doesn't hold. He picks one (click, 1
or 2); held until he does. Then a column of light and lightning engulfs him, the buff is his (a popup).
The game doesn't pause (like the workbench). With one buff left it offers one; with none it refuses.

**Price** *(mine)*: 1500, then 1000 more each time (2500, 3500, ...).

## The buffs (names and numbers mine)

| Buff | What it does |
|---|---|
| **Hallowed Flesh** | Health 100 → 200 (taking it adds the 100) |
| **Pilgrim's Stride** | Walk 15% faster, sprint 5.6 → 6.4 m/s, stamina lasts twice as long, refills 1.5x faster |
| **The Vigil** | Senses the dead within 8 m wherever he faces (the line of sight's 2 m ring, for zombies) |
| **Second Rising** | A killing blow knocks him down instead: 2 s on the ground, untouchable; then a shockwave throws back and stuns the dead within 5 m and he stands with half his health. Used up (the shrine can give it again) |
| **The Gleaning** | Spent arrows within 8 m fly back to the quiver |
| **Heaven's Wrath** | Struck, a gravity wave bursts out of him (user: "less electricity and more gravity/purple/shockwave"): a purple ring racing over the ground, the ground heaving as it passes, and the dead within 5.5 m thrown up and back, limp ragdolls till they land, then up again, dazed. Then 10 s before it can come again (its HUD glyph fills back up) |
| **Quickened Blood** *(extra)* | Healing starts 1.5 s after a blow (4) at 12 health a second (5) |
| **Blood Tithe** *(extra)* | Each kill gives back 5 health |

The HUD shows the held buffs as a row of glyphs under the stamina bar.

## Sounds

ElevenLabs takes, names approved by the user (assets/audio/CREDITS.md). Each cue keeps a synthesised stand-in
(`Tones`) that plays only if its file is missing.

## Debug panel

BUFFS: a toggle per buff. SHRINE: give the cell, ring the right bell next, wake it.
