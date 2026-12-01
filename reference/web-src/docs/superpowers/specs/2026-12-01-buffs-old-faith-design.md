# Buffs and the Old Faith: design

**Status:** approved in conversation on 2026-12-01. Branch `buffs`, started from `hallowmere`.

## What this adds

1. **Personal buffs.** Four buffs for the hunter (not the bow), bought one each from spots spread over the map. They sit alongside the bench (bow stats) and the Odditron/Reliquary (arrow effects).
2. **Hallowmere: the Old Faith.** The buff spots are four old shrines that stay dead until the player finds a piece of fallen star-glass and places it at a standing stone by the lake. This is also the player's first contact with the voice that guides the map.
3. **The voice.** A small, reusable telepathy display (glyph-covered text, a whisper, a tinted screen edge). This work uses only its first few lines; the long easter egg builds on it later.

The sandbox gets the buffs as plain tonic cabinets that work from the start, with no quest.

## Out of scope (later)

- The long easter egg: further glimpses of her, the vision of the fall, decoding the rest of her lines, opening her tomb, rebuilding the UFO and raising it from the lake, the final reward.
- More buffs (Powder-proof, Butcher's Arm, Nightsight, Oilskin). The cap of 4 held buffs only matters once there are more than 4.
- Weather, day/night, and the craftable belt lantern (the next project).

## Global constraints

- Original names only; nothing borrowed from other games' perks or machines.
- Generic zombies; no real-world extremist imagery.
- No hand-holding on Hallowmere: clues come from the world (glow, colour, shape). Prompts appear only once the player is holding the right thing.
- Both maps keep running at 60 fps in the headless soak; no page errors.

## The buffs

| Buff | Effect | Cost |
|---|---|---|
| **Long Stride** | Stamina lasts twice as long (drain ×0.5), refills 1.5× faster, sprint speed 5.6 → 6.4 | 1500 |
| **Gleaner** | Recoverable arrows lying within 8 m fly back to the quiver on their own; arrows stuck in a zombie return to the quiver when it dies | 2000 |
| **Bearhide** | Max health 100 → 200; buying it adds 100 health | 2500 |
| **Second Wind** | A killing blow knocks you down instead (see below) | 1500, then 3000, then 4500 |

Rules:

- Each spot sells one buff. You can't buy a buff you already hold.
- Buffs last until death, except as Second Wind takes them.
- Buying: E at the spot, pay, and the hunter is locked in place for 1.2 s. On the sandbox they drink a tonic bottle; on Hallowmere they kneel. A hit during the gesture doesn't cancel the purchase.
- Losing Bearhide: max health returns to 100, and current health is clamped to 100.

### Second Wind

- When a hit would kill you and you hold Second Wind, you are knocked down instead of dying: health 1, collapsed pose, nothing can hurt you for 2 s, and you can't move or attack.
- At the end, a shockwave throws back every zombie within 5 m (no damage), and you stand up with half your max health.
- Second Wind is used up. Of your other buffs, one picked at random stays and the rest are lost.
- It can be bought again. The price goes 1500, then 3000, then 4500. After three saves the spot refuses you ("she will not answer again" on Hallowmere, "the bottle is empty" on the sandbox).

### HUD

- A row of small buff icons under the health bar, one per held buff, each in its buff's colour.
- A flash and popup when a buff is gained or lost.
- A small shard icon next to the row while the player carries the star-glass shard (Hallowmere).

## The spots

| Buff | Sandbox (tonic cabinets) | Hallowmere (shrines of the Mended) |
|---|---|---|
| Long Stride | the sawmill | the village: *the lame shepherd who ran* |
| Gleaner | the graveyard | the mill and weir: *the widow whose lost things came back* |
| Bearhide | the chapel ruins | the abbey grounds: *the woodcutter whose scars healed hard as bark* |
| Second Wind | the chapel ruins | the crypt: *the drowned girl who breathed again* |

None are in a starting area. Exact positions are picked in the build and checked as clear and reachable.

**Sandbox look:** a small wooden cabinet of patent-medicine bottles, its glass glowing in the buff's colour, with a painted name plate.

**Hallowmere look:**
- **Dormant:** a stone niche with a plain saint carving. Prompt: "THE OLD ONES DO NOT FAVOUR YOU".
- **Awake:** the saint carving cracks and falls away, the older carving of one of the Mended shows underneath, and a cold-teal candle lights. Prompt: `<kbd>E</kbd> THE LAME SHEPHERD · Long Stride: sprint longer and faster · 1500`.
- **Owned:** "LONG STRIDE · yours".

## Hallowmere story (as it stands)

- **The ship:** a UFO crashed into the lake long ago and lies on the lakebed. Its broken core leaks the light that raises the dead. The Reliquary's Heart is a part the monks took from it.
- **She:** the ship's owner, a living being separate from the ship. The jailers sealed her in a tomb deep in the crypt, and she speaks by telepathy. The villagers worshipped her as the Lady Under the Mere and heard her as a goddess. Over the long quest it becomes clear she is a stranded traveller who wants her ship back.
- **The Mended:** four villagers her light healed in the early years, worshipped as folk saints. The monks later carved their own saints over the shrines.
- **The rule:** her gifts change your body, and the Reliquary changes your bow.

## Waking the shrines (Hallowmere)

1. **The shard.**
   - A piece of fallen star-glass is stuck high in the branches of a dead oak near the village square. It glows the same cold teal as the Reliquary seams and can be seen from across the village.
   - Shooting it (a high target, like the gibbet chain) knocks it down. Only once it's on the ground does "take it" appear.
   - It goes in the pocket: no carrying slowdown, and the HUD shard icon shows.
2. **The stone.**
   - At Pilgrims' Landing, a standing stone at the waterline has a hollow worn into it that glows the same teal.
   - With no shard there is no prompt. With the shard: "place the shard".
3. **First contact.**
   - The lake flares and the dead within 15 m kneel for 3 s (they don't move or attack).
   - Her first lines play through the voice display at about 45% clarity.
   - The four shrines crack open one after another. Popup: THE MENDED WAKE.
4. **Afterwards:** when the Reliquary wakes she says one more line, at about 60% clarity. Not if the shrines are still asleep, since she hasn't spoken to the player yet.

Her lines (glyphs replace part of each word at the given clarity):

- "…you bring back what fell…"
- "four I mended sleep under borrowed faces"
- "let them know you, child of the shore"
- On the Reliquary waking: "they pinned the heart of my vessel… it beats again"

**Scenery only:** in the crypt, a sealed vault with an iron door, wrapped in chains, spikes in the seams, LET IT SLEEP carved over it. Nothing interacts with it yet.

## The voice display

- A centred overlay near the top of the screen: serif, pale teal-white, letter-spaced.
- **Clarity:** a value from 0 to 1. Each letter is drawn as a geometric glyph with probability `1 − clarity`. The choice is seeded per letter, so the same letters stay hidden, and hidden letters flicker between glyphs.
- While she speaks: a teal vignette at the screen edges and a low whisper and choir sound.
- Lines queue one after another, about 3.5 s each, and fade out.
- API: `voice.say(lines, { clarity })`. Later quests call it with higher clarity.

## How it's built

- **`src/buffs.js`:**
  - `BUFFS` definitions (id, name, colour, cost function, description).
  - `Buffs` class on the game: `has(id)`, `grant(id)`, `take(id)`, `list`, `windUses`; applies player modifiers.
  - `secondWind()` runs the knockdown and getting up.
  - `buffSpot(map, def)` builds the spot model (cabinet or shrine) and registers an interact spot.
- **Player modifiers:** the player reads `mods` (`maxHp`, `drain`, `regen`, `sprint`) instead of fixed constants. Buffs set them.
- **Second Wind hook:** `game.hurtPlayer` checks `buffs.downed` (ignores damage) and, on a lethal hit, `buffs.has('wind')` (knockdown instead of death).
- **Gleaner hook:**
  - `arrows.update` pulls nearby recoverable stuck arrows to the hunter when Gleaner is held.
  - When a zombie dies, arrows stuck in it return to the quiver.
- **Gesture:** a short `player.gesture = { kind: 'drink' | 'kneel', t }` locks movement and attacks and poses the hunter.
- **Map data:**
  - `def.buffSpots: [{ id, x, z, rot, zone, mended? }]` for each map.
  - `def.shrinesAsleep: true` on Hallowmere makes spots dormant until `game.wakeShrines()`.
- **`src/voice.js`:** the voice display (DOM + CSS + sound).
- **Hallowmere:** the dead oak and shard (shootable, then a pick-up spot), the landing stone (a spot that shows only with the shard), the wake sequence, the crypt vault, and one line in the Reliquary wake.
- **Debug panel:**
  - **BUFFS (both maps):** one toggle per buff, and a Second Wind uses reset.
  - **QUEST (Hallowmere):** "Give shard" and "Wake shrines".

## Testing (headless browser runs)

- Each buff's effect: max health and the +100 on Bearhide; stamina drain, refill and sprint speed with Long Stride; Gleaner pulling arrows from 8 m, and arrows coming back when a zombie dies.
- Buying: the price is taken; you can't buy twice; you can't buy without enough points; the gesture locks you for about 1.2 s.
- Second Wind: a lethal hit gives a knockdown; 2 s untouchable; zombies pushed back; half health; exactly one other buff kept when you had two or more; price climbs; refused after 3 saves.
- Hallowmere:
  - Shrines refuse you before the shard is placed.
  - Shoot the shard, take it, place it; the shrines wake and the voice plays.
  - The stone shows no prompt without the shard.
  - The Reliquary line plays only after first contact.
- Sandbox: the cabinets work from the start.
- Debug buttons work.
- Soak both maps for 60 s: 60 fps, no errors. The existing quest, relic and debug tests still pass. Vite build passes.
