# Hallowmere: story, waking the Reliquary, the machine

Status: draft for review · 2026-11-30

## Scope

This spec covers the new map's story, its first main goal (waking the machine, this map's "turn on the power"), where the machine sits, and how it looks and behaves.

Not covered here, each gets its own spec later:

- full map layout and the medieval building kit
- hunter and zombie reskins
- the endgame (draining the lake)
- secrets beyond the first candidates listed below

The current map stays as the sandbox. The new map is chosen at start (or `?map=hallowmere`).

## Pillars

1. **Medieval valley, alien core.** Timber, thatch, stone and moss everywhere; the alien parts are smooth, seamless and give off cold light. The contrast is the look.
2. **Read the world, not a quest log.** No markers, no objective text. Every step changes the world in a way you can see or hear.
3. **The bow is a key.** Many interactions are shooting things: chains, wedges, skulls, the bell.
4. **Undo the seals.** Everything broken was broken on purpose by the jailers. Each step reverses one of their precautions, so where things are hidden makes sense.

## Story

### What it really is: alien

The "star" is an alien ship that crashed into the lake. Nobody in the valley knew that. They had only words like *star*, *angel* and *miracle* for it, so everything in the world is named that way. The player should still see it is alien from the start: the characters don't understand it, the player does.

| In-world name | What it actually is |
|---|---|
| the star, the Lantern | the crashed ship, lying on the lakebed; its power core still runs and leaks |
| the holy light in the water | alien energy (or an agent) leaking from the core into the lake |
| the shard, the Heart of the Lantern | a device the monks salvaged from the ship: an alien prototype that rebuilds whatever is placed in it. That's why weapons come back changed. |
| the Brothers' coils and copper line | monks copying alien schematics they couldn't read, powering it the only way they could: a water wheel |
| the risen dead | bodies kept moving by the leaked energy, which spreads by bite |

**Making sure the player can tell it's alien:**
- The core, the glyphs and any wreckage are unmistakably non-human: seamless, cold-lit, circuit-like lines, and they float.
- **Murals and stained glass** show the "star" as a disc with a ring of lights coming down over the lake. The monks painted a UFO without knowing it.
- **Salvaged hull plates** turn up around the valley, reused as a barn door, a roof patch or a well cover: smooth, unrusted, faintly glowing at the seams.
- **The scriptorium** holds pages of monks copying alien glyphs as if they were holy script.
- **At night** the outline of the ship shows faintly through the lake's glow.

The endgame (draining the lake) reveals the whole ship.

### Timeline

1. **The fall.** A star falls into the lake at Hallowmere. The water glows faintly at night. The villagers call it the Lantern.
2. **The Order.** The Brothers of the Fallen Light build an abbey on the shore. They raise a shard of the star from the lake, enshrine it in the abbey church, and bottle the lake water as holy water for pilgrims. Copying script found on the wreckage, they build a mill and weir and hand-wind copper coils to "feed" the shard. Weapons laid on the shrine come back changed; the Brothers bless the arms of pilgrims and knights this way.
3. **The turning.** The sick are healed, then the dead stop staying dead. The Brothers call it resurrection, until it spreads by bite.
4. **The seal.** The crown walls off the valley. The surviving Brothers become jailers: they chain the sluice and hide its crank, drive iron wedges into the mill wheel, take the clapper from the great bell and wall it up in the ossuary, chain and spike the shrine, and leave. The abbot's last orders survive in the crown's watch post.
5. **Now.** Centuries later the valley is overgrown and the dead still walk. You are a poacher who came through a gap in the wall.

### Why the dead walk

The Lantern's light gets into anyone who drinks the water. They can't die properly: when they die, the light keeps the body moving, and a bite passes it on. They aren't evil; the light in them is hungry for more light, and the living carry it, so they're drawn to you like moths to a lantern. They are plain risen dead: rot, shuffling, biting. Nothing is built or stitched together.

**Waves:** the Lantern pulses. Each round opens with the lake flaring for a moment and the dead across the valley standing up.

### Who the dead were

Looks only; behaviour stays as it is now.

| Type | Was |
|---|---|
| Walker | peasant or pilgrim |
| Runner | villager, recently turned |
| Hulk | crown knight in plate (why it soaks damage) |
| Monk | robed Brother (look only for now; special type later) |

### Two layers on the walls

- **Older, devotional:** murals of the falling star, pilgrim badges nailed to doors, stained glass of the star over the lake, votive candles.
- **Newer, sealing:** whitewash over the murals, chains on doors, salt lines across thresholds, iron nails through icons, faces scratched out, and the carved warning **LET IT SLEEP**.

A player who looks closely can read the whole history from the walls.

## The valley (zone level)

```
                         ~ ~ ~  THE LAKE  ~ ~ ~        (glows; always visible; endgame)
                 PILGRIMS' LANDING ──[gate]── THE ABBEY
                                                 │  church (Reliquary), bell tower,
                                              [gate]  cloister, scriptorium, ossuary, graveyard
                                                 │
     THE MILL & WEIR ──[gate]── HALLOWMERE VILLAGE
     river, sluice,                    │  cottages, well, tavern, smithy,
     wheel, coil house              [gate]  crossroads gibbet
                                       │
                                  THE BREACH  (start)
                                  gap in the crown's wall, watch post, poacher's camp
```

- **The Breach (start):** a fallen section of the crown's wall, a ruined watch post with the abbot's last orders, the poacher's camp. Fletcher's bench.
- **Hallowmere Village:** cottages, well, tavern, smithy (fletcher's bench), and the crossroads with an iron gibbet cage hanging over it.
- **The Mill & Weir:** the river coming down from the hills, the weir and its sluice gate, the water mill, and the Brothers' coil house full of copper coils.
- **The Abbey:** the church with the Reliquary at the high altar, the bell tower, cloister, scriptorium, ossuary under the church, graveyard.
- **Pilgrims' Landing:** jetty, pilgrim hostel, the bottling house where the holy water was made. Fletcher's bench.
- **The Lake:** not walkable until the endgame.

Gates are bought with coins, as now (rotten palisade, overgrown bridge, chained abbey gate, collapsed cloister passage).

### Interiors

The big buildings are whole zones of their own, bought through paid doors like any gate, not houses
dropped into an outdoor zone. Smaller buildings (cottages, the tavern, the smithy, the hostel, the coil
house) stay as walk-in buildings inside their outdoor zone.

- **The Mill** (750, from the Mill & Weir yard): gear pit, wallower, millstones, grain sacks and bins
  packed round the machinery. Small and crowded.
- **The Church** (1000, west doors from the abbey grounds): bell tower in the north-west corner, side
  chapels (scriptorium, a tomb chapel, a collapsed one), a nave of piers and broken pews with a fallen
  pillar across it, a south aisle half buried in rubble, the rood screen with one narrow arch and a
  priest's door, and the chancel with the Reliquary. The roof over the chancel has fallen in, so the
  Reliquary's corner shows from outside.
- **The Crypt** (1000 from the church's east end down the crypt stair, or 1250 through the charnel door
  in the graveyard): a maze of burial passages, sarcophagi and skull niches; the ossuary behind the
  roots; the bone wall and the clapper beyond it.

Interiors are meant to be cramped and awkward: dog-leg passages, piers, blocked aisles, dead ends.
Never unplayable (every doorway at least 1 m, nothing walled off by accident), never a breeze.
Doors can be bought from either side; whatever is behind them opens. Zombies come out of the walls
indoors instead of the tree line.

**Seeing inside.** A roofed interior hides what's in it. The roof lifts and the walls slice down to
waist height (a floor-plan view) while you're inside, or when you're close to an open doorway and
looking through it (line of sight from the hunter toward the crosshair, up to 9 m, stopped by walls
and closed doors). The crosshair's see-through cut-out never applies to roofs or interior walls, so
it can't be used to look into rooms you haven't opened.

**The Brothers' line:** a copper strap on oak posts runs from the coil house through the village orchard to the church. It is dark until the mill runs, then crackles along its whole length, so the player can follow it to the church without any marker.

## Waking the Reliquary (the "power")

Three seals to undo, then one moment to wake it. The seals can be done in any order. Expected first completion: about rounds 5–8 for a new player, rounds 2–3 for someone who knows the route.

### Seal 1: the sluice (Mill & Weir)

- **State:** the sluice gate is shut and chained, and its crank socket is empty. The river trickles; the wheel is dry.
- **The crank:** inside the iron gibbet cage hanging over the village crossroads, with a skeleton. It glints now and then.
- **Getting it:** shoot the cage's chain (one arrow). The cage drops and bursts open; pick up the crank with E. It's small: it goes on your belt, with no carrying penalty.
- **Fitting it:** E at the sluice socket. Then **hold E for 4 seconds** to crank (taking damage interrupts it; progress is kept). The gate rises, the chains snap, and water roars into the millrace.

### Seal 2: the wheel (Mill)

- **State:** three iron wedges are driven into the mill's gearing. With water flowing, the wheel strains and groans but doesn't turn.
- **Two wedges inside the mill:** hold E for 2 seconds at each to hammer it out.
- **One wedge high on the outside axle:** out of reach; only an arrow can knock it out (small target, needs an aimed shot).
- **Result, once the sluice is open and all three wedges are out:** the wheel turns, gears grind, the coils in the coil house spin up and arc, and the Brothers' line crackles to life all the way to the church. The church candles flicker blue.

### Seal 3: the bell (Abbey)

- **State:** the great bell hangs without its clapper. Pulling the rope gives a dull knock, a hint that something is missing.
- **Getting in needs the machete:** the ossuary doorway is choked with centuries of roots. Arrows thunk into them and do nothing; three machete hits clear the way. The machete turns up in a random spot around the valley, as on the sandbox map.
- **The clapper:** walled up in a wall of skulls in the ossuary under the church. One skull has a star carved into its forehead. Shoot or hit it and the bone wall collapses, revealing the clapper.
- **Carrying it:** two-handed. While carrying, the bow is holstered, walk speed ×0.6, no sprint, no attacks. E drops it where you stand; E picks it up again. The trip from the ossuary up the bell tower is the dangerous part.
- **Hanging it:** E at the bell frame.

### The waking

- **Trigger:** ring the bell, either with E on the rope or by shooting the bell from anywhere it's visible.
- **Rung before the mill runs:** one deep toll, the shrine's seams flicker for a second, then go dark. This is the hint that power is missing.
- **Rung with all three seals undone:**
  - The toll runs down the Brothers' line and the lake flares.
  - In the church the iron spikes shoot out of the core, the chains go slack and fall, the core lifts and starts to turn, and light pours out of the church windows (visible across the map).
  - **Surge:** a horde equal to the current round's size spawns at once, on top of whatever is alive. The reward has a price.
  - From then on, the Reliquary can be used.

### Feedback without hand-holding

- **No objective text and no markers.** Prompts appear only when standing at something you can use ("E crank", "E hang clapper").
- **Map-wide sounds** for each seal: water roaring, the wheel groaning to life, the bell tolling.
- **One optional hint document,** *The Abbot's Last Orders*, pinned up in the crown's watch post at the Breach (start zone, easy to miss):
  1. "Chain the sluice. Hang its crank where the crows can watch."
  2. "Drive iron into the wheel, and one spike above where no hand can reach."
  3. "Take the tongue from the bell and wall it up with the bones. Mark the brother who keeps it."
  4. "Let it sleep."

## The Reliquary (the machine)

**Name:** shown in the UI as **THE RELIQUARY**. The Brothers called the shard itself the Heart of the Lantern.

**Where:** the high altar at the east end of the abbey church, behind the rood screen. The chancel roof has fallen in, so once the abbey gate is bought its corner of the church shows from the grounds and players see the goal before they know how to wake it.

### Look: dormant

- **The alien core:** a tall seamless lozenge (about 1.6 m), dark like wet slate, with hairline seams and no visible joins. Nothing else in the valley looks like it.
- **The Brothers' cradle:** an oak frame with iron bands; brass rings stamped with copied star-script; hand-wound copper coils at the base; the copper strap of the Brothers' line coming up through the floor; a bronze alms box with a coin slot; a lectern with a chained book.
- **The jailers' seal:** iron spikes driven into the seams, chains from the cradle to rings in the floor, wax seals with ribbons, a salt circle on the floor, and LET IT SLEEP carved into the altar.
- **Candles:** dozens, burnt down, unlit.

### Look: awake

The spikes are gone and the chains hang slack. The seams glow a cold white-teal. The core floats about 10 cm up and turns slowly. The star-script on the brass rings lights up. The candles relight by themselves with pale blue flames, and there is a low, choir-like hum.

### Use

This replaces the Odditron's flow with the same rules: costs 2500 / 4000 / 6000, 3 uses per bow, each use ×2 damage and quiver, the hunter locked in place throughout, the same six effects.

1. **Offering:** E at the alms box; the coins clink in.
2. **Laying down the bow:** the hunter steps to the altar and lays the bow on it.
3. **Visions (replaces the reels):** glyphs flicker across the core's surface and settle into two sigils. The two UI cards show the two **boons**. Choose with 1 or 2, or by clicking.
4. **Infusion:** the core's seams open like petals and the bow rises into the light. The bell tolls by itself, the candles gutter, the coils arc, a pulse ring rolls across the floor, and the screen shakes.
5. **Return:** the core closes and the bow settles back onto the altar, glowing. E to take it. It gets a new name.

### UI and naming

- The panel is restyled from teal sci-fi to parchment and iron with a cold glow. "Perks" become **boons**.
- Boon names stay as they are (Splintershot, Lance, Powder Keg, Livewire, Ember, Rime).
- The weapon-name generator gets medieval word pools on this map, for example "Saint Ysolde's Mercy", "The Drowned Choir", "Brother Aldous's Regret".

## Other pieces this map needs (separate specs)

- **Fletcher's benches:** the tool bench reskinned, with the same upgrade lines.
- **Hunter reskin:** a hooded poacher.
- **Zombie looks:** peasant, villager, knight, monk.
- **Map layout and building kit:** cottage, mill, church, tower, wall, palisade.
- **Endgame:** draining the lake.
- **First secret candidates:**
  - a stained-glass window you can shoot out to light a hidden mural
  - a drowned pilgrims' bell in the shallows
  - a confession in the scriptorium that points to a hidden boon
  - the sealed tomb of the first abbot

## How it maps onto the existing code (sketch)

- **`machine.js`:** the Odditron becomes `Reliquary`. Reuse the roll / choose / process / ready / lock flow; add `dormant` and `waking` states; new model; restyled UI.
- **New `quest.js`:** seal flags (`sluice`, `wheel`, `clapper`, `awake`), the world changes each seal triggers, and the map-wide sound cues.
- **Shootable interactables:** a registry of targets (gibbet chain, high wedge, star skull, bell). On a hit, the arrow code (which already raycasts world colliders) calls back into the quest.
- **Carryables:** `player.carry` holds the item in the hands, slows the walk to ×0.6, holsters the bow, blocks sprinting and attacking; E drops it.
- **Hold-E actions:** a progress ring on the prompt, interrupted (not reset) by damage.
- **Waves:** `wave.surge()` for the waking horde.
- **Debug panel:** a Quest section to toggle each seal, wake the Reliquary instantly, and reset.
- **Map selection:** sandbox (the current map) or Hallowmere.

## Testing

Headless (puppeteer) checks:

- each seal on its own and in every order
- bell rung before the mill runs: no waking
- full chain: the Reliquary wakes, the surge spawns, the machine is usable
- clapper carry, drop and pick up; carry restrictions
- hold-E interrupted by damage keeps its progress
- debug quest toggles
