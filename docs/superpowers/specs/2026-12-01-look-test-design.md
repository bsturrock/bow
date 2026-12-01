# Godot look test — design

**Goal:** prove that Bowhunter can move from Three.js to Godot 4.7 without losing its look, and let the
user try an isometric camera. Outcome: the user compares side-by-side screenshots, walks the slice, and
decides whether the full port goes ahead.

**Reference:** the web game at `/Users/brandon/bowhunter` (frozen; branch `feedback-1`), served on
`http://localhost:5317`.

## Scope

In: a walkable slice of Hallowmere — the Village (dead oak, its shrine, cottages), the abbey grounds and
graveyard, the church inside and out, the lake shore north of it. World box x −24…32, z −60…36.
The hunter walks and sprints with today's procedural gait. Two or three zombies stand in idle poses.
Lanterns flicker, glows glow, the lake moves. Roofs lift and wall tops are cut away indoors; geometry
between camera and hunter dithers away.

Out: combat, zombie AI, waves, HUD, audio, quests, particles.

## Approach: hybrid

Geometry comes from the running web game; everything that makes the look is rebuilt natively.

1. **Export (web side).** A `?export=slice` switch in the web game walks the scene after the map is
   built and saves the objects inside the slice box to `hallowmere_slice.glb` with Three's
   GLTFExporter. Before export:
   - instanced meshes are baked into ordinary merged meshes (instance colours become vertex colours);
   - each material is renamed to encode what Godot needs: `BH|<kind>|<flags>` where kind is
     `lambert`, `basic` or `phong`, flags include flat shading, vertex colours, double-sided,
     transparent/opacity, fade group (`fade`, `fadeNoAim`, `cut`) and emissive colour;
   - sprites become empty nodes named `SPRITE|<colour>|<scale>|<opacity>|<blending>`;
   - lights become empty nodes named `LIGHT|<type>|<colour>|<intensity>|<distance>|<decay>`, and
     flickering ones are flagged;
   - roof and interior-wall groups are tagged in their node names so Godot can hide or cut them.
   The hunter and a zombie are exported separately with their limb hierarchy (pivots intact), in rest pose.
2. **Import (Godot side).** An import post-processor reads those names and swaps every material for the
   shared shader with the same colour, builds sprites as billboards with a radial glow texture, and
   creates `DirectionalLight3D` / `OmniLight3D` nodes.
3. **Shared shader `bh_lambert.gdshader`.** Reproduces Three r187's maths exactly:
   - flat normals from screen-space derivatives (for materials flagged flat);
   - Lambert diffuse, no specular: direct = albedo/π · Σ(NdotL · colour · intensity · attenuation);
   - point-light attenuation = Three's `distance`/`decay` formula (Godot's omni formula is the same
     shape; `attenuation` = decay, `range` = distance);
   - hemisphere fill added manually: albedo/π · mix(ground, sky, 0.5·n.y + 0.5) · intensity;
   - FogExp2 written to `FOG`: factor = 1 − exp(−(0.012·viewDepth)²), colour `#17201f`;
   - the occlusion dither: same hash, radii and depth rules as `applyOcclusionFade`, including `cut`
     (discard above the cut height, back faces drawn `#131211`).
   Unlit (`basic`) materials use an unshaded variant with fog. Colour handling matches Three: hex colours
   are sRGB, converted to linear; output is sRGB, no tonemapping. Moon shadows: 2048 map over a 68 m box,
   biases tuned to look like today's PCF. MSAA 4×.
4. **Hunter and camera (GDScript).**
   - The gait from `entities.js` is ported to animate the exported rig by pivot name.
   - Today's camera: perspective, fov 32°, offset (0, 27, 18), same follow smoothing.
   - Iso camera (toggle with C): orthographic, yaw 45°, pitch 30°, the same framing size; WASD moves
     relative to the screen in both modes.
   - The hunter collides with simple boxes built from the exported wall and furniture colliders
     (exported as a JSON list from the web game's collider grid).
   - The roof hides and interior walls are cut while the hunter is inside an indoor room rectangle
     (exported with the colliders).

## Comparison

Six fixed viewpoints: village square, oak, church door, nave, graveyard, shore. A Puppeteer script
screenshots the web game at each (1280×800, hunter placed there, camera settled); Godot captures the same
six (`--shots` command-line flag: place, settle, save, quit). A script builds a side-by-side page (web |
Godot today's camera | Godot iso) for the user.

## Success

- The user judges web vs Godot side by side and by walking the slice.
- 60 fps on this Mac at 1280×800.

## Project

`/Users/brandon/bowhunter-godot`, its own git repository, Godot 4.7, Forward+ renderer, GDScript.
The web export switch lives in the web repo on branch `feedback-1`.
