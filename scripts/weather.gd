class_name Weather
extends Node3D
## Rain, as ambience for now (no gameplay effects yet): clear, drizzle, rain or storm, a step at a time
## from wave to wave (Game, next_state) or set from the debug panel, easing in over EASE s. Streaks fall
## round the view and stop at roofs; the scene dims and the fog thickens a little. Sound in layers (user:
## "dynamically adding wind, syncing lightning with thunder gives more flexibility"): a rain bed (a
## looping background layer) per state crossfading with the rain, a wind bed on its own level that gusts
## (and slants the rain with it), and lightning as strikes, each a flash and its thunder: close is a
## bright flash and a crack at once, near a lesser flash and a boom a moment after, distant a flicker and
## a long roll later. All of it quieter and muffled indoors (the "Rain" bus). Any rain makes the paths
## mud (Slice.raining).

const STATES := {
	"clear": { "rain": 0.0, "dim": 0.0, "fog": 1.0, "wind": 0.0 },
	"drizzle": { "rain": 0.2, "dim": 0.2, "fog": 1.15, "wind": 0.0 },
	"rain": { "rain": 0.6, "dim": 0.4, "fog": 1.35, "wind": 0.3 },
	"storm": { "rain": 1.0, "dim": 0.58, "fog": 1.6, "wind": 1.0 },   # darker (user), so the flashes tell
}
const ORDER := ["clear", "drizzle", "rain", "storm"]   # the weather only moves a step along this a wave
## The user's rules (2026-12-02): the first wave is clear; each wave the weather most likely holds, but once it
## has held SETTLED waves it more likely changes; and it never rains for good. HOLD is the chance it holds into
## the next wave, [before SETTLED, after]: clear holds a little longer, so sunny spells aren't just a gap
## between rainy ones. Over a long game: clear about 38% of waves, drizzle 41, rain 18, storm 4 (a storm
## comes in about a quarter of 15-wave games).
const HOLD := { "clear": [0.75, 0.4], "drizzle": [0.6, 0.3], "rain": [0.6, 0.3], "storm": [0.6, 0.3] }
const SETTLED := 3
## A rainy spell builds, then clears: a change from drizzle or rain goes wetter WETTER[0] of the time for its
## first TURN waves, WETTER[1] after. Once it has rained WET_MAX waves in a row it only clears, a step a
## wave, so it rains 8 waves in a row at most (6, then rain and drizzle on the way down from a storm).
const WETTER := [0.75, 0.1]
const TURN := 3
const WET_MAX := 6
const EASE := 6.0               # seconds to move between states
const DROPS := 5000             # streaks at full storm (amount_ratio scales them); 14000 was a curtain (user:
                                # "very hard to see through")
const FALL := 15.0              # m/s
const SPAN := 20.0              # half the square the rain falls over, round the view
const TOP := 7.0                # m above the ground it starts: low enough to read as falling in the world, not
                                # over it (the camera looks down at 30°, so a drop 10 m up shows 17 m off)
const SPLASHES := 3             # specks thrown up where each drop lands (on the ground or a roof): big and
                                # bright enough to read on grass and dirt, not only on dark ground (user)
const DAY_SUN := 1.49           # Daylight's sun by day: the rain's full brightness
const FLASH_GAIN := 5.0         # how bright the lightning lights the scene at its brightest
const RAIN_LAYER := 1 << 19     # the rain's own render layer: the heightmap it lands on doesn't see it
const SIM_FPS := 120            # the rain's steps a second: at the default 30 a drop moved 0.5 m a step and sank
                                # under the ground before it splashed (its specks hidden under the ground;
                                # only off the map's edge, with no ground drawn, did they show: user)
const HIT_ABOVE := 0.15         # a drop lands this far above what it meets, so its splash starts above it
const HEIGHT_CELL := 2.0        # m: the heightmap the rain lands on moves (and redraws) in steps this big
# splashes by what they land on (user: "reduce the splash a lot on grass and dirt", "no splashes indoors"):
# a full splash on stone, boards and anything standing on the ground; on grass, dirt and mud a rare, small,
# faint one; inside a building none, roof or floor; on water a ripple (user). The splash shader reads a map
# of what's where (bake_splash_map).
const HARD_FLOORS := ["stone", "tile", "wood"]
const SPLASH_CELL := 1.0        # m, the splash map's cells
const SOFT_KEEP := 0.1          # the share of specks kept on soft ground
const ROOM_MARGIN := 0.8        # m past a building's outline that's still indoors: its rain box reaches 0.3 m
                                # past the walls and 2.5 m over the roof, and a splash up there over the near
                                # wall shows on screen over the room (the camera looks down at 30°)
const WATER_Y := -0.08          # the water's surface (MapMeshes lays it there)
const SPLASH_SHADER := """
shader_type particles;
// Rain splashes (Weather): where a drop lands, by what it landed on. splash_map over the map: r = a hard
// floor, g = a building (none, roof or floor), b = water (a ripple, not specks).
// CUSTOM: x = kind (0 a speck, 1 a ripple), y = age (s), z = alpha, w = life (s); the draw passes read it.
uniform sampler2D splash_map : hint_default_black, filter_nearest, repeat_disable;
uniform vec4 map_rect;          // x0, z0, 1 / width, 1 / depth (m)
uniform float soft_keep = 0.1;
uniform float ripple_keep = 0.1;    // a drop throws three: one ripple in three drops (more was a carpet of rings)
uniform float water_y = -0.08;
uniform float above = 0.6;      // landed this high over the floor: on something standing there (a rock, a
                                // crate, a wall top), a full splash whatever the floor

float rand(inout uint s) {
	s = s * 747796405u + 2891336453u;
	uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
	return float((w >> 22u) ^ w) / 4294967295.0;
}

void start() {
	if (RESTART_POSITION) {   // only the drops start splashes, where they land
		ACTIVE = false;
	} else {
		uint seed = NUMBER * 1103515245u + RANDOM_SEED * 2654435761u + 7u;
		vec3 p = TRANSFORM[3].xyz;
		vec2 uv = (p.xz - map_rect.xy) * map_rect.zw;
		vec3 m = vec3(0.0);
		if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
			m = texture(splash_map, uv).rgb;
		}
		bool low = p.y < above;
		float keep = 1.0;
		float size = 1.0;
		CUSTOM = vec4(0.0, 0.0, 1.0, 0.3);
		if (m.g > 0.5) {
			keep = 0.0;
		} else if (low && m.b > 0.5) {
			keep = ripple_keep;
			CUSTOM = vec4(1.0, 0.0, 1.0, mix(0.55, 0.85, rand(seed)));
		} else if (low && m.r < 0.5) {
			keep = soft_keep;
			size = 0.55;
			CUSTOM.z = 0.6;
		}
		if (rand(seed) >= keep) {
			ACTIVE = false;
		}
		if (CUSTOM.x > 0.5) {
			TRANSFORM = mat4(vec4(0.08, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 0.08, 0.0),
				vec4(p.x, water_y + 0.02, p.z, 1.0));
			VELOCITY = vec3(0.0);
		} else {
			float a = rand(seed) * 6.2831853;
			float c = mix(0.5736, 1.0, rand(seed));   // within 55 degrees of straight up
			float sn = sqrt(1.0 - c * c);
			VELOCITY = vec3(cos(a) * sn, c, sin(a) * sn) * mix(1.2, 2.4, rand(seed)) * mix(0.6, 1.0, size);
			float sc = mix(0.6, 1.2, rand(seed)) * size;
			TRANSFORM[0] = vec4(sc, 0.0, 0.0, 0.0);
			TRANSFORM[1] = vec4(0.0, sc, 0.0, 0.0);
			TRANSFORM[2] = vec4(0.0, 0.0, sc, 0.0);
		}
	}
}

void process() {
	CUSTOM.y += DELTA;
	if (CUSTOM.y > CUSTOM.w) {
		ACTIVE = false;
	}
	if (CUSTOM.x > 0.5) {   // a ripple spreads, quick at first
		float sc = mix(0.06, 0.55, sqrt(clamp(CUSTOM.y / CUSTOM.w, 0.0, 1.0)));
		TRANSFORM[0] = vec4(sc, 0.0, 0.0, 0.0);
		TRANSFORM[2] = vec4(0.0, 0.0, sc, 0.0);
		VELOCITY = vec3(0.0);
	} else {
		VELOCITY.y -= 9.8 * DELTA;
	}
}
"""
# the splash's two looks, each drawing its own kind (and folding the other away)
const SPECK_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.88, 0.92, 1.0, 0.75);
varying float fade;
void vertex() {
	fade = INSTANCE_CUSTOM.z;
	if (INSTANCE_CUSTOM.x > 0.5) {
		VERTEX = vec3(0.0);
	}
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * fade;
}
"""
const RIPPLE_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform vec4 tint : source_color = vec4(0.42, 0.6, 0.62, 0.2);   // the water a shade lighter, faint (user: subtle)
varying float age;
void vertex() {
	age = clamp(INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w, 0.01), 0.0, 1.0);
	if (INSTANCE_CUSTOM.x < 0.5) {
		VERTEX = vec3(0.0);
	}
}
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(0.62, 0.8, r) * (1.0 - smoothstep(0.86, 1.0, r));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * ring * (1.0 - age);
}
"""
## The rain's own colours by day (it's unlit: at night, bright as by day, a storm was a glaring curtain over the
## dark: user, "heavy rain at night is pretty tough to see"). _apply_light scales them to the scene's light.
const STREAK := Color(0.75, 0.8, 0.9, 0.22)
const SPECK := Color(0.88, 0.92, 1.0, 0.75)
const RIPPLE := Color(0.42, 0.6, 0.62, 0.2)
const RAIN_DARK := 0.22         # the rain's brightness at the darkest (a storm at night), against by day
const STORM_THIN := 0.6         # and in a full storm its streaks this see-through, against a drizzle's
const INDOOR_RAIN := 0.2        # inside, the rain shown thins to this (the streaks over a room are mostly
                                # outside it, between it and the camera)
const DIR := "res://assets/audio/weather/"
const BUS := "Rain"
# the rain under each state, and its gain: the takes come in at -44 (the user's drizzle), -49.5 (steady
# rain) and -25 (the user's heavy rain) dB RMS; these bring them to about -48, -42 and -36. 6 dB down
# after a playtest: arrows into zombies were lost under the rain (user: "effect > ambiance", "just lower
# the rain across the board"); the wind with it, the thunder as it was
const BEDS := { "drizzle": ["drizzle", -4.0], "rain": ["rain", 7.5], "storm": ["heavy_rain", -11.0] }
const WIND := ["wind", -17.0]   # the user's wind (-21 dB RMS) at full gust: about -38
const SLANT := 0.35             # how far a full gust slants the rain
const GUSTS := Vector2(0.55, 1.0)         # the wind breathes between these, a new aim every 1.5-4 s
# lightning: a strike is a flash and its thunder (the user's takes, four a kind, each at -26 dB RMS)
# (user: thunder too quiet: up 6 dB; flashes bright by distance, the close ones flickering)
const STRIKES := {
	"close": { "db": 10.0, "delay": [0.0, 0.15], "flash": 1.0, "flicker": true },
	"near": { "db": 5.0, "delay": [0.4, 1.0], "flash": 0.6, "flicker": true },
	"distant": { "db": -2.0, "delay": [1.5, 3.0], "flash": 0.25, "flicker": false },
}
const STORM_STRIKES := { "close": 0.25, "near": 0.4, "distant": 0.35 }
const STRIKE_EVERY := { "storm": Vector2(7.0, 18.0), "rain": Vector2(30.0, 70.0) }   # rain: a far roll now and then
const INDOOR_DB := -9.0         # inside, the rain is through the roof: quieter...
const INDOOR_HZ := 900.0        # ...and muffled

var state := "clear"
var held := 1                   # waves the weather has been `state`, this one included
var wet := 0                    # waves in a row it has rained (drizzle, rain or storm), this one included
var _rolled := false            # the first wave keeps the weather it starts with (clear)
var level :={ "rain": 0.0, "dim": 0.0, "fog": 1.0, "wind": 0.0 }
var slice: Slice
var space_at: Callable          # func(pos) -> "" outdoors (Slice.space_at): the loop is muffled indoors
var daylight: Daylight          # the hour's light, which the weather dims (null: today's look all day)
var rng := RandomNumberGenerator.new()
var drops: GPUParticles3D
var beds := {}                  # state -> Bed (its rain)
var wind_bed: Bed
var thunder := {}               # strike kind -> [AudioStream]
var thunder_players: Array[AudioStreamPlayer] = []
var events: Array = []          # { kind: "flash" | "thunder", strike } (tests read them)
var gust := 1.0                 # the wind's breath now (GUSTS)
var _gust_aim := 1.0
var _gust_t := 0.0
var _flash := 0.0               # 0..1, the lightning's light, decaying
var _next_strike := 0.0
var _rolls: Array = []          # thunder still to come: { t, strike }
var _flickers: Array = []       # second pulses of a flash still to come: { t, flash }
var ground: GPUParticlesCollisionBox3D   # under the rain, following the view: where drops land
var heights: GPUParticlesCollisionHeightField3D   # what's under the rain, seen from above
var splash_mat: ShaderMaterial  # the splashes' (SPLASH_SHADER), its map set in setup()
var streak_mat: StandardMaterial3D   # the drops' (lit to the scene: _apply_light)
var speck_mat: ShaderMaterial
var ripple_mat: ShaderMaterial
var _base := {}                 # the scene's own fog density, hemi colours, moon energy
var _indoors := 0.0
var under := 0.0                # 0 above ground, 1 underground (Lift): no sky, no moon, no rain or wind, black haze,
                                # the torches burning as at night
const UNDER_SKY := 0.025        # x the sky's and ground's fill underground: black past the torches (user: "the
                                # area under the church should have less light sources, requiring the lantern...")
var night_vision := 0.0         # Saint Lucy's Eyes (Buffs "lucy"), eased in: a cold fill that lifts the dark
# added to the sky's and ground's fill at full dark, after the weather's dimming (user, 2026-12-03: "much
# stronger - not that helpful currently in the basement"): about a grey dusk, a little green; the haze thinned too
const NV_FILL := Vector3(0.26, 0.36, 0.28)
const NV_GROUND := Vector3(0.09, 0.12, 0.095)
const NV_FOG := 0.3             # x the fog's density at full dark
const UNDER_LAMPS := 1.4        # the lamps' energy x there (night's)


func _ready() -> void:
	name = "Weather"
	rng.randomize()
	_build_drops()
	_build_audio()


## Take the scene's own atmosphere as clear weather, and put roofs over the rain. Call once it's built.
func setup(slice_: Slice) -> void:
	slice = slice_
	var g: Dictionary = slice.meta.globals
	_base = { "fog": float(g.fog.density), "sky": Slice.lin(g.hemi.sky) * float(g.hemi.intensity),
		"ground": Slice.lin(g.hemi.ground) * float(g.hemi.intensity), "moon": slice.moon.light_energy if slice.moon else 1.0 }
	for id: String in slice.world.roofs:
		var r: Dictionary = slice.world.roofs[id]
		for rc: Array in r.rects:
			var box := GPUParticlesCollisionBox3D.new()
			var top := float(r.get("h", 3.0)) + 2.5   # walls, and the roof over them (the old slice's roofs carry no height)
			box.size = Vector3(float(rc[1]) - float(rc[0]) + 0.6, top, float(rc[3]) - float(rc[2]) + 0.6)
			box.position = Vector3((float(rc[0]) + float(rc[1])) / 2.0, top / 2.0, (float(rc[2]) + float(rc[3])) / 2.0)
			add_child(box)
	var b: Dictionary = slice.world.box
	var rect := Rect2(float(b.x0), float(b.z0), float(b.x1) - float(b.x0), float(b.z1) - float(b.z0))
	var img := bake_splash_map(slice.floor_surface, rooms_of(slice.world), waters_of(slice.world), rect, SPLASH_CELL)
	splash_mat.set_shader_parameter("splash_map", ImageTexture.create_from_image(img))
	splash_mat.set_shader_parameter("map_rect", Vector4(rect.position.x, rect.position.y,
		1.0 / (img.get_width() * SPLASH_CELL), 1.0 / (img.get_height() * SPLASH_CELL)))


static func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Every building's outline (its roof's rects), grown by ROOM_MARGIN: indoors, for the splashes.
static func rooms_of(world: Dictionary) -> Array:
	var out: Array = []
	for id: String in world.roofs:
		for rc: Array in world.roofs[id].rects:
			out.append(Rect2(float(rc[0]), float(rc[2]), float(rc[1]) - float(rc[0]), float(rc[3]) - float(rc[2])).grow(ROOM_MARGIN))
	return out


## The water (the map's water boxes: lake, river, bog, the mill race), for the ripples.
static func waters_of(world: Dictionary) -> Array:
	var out: Array = []
	for c: Dictionary in world.colliders:
		if c.get("kind", "") == "water" and c.get("type", "") == "box":
			out.append(Rect2(float(c.min[0]), float(c.min[1]), float(c.max[0]) - float(c.min[0]), float(c.max[1]) - float(c.min[1])))
	return out


## What the splashes land on, a cell to a pixel over `rect` (x, z): red where the floor is hard
## (HARD_FLOORS), green indoors (`rooms`), blue on water (`waters`). Built once, at setup.
static func bake_splash_map(floor_at: Callable, rooms: Array, waters: Array, rect: Rect2, cell: float) -> Image:
	var w := maxi(1, ceili(rect.size.x / cell))
	var d := maxi(1, ceili(rect.size.y / cell))
	var img := Image.create(w, d, false, Image.FORMAT_RGB8)
	for j in d:
		for i in w:
			var at := Vector2(rect.position.x + (i + 0.5) * cell, rect.position.y + (j + 0.5) * cell)
			var hard := 1.0 if HARD_FLOORS.has(String(floor_at.call(Vector3(at.x, 0.0, at.y)))) else 0.0
			var inside := 1.0 if rooms.any(func(r: Rect2) -> bool: return r.has_point(at)) else 0.0
			var wet := 1.0 if waters.any(func(r: Rect2) -> bool: return r.has_point(at)) else 0.0
			img.set_pixel(i, j, Color(hard, inside, wet))
	return img


## Change the weather (it eases over EASE s).
func set_state(s: String) -> void:
	if not STATES.has(s):
		return
	state = s
	if STRIKE_EVERY.has(s) and _next_strike <= 0.0:
		_next_strike = rng.randf_range(2.0, 6.0) if s == "storm" else rng.randf_range(10.0, 30.0)


## The debug panel's pick: the weather now, counted as its first wave.
func choose(s: String) -> void:
	if not STATES.has(s):
		return
	set_state(s)
	held = 1
	wet = 0 if s == "clear" else 1


## A new wave: the weather moves on (next_state), except at the first, which keeps what it starts with.
func roll() -> String:
	if not _rolled:
		_rolled = true
		return state
	var s := next_state(state, held, wet, rng)
	held = held + 1 if s == state else 1
	wet = 0 if s == "clear" else wet + 1
	set_state(s)
	return s


## The weather for the next wave, after `s` has held `held_` waves and it has rained `wet_` in a row: it
## holds (HOLD) or moves a step along ORDER, toward rain at first, then back toward clear (WETTER), and
## only toward clear once it has rained WET_MAX waves.
static func next_state(s: String, held_: int, wet_: int, r: RandomNumberGenerator) -> String:
	var i := ORDER.find(s)
	if wet_ >= WET_MAX:
		return ORDER[maxi(0, i - 1)]
	if r.randf() < float(HOLD[s][1 if held_ >= SETTLED else 0]):
		return s
	if i == 0:
		return ORDER[1]
	if i == ORDER.size() - 1:
		return ORDER[i - 1]
	return ORDER[i + 1] if r.randf() < float(WETTER[1 if wet_ >= TURN else 0]) else ORDER[i - 1]


func raining() -> bool:
	return float(STATES[state].rain) > 0.0


func _build_drops() -> void:
	drops = GPUParticles3D.new()
	drops.amount = DROPS
	drops.amount_ratio = 0.0
	drops.lifetime = (TOP + 2.0) / FALL
	drops.preprocess = drops.lifetime
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-SPAN - 4, -TOP - 4, -SPAN - 4), Vector3(2 * SPAN + 8, TOP + 8, 2 * SPAN + 8))
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.collision_base_size = HIT_ABOVE
	drops.fixed_fps = SIM_FPS
	drops.interpolate = true
	drops.layers = RAIN_LAYER
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(SPAN, 0.5, SPAN)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 0.0
	pm.initial_velocity_min = FALL * 0.9
	pm.initial_velocity_max = FALL * 1.1
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = SPLASHES
	drops.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.012, 0.38, 0.012)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = STREAK
	streak.material = mat   # fogged like the world, so it sits in it rather than over it
	streak_mat = mat
	drops.draw_pass_1 = streak
	add_child(drops)
	# where a drop lands: a couple of specks thrown up, gone in a blink
	var splash := GPUParticles3D.new()
	splash.amount = DROPS * SPLASHES
	splash.lifetime = 0.85   # the longest: a ripple (the shader ends each by its own life)
	splash.local_coords = false
	splash.visibility_aabb = drops.visibility_aabb
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.fixed_fps = SIM_FPS
	splash.interpolate = true
	splash.layers = RAIN_LAYER
	var sh := Shader.new()
	sh.code = SPLASH_SHADER
	splash_mat = ShaderMaterial.new()
	splash_mat.shader = sh
	splash_mat.set_shader_parameter("soft_keep", SOFT_KEEP)
	splash_mat.set_shader_parameter("water_y", WATER_Y)
	splash.process_material = splash_mat
	var speck := BoxMesh.new()
	speck.size = Vector3(0.05, 0.05, 0.05)
	speck_mat = _shader_mat(SPECK_SHADER)
	speck.material = speck_mat
	var ring := PlaneMesh.new()
	ring.size = Vector2(1.0, 1.0)
	ripple_mat = _shader_mat(RIPPLE_SHADER)
	ring.material = ripple_mat
	splash.draw_passes = 2
	splash.draw_pass_1 = speck
	splash.draw_pass_2 = ring
	add_child(splash)
	drops.sub_emitter = drops.get_path_to(splash)
	# what the drops land on: everything seen from above round the view (grass, paths, rocks, walls, crates,
	# tree tops), a heightmap that follows the camera; and the bare ground under it, in case
	heights = GPUParticlesCollisionHeightField3D.new()
	heights.size = Vector3(2.0 * SPAN + 8.0, 30.0, 2.0 * SPAN + 8.0)
	heights.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	heights.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	# not follow_camera: the camera sits 52 m back from what it looks at, so that would map ground off screen;
	# update() keeps it on the view, snapped so it only redraws when the view crosses a cell
	heights.heightfield_mask = 0xFFFFF & ~RAIN_LAYER   # what it sees: all but the rain (cull_mask is which
	                                                    # particles it stops, and that must include the rain)
	add_child(heights)
	ground = GPUParticlesCollisionBox3D.new()
	ground.size = Vector3(2.0 * SPAN + 8.0, 2.0, 2.0 * SPAN + 8.0)
	add_child(ground)


func _build_audio() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, lp)
	for s: String in BEDS:
		var path := _audio(String(BEDS[s][0]))
		if path != "":
			beds[s] = Bed.new(self, load(path), BUS)
	var wp := _audio(String(WIND[0]))
	if wp != "":
		wind_bed = Bed.new(self, load(wp), BUS)
	for kind: String in STRIKES:
		var takes: Array = []
		for n in range(1, 10):
			var path := _audio("thunder_%s_%02d" % [kind, n])
			if path != "":
				takes.append(load(path))
		thunder[kind] = takes
	for k in 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		thunder_players.append(p)


static func _audio(base: String) -> String:
	for ext: String in [".wav", ".mp3"]:
		if ResourceLoader.exists(DIR + base + ext):
			return DIR + base + ext
	return ""


## Ease toward the state, follow the view, lightning, the loops. `focus`: the hunter (indoors or not);
## `view`: where the camera looks (the rain falls round it).
func update(dt: float, focus: Vector3, view: Vector3) -> void:
	var want: Dictionary = STATES[state]
	for k: String in level:
		level[k] = move_toward(float(level[k]), float(want[k]), dt / EASE * maxf(1.0, absf(float(want[k]) - float(STATES.clear[k]))))
	if slice:
		slice.raining = raining()
	var inside := 1.0 if space_at.is_valid() and String(space_at.call(focus)) != "" else 0.0
	_indoors = move_toward(_indoors, inside, dt * 2.0)
	# the rain
	drops.amount_ratio = float(level.rain) * lerpf(1.0, INDOOR_RAIN, _indoors) * (1.0 - under)
	drops.emitting = float(level.rain) > 0.001 and under < 0.999
	ground.visible = under < 0.5
	drops.global_position = Vector3(view.x, TOP, view.z)
	ground.global_position = Vector3(view.x, -1.0, view.z)
	heights.global_position = Vector3(snappedf(view.x, HEIGHT_CELL), 8.0, snappedf(view.z, HEIGHT_CELL))
	var pm := drops.process_material as ParticleProcessMaterial
	# the wind breathes: a new aim every so often, eased toward; it slants the rain and drives the wind bed
	_gust_t -= dt
	if _gust_t <= 0.0:
		_gust_t = rng.randf_range(1.5, 4.0)
		_gust_aim = rng.randf_range(GUSTS.x, GUSTS.y)
	gust = move_toward(gust, _gust_aim, dt * 0.4)
	var blow := float(level.wind) * gust
	pm.direction = Vector3(blow * SLANT, -1.0, blow * SLANT * 0.4).normalized()
	# lightning: a strike now and then (a storm's often and any kind, plain rain's rarely and far off),
	# its flash at once and its thunder after it, later the further off
	if STRIKE_EVERY.has(state):
		_next_strike -= dt
		if _next_strike <= 0.0:
			var every: Vector2 = STRIKE_EVERY[state]
			_next_strike = rng.randf_range(every.x, every.y)
			strike(_pick_strike() if state == "storm" else "distant")
	for i in range(_rolls.size() - 1, -1, -1):
		_rolls[i].t -= dt
		if _rolls[i].t <= 0.0:
			_play_thunder(String(_rolls[i].strike))
			_rolls.remove_at(i)
	for i in range(_flickers.size() - 1, -1, -1):
		_flickers[i].t -= dt
		if _flickers[i].t <= 0.0:
			_flash = maxf(_flash, float(_flickers[i].flash))
			_flickers.remove_at(i)
	_flash = maxf(0.0, _flash - dt * 4.0)
	_apply_light()
	# the beds: each state's rain crossfading with the levels, the wind on its own; indoors, quieter and
	# muffled
	var bus := AudioServer.get_bus_index(BUS)
	(AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, INDOOR_HZ, _indoors)
	AudioServer.set_bus_volume_db(bus, INDOOR_DB * _indoors + linear_to_db(maxf(1.0 - under, 0.001)))
	for s: String in beds:
		var w := _weight(s)
		(beds[s] as Bed).update(dt, float(BEDS[s][1]) + linear_to_db(maxf(w, 1e-4)), w > 0.001, rng)
	if wind_bed:
		wind_bed.update(dt, float(WIND[1]) + linear_to_db(maxf(blow, 1e-4)), blow > 0.01, rng)


## A lightning strike of `kind` (STRIKES): its flash now, its thunder after its delay.
func strike(kind: String) -> void:
	var st: Dictionary = STRIKES[kind]
	_flash = maxf(_flash, float(st.flash))
	if st.flicker:   # lightning flickers: a second pulse a beat later
		_flickers.append({ "t": rng.randf_range(0.08, 0.16), "flash": float(st.flash) * rng.randf_range(0.6, 0.9) })
	_rolls.append({ "t": rng.randf_range(float(st.delay[0]), float(st.delay[1])), "strike": kind })
	events.append({ "kind": "flash", "strike": kind })


func _pick_strike() -> String:
	var r := rng.randf()
	for k: String in STORM_STRIKES:
		r -= float(STORM_STRIKES[k])
		if r < 0.0:
			return k
	return "distant"


## How much of state `s`'s loop is in the mix: the rain level between its neighbours.
func _weight(s: String) -> float:
	var r := float(level.rain)
	var at := float(STATES[s].rain)
	var i := ORDER.find(s)
	var lo := float(STATES[ORDER[i - 1]].rain) if i > 0 else 0.0
	var hi := float(STATES[ORDER[i + 1]].rain) if i + 1 < ORDER.size() else at + 1.0
	if r <= lo or r >= hi:
		return 0.0
	return (r - lo) / (at - lo) if r <= at else (hi - r) / (hi - at)


## The hour's light (Daylight, or today's look), dimmed by the weather; lightning lights the scene as
## today's look does, FLASH_GAIN over, whatever the hour, so a strike at night shows everything.
func _apply_light() -> void:
	if _base.is_empty():
		return
	var dim := float(level.dim)
	var flash := _flash * _flash * FLASH_GAIN * (1.0 - under)
	var lk: Dictionary = daylight.look() if daylight else {}
	var sky: Vector3 = (lk.get("sky", _base.sky) as Vector3) * lerpf(1.0, UNDER_SKY, under)
	var ground: Vector3 = (lk.get("ground", _base.ground) as Vector3) * lerpf(1.0, UNDER_SKY, under)
	var nv := 0.0   # the darker it is, the more Saint Lucy's Eyes lift it; by day nothing
	if night_vision > 0.0:
		nv = night_vision * (1.0 - clampf((sky.x + sky.y + sky.z) / 3.0 * (1.0 - dim) / 0.25, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("bh_fog_density", float(lk.get("density", _base.fog)) * float(level.fog) * lerpf(1.0, NV_FOG, nv))
	RenderingServer.global_shader_parameter_set("bh_hemi_sky", sky * (1.0 - dim) + NV_FILL * nv + (_base.sky as Vector3) * flash)
	RenderingServer.global_shader_parameter_set("bh_hemi_ground", ground * (1.0 - dim) + NV_GROUND * nv + (_base.ground as Vector3) * flash)
	# the rain itself, lit like what it falls through: dim at night and in a storm, thinner the heavier it falls
	var light := clampf(float(lk.get("sun_energy", _base.get("moon", 1.0))) * (1.0 - dim) / DAY_SUN, 0.0, 1.0)
	var k := lerpf(RAIN_DARK, 1.0, light) + flash
	var thin := lerpf(1.0, STORM_THIN, clampf((float(level.rain) - 0.5) / 0.5, 0.0, 1.0)) * lerpf(0.65, 1.0, light)
	if streak_mat:
		streak_mat.albedo_color = Color(STREAK.r * k, STREAK.g * k, STREAK.b * k, STREAK.a * thin)
	if speck_mat:
		speck_mat.set_shader_parameter("tint", Color(SPECK.r * k, SPECK.g * k, SPECK.b * k, SPECK.a * lerpf(0.6, 1.0, light)))
	if ripple_mat:
		ripple_mat.set_shader_parameter("tint", Color(RIPPLE.r * k, RIPPLE.g * k, RIPPLE.b * k, RIPPLE.a))
	if not slice:
		return
	if slice.moon:
		slice.moon.light_color = lk.get("sun", slice.moon.light_color)
		slice.moon.light_energy = (float(lk.get("sun_energy", _base.moon)) * (1.0 - dim) + float(_base.moon) * flash) * (1.0 - under)
		slice.moon.visible = under < 0.999
	if daylight:
		var fog: Vector3 = (lk.fog as Vector3) * (1.0 - 0.5 * dim) * (1.0 - under)   # rain greys the haze down too; none underground
		RenderingServer.global_shader_parameter_set("bh_fog_color", fog)
		if slice.env:
			slice.env.background_color = Color(fog.x, fog.y, fog.z).linear_to_srgb()
		var lamps_k := lerpf(float(lk.lamps), UNDER_LAMPS, under)
		for l: Array in slice.lamps:
			(l[0] as OmniLight3D).light_energy = float(l[1]) * lamps_k * float(slice.area_dim.get(l[2] if l.size() > 2 else "", 1.0))


func _play_thunder(kind: String) -> void:
	events.append({ "kind": "thunder", "strike": kind })
	var takes: Array = thunder.get(kind, [])
	if takes.is_empty():
		return
	var p: AudioStreamPlayer = thunder_players[0]
	for q: AudioStreamPlayer in thunder_players:
		if not q.playing:
			p = q
			break
	p.stream = takes[rng.randi() % takes.size()]
	p.volume_db = float(STRIKES[kind].db) + rng.randf_range(-3.0, 0.0)
	p.pitch_scale = rng.randf_range(0.92, 1.05)
	p.play()


## One sound looping under the weather: two players taking turns, each crossfading into the next pass
## at the end (the takes needn't be made to loop), its gain set every frame.
class Bed:
	var players: Array[AudioStreamPlayer] = []
	var length := 1.0
	var xfade := 1.0
	var env: Array[float] = [0.0, 0.0]
	var up := 0
	var fading := false

	func _init(parent: Node, stream: AudioStream, bus: String) -> void:
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = false
		length = maxf(0.5, stream.get_length())
		xfade = minf(1.2, length * 0.3)
		for k in 2:
			var p := AudioStreamPlayer.new()
			p.stream = stream
			p.bus = bus
			p.volume_db = -80.0
			parent.add_child(p)
			players.append(p)

	func update(dt: float, gain_db: float, on: bool, rng: RandomNumberGenerator) -> void:
		if not on:
			for p: AudioStreamPlayer in players:
				if p.playing:
					p.stop()
			env[0] = 0.0
			env[1] = 0.0
			fading = false
			return
		var cur: AudioStreamPlayer = players[up]
		if not cur.playing and not fading:
			cur.play(rng.randf() * maxf(0.0, length - xfade - 0.1))   # somewhere in, not always the start
			env[up] = 1.0
		elif not fading and length - cur.get_playback_position() < xfade:
			fading = true
			up = 1 - up
			players[up].play(0.0)
			env[up] = 0.0
		if fading:
			env[up] = minf(1.0, env[up] + dt / xfade)
			env[1 - up] = maxf(0.0, env[1 - up] - dt / xfade)
			if env[1 - up] <= 0.0:
				players[1 - up].stop()
				fading = false
		for k in 2:
			players[k].volume_db = gain_db + linear_to_db(maxf(sin(env[k] * PI / 2.0), 1e-4))
