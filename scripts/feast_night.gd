class_name FeastNight
extends Node3D

const PIECE := "midsummer_feast"
const GROW := 25.0
const CLOSE_FROM := 52.0
const CLOSED_AT := 59.2
const DARK_FROM := 58.2
const WAKE_T := 1.8
const WARM_T := 5.0
const CROWD_IN := 4.0
const CROWD_FALLOFF := 0.18
const LAMP_GAP := 0.33
const RIM := { "colors": "ember", "speed": 0.7, "up": 1.3, "size": [0.02, 0.05], "life": [0.9, 1.8], "grav": -0.5, "drag": 1.4,
	"spread": 0.35 }
const RIM_PUFFS := 7
const RIM_HEIGHTS := [0.3, 0.9, 1.5]

var lantern: Lantern
var era: EraWorld
var horde: Horde
var corpses: Corpses
var weather: Weather
var daylight: Daylight
var music: Music
var sfx: Sfx
var figures: Figures
var look: LanternLook
var fx: Fx
var crowd: AudioStreamPlayer3D
var crowd_at := Vector3.ZERO
var hook := Vector3.ZERO
var under_hook := Vector3.ZERO
var woke := -1.0
var _held_before := false


func setup(lantern_: Lantern, era_: EraWorld, horde_: Horde, weather_: Weather, daylight_: Daylight, music_: Music, sfx_: Sfx) -> FeastNight:
	name = "FeastNight"
	lantern = lantern_
	era = era_
	horde = horde_
	corpses = horde.corpses
	weather = weather_
	daylight = daylight_
	music = music_
	sfx = sfx_
	hook = lantern._at("hook")
	under_hook = Vector3(hook.x, ((lantern.data.get("hook", {}) as Dictionary).get("land", hook) as Vector3).y, hook.z)
	crowd = AudioStreamPlayer3D.new()
	crowd.name = "Crowd"
	crowd.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	crowd.panning_strength = 0.5
	crowd_at = lantern.data.get("crowd", hook)
	add_child(crowd)
	return self


func on() -> bool:
	return lantern.feast == "on"


func t() -> float:
	return lantern.feast_t


static func radius(at: float, far: float) -> float:
	var open := minf(far, GROW * at)
	if at < CLOSE_FROM:
		return open
	var k := clampf((at - CLOSE_FROM) / (CLOSED_AT - CLOSE_FROM), 0.0, 1.0)
	return minf(far, GROW * CLOSE_FROM) * pow(1.0 - k, 3.0)


static func warmth(at: float) -> float:
	return smoothstep(0.0, WARM_T, at) * (1.0 - smoothstep(CLOSE_FROM, Lantern.FEAST, at))


static func lamps_caught(at: float, n: int) -> int:
	if at < Lantern.BREATH:
		return 0
	return mini(n, floori((at - Lantern.BREATH) / LAMP_GAP) + 1)


func dark() -> float:
	if on():
		return smoothstep(DARK_FROM, Lantern.FEAST, t())
	if woke >= 0.0:
		return 1.0 - smoothstep(0.0, WAKE_T, woke)
	return 0.0


func heard(e: Dictionary) -> void:
	match String(e.kind):
		"hung":
			_begin()
		"feast_breath":
			_breathe()
		"feast_end":
			_end()


func _begin() -> void:
	_held_before = horde.hold
	horde.hold = true
	horde.to_spawn = 0
	weather.calm = true
	daylight.held = true
	if music:
		music.piece(Music.load_piece(PIECE))
	var loop: Array = sfx.streams.get("lantern_feast_crowd", []) if sfx else []
	if not loop.is_empty():
		crowd.stream = loop[0]
		var w := crowd.stream as AudioStreamWAV
		if w and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		crowd.volume_db = Music.SILENT
		crowd.play()


func _breathe() -> void:
	if figures:
		figures.breathe()
	if sfx and figures:
		for fire: Figures.Fire in figures.fires:
			if String(fire.data.get("then", "")) == "out" and fire.light:
				sfx.play("lantern_fire_out", Figures._v3(fire.data.at))
				return


func _end() -> void:
	era.drawn = false
	weather.calm = false
	daylight.warm = 0.0
	daylight.held = false
	if music:
		music.piece_end()
	crowd.stop()
	horde.hold = _held_before
	if horde.rest():
		daylight.wave_ended(horde.round)
	woke = 0.0


func update(dt: float, hunter: Vector3) -> void:
	if woke >= 0.0:
		woke += dt
		if woke >= WAKE_T:
			woke = -1.0
	if not on():
		return
	var at := t()
	era.anchor = under_hook
	era.drawn = true
	era.lit = true
	era.reach = radius(at, era.farthest(Vector2(hook.x, hook.z)))
	daylight.warm = warmth(at)
	if at >= CLOSE_FROM and at - dt < CLOSE_FROM and music:
		music.piece_falls_away(Lantern.FEAST - CLOSE_FROM)
	look.feast_lamps = lamps_caught(at, look.street.size())
	look.swell = smoothstep(0.0, 1.5, at) * (1.0 - smoothstep(CLOSE_FROM, Lantern.FEAST, at))
	_clear_the_dead()
	if crowd.playing:
		var fade := smoothstep(0.0, CROWD_IN, at) * (1.0 - smoothstep(CLOSE_FROM, Lantern.FEAST, at))
		var far := minf(Sfx.FALLOFF_MAX, hunter.distance_to(crowd_at) * CROWD_FALLOFF)
		crowd.volume_db = float(Sfx.CUES.lantern_feast_crowd.db) - far + linear_to_db(maxf(fade, 1e-4))
		crowd.global_position = hunter + (crowd_at - hunter).limit_length(LanternLook.OUT_HEARD_WITHIN)


func _clear_the_dead() -> void:
	if era.strength < EraWorld.SOLID_AT:
		return
	var c := Vector2(era.centre.x, era.centre.y)
	var gone := horde.clear(c, era.radius)
	if corpses:
		gone.append_array(corpses.clear(c, era.radius))
	for p: Vector3 in gone:
		if fx:
			for h: float in RIM_HEIGHTS:
				fx.burst(Vector3(p.x, h, p.z), RIM_PUFFS, RIM)
