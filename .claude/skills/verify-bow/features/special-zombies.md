# Special zombies

A special zombie is one of a kind, dressed so he stands out, and carries something the hunter needs. The groundskeeper is the first. In a straw hat, with a spade on his back and a key on his hip, he walks the east graveyard from the start of the game. He never attacks. Killed, he drops the key to his shed, where the shrine's heart is.

## Sub-features

- `keeper-rounds`: he walks a loop round the shed, the old tomb and the far graves. Waves don't count him, so he never holds one up.
- `keeper-peace`: he never strikes, not even when shot. His keys jangle as he walks.
- `keeper-key`: where he dies a brass key lies glinting. E takes it: `SHED KEY` is listed with what the hunter carries.
- `shed-locked`: E at the shed rattles the lock (`TRY THE SHED DOOR`), or opens it with the key (`UNLOCK THE SHED`).
- `inn-list`: the room list behind the inn's bar says which room is the blacksmith's, where the smithy key lies, and that the groundskeeper wears his key on his belt.

## How to get to it (user POV)

- The groundskeeper: the graveyard east of the church, anywhere round the old tomb.
- The shed: its door is on the south side, at (48, -22).
- The room list: the taproom's north wall, between the bottle shelf and the window, at (41.4, 0.3).

## Driving it with tools/bow

Preconditions: a fresh launch, `Hold waves` on.

- **The groundskeeper, his key and the shed.** `tools/bow drive groundskeeper-key`. He is `horde.zombies[0]`, and `quests.keyed.shed` holds the lock's state.
- **The room list and the empty room.** `tools/bow drive inn-room-list`.

## Gotchas

- He is always in `horde.zombies`. Count the wave's dead with `horde.alive_count()`, and reach the last one spawned with `horde.zombies[-1]`.
- The key lies where he last stood on his feet, so a blow that throws him over a wall can't lose it.
- The hunter sees only where he looks. Use `aim_at` on the groundskeeper before a screenshot.
