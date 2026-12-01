# Hallowmere map rework: the main loop — design

**Status:** approved by the user on 2026-12-01. The questions at the end were taken at the
recommended answers. The build plan is `docs/superpowers/plans/2026-12-01-map-1-hallowmere-greybox.md`.

**Drawings:** `hallowmere-map/` (map and plans as SVG, the tile grid as text). They're generated
by `tools/map_sketch/hallowmere_sketch.py`, which holds the layout data; edit that and rerun it.

![Hallowmere main loop](hallowmere-map/map.svg)

## The brief (user, 2026-12-01)

- Areas: a starting camp, a graveyard, a chapel (indoors), the lake, the mill interior (indoors).
  **7–8 areas on the main circle.** Up/down areas, passageways, shortcuts and dead ends come later.
- **Buildings are large, with doors inside them.** They work like outdoor areas: passages between
  other areas, styled as buildings. No tiny one-door buildings.
- Example: the graveyard has a big iron fence that shows the yard beyond; the only way through in
  that direction is the chapel door.
- Boundaries between areas get creative, not always trees or stone walls.
- From earlier: one big loop once the gates are open; a roomier church and crypt (room shapes,
  not corridors, made them cramped); gates that cost points stay; the web landmarks are a starting
  point, not fixed; the story ends in the crypt tomb and the thing in the lake.

## The loop

Eight areas in a ring around the **Drowned Bog**, which nobody can walk on. Three of the eight
are buildings you walk through. Every border on the ring is a paid gate. The camp has two gates,
so the player picks a direction, and the ring closes at the chapel, the point farthest from the
camp.

| # | Area | Kind | Size (m) | Role |
|---|---|---|---|---|
| 1 | Poacher's Camp | outdoor, start | 40 × 24 | First waves with both gates shut; the choice of direction |
| 2 | Village Square | outdoor | 52 × 28 | The crossroads: gibbet, well, stalls; open ground to kite in |
| 3 | The Drowned Lantern (inn) | building, 3 rooms | 28 × 20 | Village to graveyard, with a loop through its rooms |
| 4 | Graveyard | outdoor | 40 × 36 | Lanes between graves; iron railings onto the shore and bog |
| 5 | The Chapel | building, 8 rooms | 32 × 24 | Graveyard to shore; the ring's far point; Reliquary, crypt stair |
| 6 | Lake Shore | outdoor | 68 × 24 | Long open beach facing the glow in the lake |
| 7 | Weir Mill | building, 4 rooms | 24 × 20 | Shore to orchard over the race; the only crossing is inside |
| 8 | The Orchard | outdoor | 36 × 56 | Rows of trees as lanes; back to the camp |

In ring order: Camp, Village, Inn, Graveyard, Chapel, Shore, Mill, Orchard, Camp.

### Gates

Bought from either side, as in the web game. Costs rise with the distance from the camp in both
directions. The eight total 9,000 points; today's eight total 8,250.

| # | Gate | Between | Looks like | Cost |
|---|---|---|---|---|
| 1 | The Barricade | Camp, Village | carts and hay across the lane | 750 |
| 2 | Bramble Gap | Camp, Orchard | bramble | 750 |
| 3 | Inn Doors | Village, Inn | double doors | 1000 |
| 4 | Mill Door | Orchard, Mill | door | 1000 |
| 5 | Wake Door | Inn, Graveyard | door | 1250 |
| 6 | Loading Doors | Mill, Shore | double doors | 1250 |
| 7 | South Porch | Graveyard, Chapel | church doors | 1500 |
| 8 | West Doors | Shore, Chapel | church doors | 1500 |

## The areas

**Poacher's Camp** (start). The poacher came in through a break in the crown's wall. There's a
campfire, a lean-to and the workbench spot for when the bench gets ported. The watch post is a
roofless ruin with knee-high walls, so it's cover, not a building. Boundaries: the crown's wall
(south, broken and low), the barricade (north), the bramble hedge (west), forest (east).

**Village Square.** The crossroads keeps the gibbet (with the crank in the cage) and the well
(with the hull-plate lid). Market stalls give low cover.
- The west edge is a terrace of four cottages with their backs to the orchard. They are the wall.
- The smithy is an open-fronted forge shed in the south-east corner, a dead end.
- The north edge is a flood bank above the bog: you can see across it but not cross.
- The inn stands on the square's east side. Its front door is round the corner, on the south wall,
  off a small inn yard, so the door faces the camera.

**The Drowned Lantern** (inn). Reworked after the first playtest: the user found the five-room
version too tight. It is now bigger (28 × 20 m) and simpler (3 rooms).
- The front doors open from the inn yard into the taproom: one big hall with the bar as an island.
- Behind it are the wake room, where the village laid out its dead before burial (zombies can rise
  from the biers), and the kitchen. A 3 m arch leads into each from the taproom, and a door joins
  them, which keeps a loop to kite round. The Wake Door leads from the wake room into the graveyard.
- The stair up and the cellar hatch, both in the kitchen, wait for later.

![The Drowned Lantern](hallowmere-map/inn.svg)

**Graveyard.** Rows of graves leave lanes between them, with yews and open graves where the dead
rise.
- **The west side is tall iron railings.** Through them you see the shore and the bog, but you
  can't pass; the only way on is through the chapel.
- The south side is the vault row, family mausoleums shoulder to shoulder against the village.
- Forest on the east. The charnel house there is a dead end for later.

**The Chapel.**
- **Doors:** the narthex at the west end has the West Doors to the shore; the South Porch from
  the graveyard opens into the south aisle.
- **Nave:** pews in two blocks with a 3 m centre aisle. The side aisles sit behind column arcades
  you can see and shoot through.
- **East end:** a rood screen with a central opening leads into the chancel, where the altar is
  the Reliquary's spot. The vestry is a second way between the south aisle and the chancel, so
  the east end is a loop.
- **For later:** the tower base (north-west) has the bell rope, and the climb comes later. The
  lady chapel has the crypt stair, which leads down to the tomb where the story ends.
- The north windows look over the lake at the thing in it.

All rooms are big rectangles, the opposite of the old 4 m cell maze.

![The Chapel](hallowmere-map/chapel.svg)

**Lake Shore.** A long shingle beach. The jetty runs out toward the glow (a dead end). There are
upturned boats for cover, net racks you can see through, and the hostel ruin at the west end.
Boundaries: the lake (north), the chapel and the railings (east), the bog's reeds (south), the
race and the river (south-west and west).

**Weir Mill.** It's built over the race, which runs through the middle of the building, so the
only ways across are inside it.
- **Crossings:** the gantry beside the wheel (2.5 m wide, the main one) and the narrow sluice walk
  on the east side (2 m).
- **Doors:** the Loading Doors open from the shore onto the grinding floor, where the millstones
  are. The Mill Door leads from the sack store out to the orchard.
- **Routes:** grinding floor, wheel room, gantry, sack store; or grinding floor, sluice walk,
  office, sack store. Together they make a loop around the water.
- The loft ladder comes later.

![Weir Mill](hallowmere-map/mill.svg)

**The Orchard.** Rows of apple trees make lanes, with beehives and a cider press shed.
Boundaries: the race and the weir along the north, the river on the west, the cottage backs on
the east, the bramble hedge on the south (toward the camp).

**The Drowned Bog** (centre, about 32 × 32 m, not walkable). It has reeds, dead trees and a
drowned cottage roof. Every area on the ring except the camp looks onto it, so you see what's
coming across it. Zombies can rise out of its edges. Later a boardwalk crosses it as a shortcut.

## Boundaries

| Kind | Where | Walk | See | Arrows |
|---|---|---|---|---|
| Iron railings | graveyard, west | no | yes | yes |
| Lake, river, race | north, west, through the mill | no | yes | yes (lost) |
| Bog, flood bank, reeds | centre | no | yes | yes (lost) |
| Barricade (carts, hay) | camp / village | no | yes, it's low | yes |
| Bramble hedge | camp / orchard | no | yes, it's low | caught |
| Vault row (mausoleums) | graveyard / village | no | no | no |
| Cottage terrace | village / orchard | no | no | no |
| Crown's wall, broken | camp, south | no | yes | yes |
| Forest | the east edge | no | between trunks | trunks catch them |

Seeing and shooting through railings, water and the bog is deliberate. You can thin a horde across
a border it has to walk around.

**Camera side.** The camera looks north-west, so each area's south and east edges stand between
the camera and the hunter. Tall boundaries go on north and west sides: the lake, the chapel tower,
the mill wheel, the railings. South and east edges must be one of these:
- low, like the crown's wall and the barricade;
- trees, which already fade;
- buildings, which already lower;
- the vault row, which must be an occluder or stay under about 1.8 m.

**Doors you can find** (from the first playtest). A door on a north or west wall can't be seen from
outside: the building is in the way.
- When a building drops, all its walls go down together to a black, ankle-high strip (0.35 m). It's
  all or nothing: a cut that followed the hunter slid along the walls and was distracting.
- Every doorway keeps a frame (posts and a lintel) standing at full height, and outside doors get a
  threshold.
- A building also drops while the hunter is close behind it (about 8 m), not only once it hides
  him, so the doors on its far side show.
- Front doors go on the walls the camera sees where the layout allows, like the inn's and the
  mill's Loading Doors (on its east wall, off the strip of shore beside it).

## Later (hooks placed now, built in later stages)

- **Up:**
  - the chapel bell tower;
  - the inn upstairs;
  - the mill loft, a second way over the race.
- **Down:**
  - the crypt, from the lady chapel (the story's end);
  - the inn cellar. A smugglers' tunnel from the cellar to the crypt is a natural shortcut.
- **Shortcuts:**
  - the bog boardwalk, village to shore;
  - the tunnel.
- **Dead ends:**
  - the jetty;
  - the charnel house;
  - the smithy;
  - the hostel ruin.
- **Spots for other stages:**
  - the Reliquary at the chapel altar;
  - the workbench at the camp;
  - one buff shrine in each of orchard, village, graveyard and shore.

Up and down need engine work first. The world is one floor today: WorldGrid, the nav flow field,
Occlusion and the dark map are all flat. Floors above and below get their own stage.

## Engine work, in order

1. **Greybox.**
   - The tile grid in GDScript: areas, water, bog, forest and the outer edge, with ground colour,
     colliders, nav and spawn points.
   - The three buildings as bare walls and rooms.
   - The gates as plain blocks that open for points.
   - Playtest the loop before any art goes in.
2. **Building kit.** Port `Building` from `reference/web-src/src/buildings.js`: walls with door
   and window openings, rooms, posts and roofs. It produces meshes, colliders and one occluder per
   building with several rooms, which Occlusion already supports.
3. **Gates.**
   - Port the web gates: buy from either side, rebuild nav, opening animation, cost labels.
   - Styles: barricade, bramble, doors.
4. **New boundaries:** iron railings, vault row, cottage terrace, flood bank and reeds, the bog.
5. **Dressing**, area by area, from `props.js`, `hm-kit.js` and the pieces already in the slice:
   gibbet, well, campfire, jetty.
6. **Swap the map:** this replaces the exported slice (`assets/slice/`) as the game's map.

**Scale:** 128 × 128 m, like today's web map and about 3 times the slice.
- Nav: about 16,000 cells.
- Dark map: 512 × 512.
- Occlusion: about 20 rooms.
- Draw calls: meshes are built per area and per building, so the camera's view culls them.

## Layout grid

4 m tiles, row 0 north. Key:
- `~` lake, `=` river and race, `,` bog, `#` forest;
- areas: `S` camp, `V` village, `G` graveyard, `L` shore, `O` orchard;
- buildings: `I` inn, `C` chapel, `M` mill.

```
 0 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 1 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 2 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 3 ==~~~~~~~~~~~~~~~~~CCCCCCCC~~~~~
 4 ==LLLLLLLLLLLLLLLLLCCCCCCCC#####
 5 ==LLLLLLLLLLLLLLLLLCCCCCCCC#####
 6 ==LLLLLLLLLLLLLLLLLCCCCCCCC#####
 7 ==LLLLLLLLLLLLLLLLLCCCCCCCC#####
 8 ==LLLLLLLLLLLLLLLLLCCCCCCCC#####
 9 ==LLLLLLLLLLLLLLLLLGGGGGGGGGG###
10 ==LMMMMMMLL,,,,,,,,GGGGGGGGGG###
11 ==LMMMMMMLL,,,,,,,,GGGGGGGGGG###
12 ===MMMMMM==,,,,,,,,GGGGGGGGGG###
13 ==OMMMMMMOO,,,,,,,,GGGGGGGGGG###
14 ==OMMMMMMOO,,,,,,,,GGGGGGGGGG###
15 ==OOOOOOOOO,,,,,,,,GGGGGGGGGG###
16 ==OOOOOOOOO,,,,,,,,GGGGGGGGGG###
17 ==OOOOOOOOO,,,,,,,,GGGGGGGGGG###
18 ==OOOOOOOOOVVVVVVVVVVVVVIIIIII##
19 ==OOOOOOOOOVVVVVVVVVVVVVIIIIII##
20 ==OOOOOOOOOVVVVVVVVVVVVVIIIIII##
21 ==OOOOOOOOOVVVVVVVVVVVVVIIIIII##
22 ==OOOOOOOOOVVVVVVVVVVVVV########
23 ==OOOOOOOOOVVVVVVVVVVVVV########
24 ==OOOOOOOOOVVVVVVVVVVVVV########
25 ==OOOOOOOOOSSSSSSSSSS###########
26 ==OOOOOOOOOSSSSSSSSSS###########
27 ==#########SSSSSSSSSS###########
28 ==#########SSSSSSSSSS###########
29 ==#########SSSSSSSSSS###########
30 ==#########SSSSSSSSSS###########
31 ==##############################
```

## Questions for the user

1. **The ring.** Your five plus a village square, the inn and the orchard. Are those the right
   three to add?
2. **Shooting across borders.** Railings, water and the bog let arrows through but not feet. Keep
   that?
3. **Gate costs.** 750 to 1500 by distance from the camp, with the ring closing at the chapel. Does
   that feel right?
4. **Greybox first.** Build a walkable blockout to playtest the loop before any art?
5. **Names.** Weir Mill, The Drowned Lantern, Poacher's Camp, the Drowned Bog. Keep them or rename?
