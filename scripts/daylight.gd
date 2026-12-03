class_name Daylight
extends Node
## Day and night (user, 2026-12-02; the three after day made dusk, night, dawn 2026-12-03: "dusk round =>
## night round => dawn round"): waves 1-5 are day, 6 dusk, 7 night, 8 dawn, then round again (day 9-13, dusk
## 14...). The dusk wave begins in daylight and darkens all through it, as dark as night ROUND_TURN s in
## ("during dusk it gets darker throughout, maybe as dark as night after 3 min"); the dawn wave begins in the
## dark and lightens to day the same way. A dusk or dawn wave over sooner finishes its turn in the break
## after (TURN_TIME); a wave called early (N) hurries what's left. Only the light
## changes, not the fight; the belt torch comes later.
##
## The look at each hour is set against today's (the web's moonlit Hallowmere, the slice's globals):
## sky fill 0.45, ground bounce 0.02, moon 0.90 (luminance). The user: day brighter, "rain is sort of the
## current darkness" (so day under rain, Weather's 0.4 dim, comes out about today), and night "darker with
## light sources actually being helpful": the lanterns and fires burn brighter at night and are turned
## down by day. Weather dims on top of this (Weather._apply_light).

const DAY_WAVES := 5
const NIGHT_WAVES := 3
const TURN_TIME := 22.0         # s: each turn of the light (day to dusk, dusk to night...) over the 30 s break before its wave
const HURRY := 3.0              # s: what's left of it once that wave starts
const ROUND_TURN := 180.0       # s: the dusk wave from day to night, the dawn wave from night to day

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
var dawn := false               # at 0.5, the morning's (DAWN) and not the evening's (DUSK)
var events: Array = []          # { kind: "nightfall" | "daybreak" } as the light passes dusk or dawn


## The hour wave `r` is fought in: 1 day, 0.5 dusk or dawn, 0 night.
static func hour(r: int) -> float:
	if r < 1:
		return 1.0
	var k := (r - 1) % (DAY_WAVES + NIGHT_WAVES)
	if k < DAY_WAVES:
		return 1.0
	return [0.5, 0.0, 0.5][k - DAY_WAVES]


## Whether wave `r` is fought in full night (not dusk or dawn).
static func is_night(r: int) -> bool:
	return hour(r) == 0.0


## Whether wave `r` is the dawn one.
static func is_dawn(r: int) -> bool:
	return r >= 1 and (r - 1) % (DAY_WAVES + NIGHT_WAVES) == DAY_WAVES + 2


## The light wave `r` begins in (dusk begins in day, dawn in the dark) and ends in.
static func light_at_start(r: int) -> float:
	return 1.0 if hour(r) == 0.5 and not is_dawn(r) else 0.0 if is_dawn(r) else hour(r)


static func light_at_end(r: int) -> float:
	return 0.0 if hour(r) == 0.5 and not is_dawn(r) else 1.0 if is_dawn(r) else hour(r)


## Wave `r` is over: the light goes on to where the next begins (a dusk cut short, on into the dark) over
## the break.
func wave_ended(r: int) -> void:
	target = light_at_start(r + 1)
	if target != t:
		speed = maxf(speed, absf(target - t) / TURN_TIME)


## Wave `r` starts: dusk and dawn begin their slow turn; otherwise the light is where it should be, or gets
## there within HURRY s.
func wave_started(r: int) -> void:
	var a := light_at_start(r)
	target = light_at_end(r)
	dawn = is_dawn(r)
	if target != a:
		speed = 1.0 / ROUND_TURN   # from wherever the light is (a break cut short: a little way along already)
	elif absf(t - target) > 0.0:
		speed = maxf(speed, absf(t - target) / HURRY)


## Set the hour outright (debug panel, demos): 1 day, 0.5 dusk, 0 night.
func set_time(v: float) -> void:
	t = clampf(v, 0.0, 1.0)
	target = t
	dawn = false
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
		return "NIGHT" if t <= 0.0 else "DAY" if t >= 1.0 else ("DAWN" if dawn else "DUSK")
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
