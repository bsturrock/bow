class_name Daylight
extends Node
## Day and night (user, 2026-12-02): waves 1-5 are day, 6-8 night, then round again (day 9-13, night
## 14-16...). The light only turns between waves: dusk falls over the break before the first night wave,
## dawn over the break after the last, and a wave called early (N) hurries what's left. Only the light
## changes, not the fight; the belt torch comes later.
##
## The look at each hour is set against today's (the web's moonlit Hallowmere, the slice's globals):
## sky fill 0.45, ground bounce 0.02, moon 0.90 (luminance). The user: day brighter, "rain is sort of the
## current darkness" (so day under rain, Weather's 0.4 dim, comes out about today), and night "darker with
## light sources actually being helpful": the lanterns and fires burn brighter at night and are turned
## down by day. Weather dims on top of this (Weather._apply_light).

const DAY_WAVES := 5
const NIGHT_WAVES := 3
const TURN_TIME := 22.0         # s: dusk or dawn over the 30 s break before the wave it turns for
const HURRY := 3.0              # s: what's left of it once that wave starts

## Each hour: hemi sky and ground [colour, luminance], the sun or moon [colour, luminance], the fog's colour
## (and the background's) and density, and how bright the lamps burn (x their own energy).
const LOOKS := {
	"day": { "sky": ["b9c6d6", 0.74], "ground": ["4a4434", 0.05], "sun": ["fff2dc", 1.49],
		"fog": "6b7773", "density": 0.009, "lamps": 0.35 },
	"dusk": { "sky": ["9a88a8", 0.31], "ground": ["2c2220", 0.015], "sun": ["ff9a5c", 0.54],
		"fog": "2e2630", "density": 0.012, "lamps": 1.0 },
	# user: "night needs to be darker", "a tad": about 20% down from sky 0.1, ground 0.004, moon 0.27, fog 06090b
	"night": { "sky": ["7088c0", 0.08], "ground": ["0e1218", 0.003], "sun": ["a9b9ff", 0.21],
		"fog": "05080a", "density": 0.013, "lamps": 1.4 },
}

var t := 1.0                    # 1 day, 0.5 dusk or dawn, 0 night
var target := 1.0
var speed := 0.0                # t a second while it turns
var events: Array = []          # { kind: "nightfall" | "daybreak" } as the light passes dusk or dawn


## Whether wave `r` is fought at night.
static func is_night(r: int) -> bool:
	return r >= 1 and (r - 1) % (DAY_WAVES + NIGHT_WAVES) >= DAY_WAVES


## Wave `r` is over: if the next one is on the other side of the day, the light starts turning.
func wave_ended(r: int) -> void:
	var want := 0.0 if is_night(r + 1) else 1.0
	if want == target:
		return
	target = want
	speed = 1.0 / TURN_TIME


## Wave `r` starts: the light is where it should be for it, or gets there within HURRY s.
func wave_started(r: int) -> void:
	target = 0.0 if is_night(r) else 1.0
	if absf(t - target) > 0.0:
		speed = maxf(speed, absf(t - target) / HURRY)


## Set the hour outright (debug panel, demos): 1 day, 0.5 dusk, 0 night.
func set_time(v: float) -> void:
	t = clampf(v, 0.0, 1.0)
	target = 0.0 if t < 0.5 else 1.0 if t > 0.5 else t
	speed = 0.0


func update(dt: float) -> void:
	if t == target:
		return
	var was := t
	t = move_toward(t, target, speed * dt)
	if was >= 0.5 and t < 0.5:
		events.append({ "kind": "nightfall" })
	elif was <= 0.5 and t > 0.5:
		events.append({ "kind": "daybreak" })


func night() -> bool:
	return t < 0.5


## What the HUD's dial says under it: DAY, DUSK, NIGHT or DAWN.
func phase() -> String:
	if t == target:
		return "NIGHT" if t <= 0.0 else "DAY" if t >= 1.0 else "DUSK"   # held at dusk from the debug panel
	return "DUSK" if target < t else "DAWN"


## Where the HUD dial's wheel stands (rad): the sun rises at 0 (left), is overhead at PI/2 and sets at PI
## over the DAY_WAVES day waves; the moon, opposite it, crosses over the night ones. Wave `r` (0 before the
## first), `active` while it's on and `progress` 0-1 through it (its zombies killed); between waves the
## wheel waits where the last one left it, so dusk and dawn find the sun and moon on the horizon.
static func wheel(r: int, active: bool, progress: float) -> float:
	if r <= 0:
		return 0.0
	var cycle := DAY_WAVES + NIGHT_WAVES
	var p := float((r - 1) % cycle) + (clampf(progress, 0.0, 1.0) if active else 1.0)
	if p <= DAY_WAVES:
		return PI * p / DAY_WAVES
	return PI + PI * (p - DAY_WAVES) / NIGHT_WAVES


## The light now, blended between the hours: { sky, ground (linear Vector3s, the hemi fill), sun (an sRGB
## Color, its brightest channel 1) and sun_energy, fog (linear Vector3), density, lamps }.
func look() -> Dictionary:
	return blend(t)


static func blend(v: float) -> Dictionary:
	var a: Dictionary = LOOKS.night if v < 0.5 else LOOKS.dusk
	var b: Dictionary = LOOKS.dusk if v < 0.5 else LOOKS.day
	var k := v * 2.0 if v < 0.5 else (v - 0.5) * 2.0
	k = k * k * (3.0 - 2.0 * k)   # eased, so each hour lingers a little
	var sun_a := _light(a.sun)
	var sun_b := _light(b.sun)
	var sun := sun_a.lerp(sun_b, k)
	var energy := maxf(1e-4, maxf(sun.x, maxf(sun.y, sun.z)))   # the colour's brightest channel at 1
	return {
		"sky": _light(a.sky).lerp(_light(b.sky), k),
		"ground": _light(a.ground).lerp(_light(b.ground), k),
		"sun": Color(sun.x / energy, sun.y / energy, sun.z / energy).linear_to_srgb(),
		"sun_energy": energy,
		"fog": Slice.lin(a.fog).lerp(Slice.lin(b.fog), k),
		"density": lerpf(float(a.density), float(b.density), k),
		"lamps": lerpf(float(a.lamps), float(b.lamps), k),
	}


## [colour, luminance] as a linear colour of that luminance.
static func _light(c: Array) -> Vector3:
	var v := Slice.lin(String(c[0]))
	return v * (float(c[1]) / maxf(1e-6, _lum(v)))


static func _lum(v: Vector3) -> float:
	return 0.2126 * v.x + 0.7152 * v.y + 0.0722 * v.z
