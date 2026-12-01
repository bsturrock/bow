# Combat step 3: ragdolls, gore, live limb loss, crawlers — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Killed zombies go limp as Jolt ragdolls that stay inside walls and under roofs; arrows
shove, pin and dismember bodies; blood sprays, pools and stains the ground; a strong arrow can take
an arm off a living zombie, and a lost leg drops it into a crawler.

**Architecture:** `PhysicsWorld` turns the slice colliders, roofs and ground into static Jolt bodies.
`Ragdoll` builds one `RigidBody3D` per remaining rig part (box = part size, mass from the rig defs,
CCD on) joined by `ConeTwistJoint3D`s with the rig's cone/twist limits; the part meshes (and any
arrows in them) move under the bodies. `Corpses` keeps them (oldest sinks past 36, as the web
game). `Zombie.die()` hands its parts to a ragdoll; `Zombie.sever(part)` hands a limb subtree to one
while it keeps walking — or crawling, if a leg went. `Gore` ports `gore.js` (droplets, decals, gibs,
pools, spurts, wounds) on MultiMeshes with `BhMat` materials. `Combat` grows the web rules for
corpse hits, head bursts, severs and pins; `Combat.roll` is the dice, so tests can fix it.

**Tech Stack:** Godot 4.7.1 GDScript, Jolt Physics (built in).

## Global Constraints

- Camera isometric only; no see-through cut-out; look via `BhMat`.
- Numbers from the web game (`rig.js` Ragdoll, `gore.js`, `main.js` onArrowHitFlesh / kill /
  explodePart / severRagdollPart / severLive / stumpFx, `characters.js` ZOMBIE defs).
- Gravity on ragdolls and gore as the web game: 16 m/s² (bodies), 18 (droplets, gibs).
- Nothing passes through walls or roofs: CCD on every part, impulses capped.
- Crawlers (spec): leg hit with power > 0.7 severs 15% of the time; crawl 0.9 m/s (walker) to
  1.4 m/s (faster variants); bite range 1.1 m, same damage; still count for the wave and recycle.
- Commit after every task.

## File structure

| File | Responsibility |
|---|---|
| `scripts/physics_world.gd` | Static bodies for colliders, roof slabs, ground plane |
| `scripts/ragdoll.gd` | One body per part, cone-twist joints, sever / destroy part / pin, sink |
| `scripts/corpses.gd` | All ragdolls: cap, sinking, pools under them, ray hits on parts |
| `scripts/gore.gd` | Droplets, decals, gibs, pools, spurts, wounds |
| `scripts/zombie.gd` | `die()` -> ragdoll, `sever()`, crawler state, pose and gait |
| `scripts/combat.gd` | Corpse hits, head bursts, severs, pins, arm/leg loss rules |
| `scripts/arrows.gd` | Arrows ride ragdoll parts, pinned arrows unpin when pulled |
| `tests/run.gd` | Tests may `await` (physics frames); `--fixed-fps 60` runs them fast |

### Task 1: Static world, ragdolls, corpses

- [x] Tests (async, physics): a dropped ragdoll settles on the ground with its parts still jointed
  (joint gap < 5 cm); 60 ragdolls flung at up to the impulse cap inside closed rooms never end up
  inside a wall, outside the room or above the ceiling; sever() frees a part; past 36 corpses the
  oldest sinks and is freed.
- [x] Implement `PhysicsWorld`, `Ragdoll`, `Corpses`; project physics engine = Jolt.
- [x] Commit.
  Notes: ragdoll death replaced the scripted fall (`Zombie.die` returns the `Ragdoll`; the zombie node
  is freed at once). Arrows find their body by ancestry (`Arrows.host_of`), so they ride into the
  ragdoll. The test runner awaits tests and frees whatever a test leaves under the root.

### Task 2: Death into ragdolls, hits on bodies, pins

- [x] Tests: a kill turns the zombie into a ragdoll that keeps its momentum and its arrows; arrows
  hit ragdoll parts, shove them and stick; a head kill with power > 0.5 bursts the head (HEADSHOT);
  a strong limb kill can sever it; a shot with power > 0.85 pins the body to a wall behind it
  (PINNED) and pulling the arrow out drops it; machete kills sometimes take the head or an arm.
- [x] Implement (`Zombie.die`, `Combat` corpse rules, `Corpses.ray`, Arrows rec ownership by part).
- [x] Commit.
  Notes: flesh hits are `{ target: Zombie | Ragdoll, part, mesh, point, normal }` (`Combat.ray_flesh`);
  `Combat.arrow_hit` returns stick | pierce | pass | pinned. Pins drag the part's back face to the
  wall, then fix it with a PinJoint3D. Slow motion follows the web (a fifth speed, eases back 3/s).

### Task 3: Gore

- [x] Tests: a burst makes n droplets and ground streaks; droplets that land leave decals; a pool
  under a corpse grows to its radius; a spurt follows its stump and stops after its duration;
  capacities wrap without errors.
- [x] Implement `Gore` and hook it to hits, kills, severs, head bursts, the hunter's wounds.
- [x] Commit.
  Notes: `Gore` is driven by `Game` (`gore.update(dt)` with the slow-motion dt); Combat calls it when
  `combat.gore` is set. Palettes are linearised for the MultiMesh instance colours (BhMat VC). The
  test runner now runs setup() only for files with matching tests and calls teardown(), so the zombie
  look templates are freed and test runs exit without leak warnings.

### Task 4: Live arm loss and crawlers

- [x] Tests: an arm hit with power > 0.7 (roll < 0.65) takes the arm off and the zombie keeps
  coming; a leg hit with power > 0.7 (roll < 0.15) makes a crawler that is down within 0.5 s, crawls
  at its speed, bites from 1.1 m and is still counted and recycled by the Horde; hits on a severed
  part no longer register on the zombie.
- [x] Implement `Zombie.sever`, crawler pose and gait, Combat rules, popups (ARM OFF, LEG OFF).
- [x] Commit.
  Notes: crawl speeds walker 0.9, brute 0.95, hulk 1.0, jogger 1.2, runner 1.4 m/s. Losing the shin
  is enough to crawl. The bite is procedural (a lunge, landing at 0.35 s of 0.7 s). Arm hits roll
  first for the arm rule (any arm part, 65%), leg hits for the leg rule (any leg part, 15%).

### Task 5: Demo, perf, push

- [x] `--gore <dir>` windowed demo: ragdoll falls, head burst, pin, arm off, crawler.
- [x] `--horde-perf` with 20 ragdolls on the ground too: 60 fps.
- [x] Commit, push to origin.
  Notes: --horde-perf with 30 zombies over 20 ragdolls: 60 fps, worst frame 20 ms (M2). Machete and
  gore sounds (cues from the sfx work) ride on Combat sound events.
