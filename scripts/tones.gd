class_name Tones
extends RefCounted
## Stand-in sounds, synthesised (the shrine's and the buffs'): a cue in Sfx.CUES with a "synth" name plays
## one of these only while its files aren't there yet (new sound files wait on the user's approval of their
## names). Built once on a worker thread at start (fill), mono 16-bit at RATE.

const RATE := 22050

static var task := -1           # the worker building them (Sfx waits on it as it goes)
## a struck bell's partials: [ratio to the strike note, level, how long it rings (x the bell's)]
const BELL := [[0.5, 0.55, 1.0], [0.503, 0.3, 1.0], [1.0, 1.0, 0.75], [1.19, 0.5, 0.5], [1.5, 0.3, 0.42],
	[2.0, 0.55, 0.45], [2.52, 0.28, 0.3], [2.66, 0.22, 0.26], [3.01, 0.18, 0.2], [4.1, 0.1, 0.14]]


## Start building every cue `sfx` has a "synth" for and no takes of; each lands in sfx.streams when made.
static func fill(sfx: Sfx) -> void:
	var want: Array = []
	for cue: String in Sfx.CUES:
		if Sfx.CUES[cue].has("synth") and (sfx.streams.get(cue, []) as Array).is_empty():
			want.append([cue, String(Sfx.CUES[cue].synth), int(Sfx.CUES[cue].get("takes", 1))])
	if want.is_empty():
		return
	task = WorkerThreadPool.add_task(func() -> void:
		for w: Array in want:
			var takes: Array = []
			for k in int(w[2]):   # (a synth that rolls its own: each take different)
				var s := make(String(w[1]))
				if s:
					takes.append(s)
			if not takes.is_empty():
				sfx.call_deferred("add_takes", String(w[0]), takes))


## Wait for the worker, if it's still going (Sfx leaving the tree: quitting).
static func finish() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


static func make(name: String) -> AudioStreamWAV:
	match name:
		"bell_low": return _wav(_echo(bell(150.0, 6.0), 0.31, 0.3, 3))
		"bell_mid": return _wav(bell(262.0, 4.0))
		"bell_high": return _wav(bell(349.0, 3.5))
		"click": return _wav(_click())
		"hum": return _wav(_hum(), true)
		"drone": return _wav(_drone(), true)
		"power": return _wav(_power())
		"candle": return _wav(_whoomp(0.5, 900.0))
		"answer": return _wav(_echo(_answer(), 0.38, 0.5, 5))
		"wrong": return _wav(_echo(_wrong(), 0.38, 0.45, 4))
		"arc": return _wav(_arc())
		"wake": return _wav(_echo(_wake(), 0.42, 0.45, 4))
		"whirr": return _wav(_whirr())
		"tick": return _wav(_tone(1400.0, 0.05, 110.0))
		"settle": return _wav(_settle())
		"engulf": return _wav(_engulf())
		"vine_cut": return _wav(_rustle(0.35, 2, 0.6))
		"vines_fall": return _wav(_rustle(1.1, 6, 0.35))
		"cell_take": return _wav(_chirp())
		"cell_pulse": return _wav(_pulse())
		"shockwave": return _wav(_shockwave())
		"ratchet": return _wav(_ratchet())
		"wheeze": return _wav(_wheeze())
		"hiss": return _wav(_hiss(0.5))
		"clatter": return _wav(_clatter())
		"melt": return _wav(_melt())
		"organ_note": return _wav(_echo(_organ_note(), 0.29, 0.32, 4))
		"keys": return _wav(_keys())
		"hand_bell": return _wav(_echo(_hand_bell(), 0.16, 0.25, 2))
	return null


static func _wav(buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var peak := 1e-6
	for v: float in buf:
		peak = maxf(peak, absf(v))
	var g := 0.89 / peak
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i] * g, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


static func _buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * RATE))
	return b


## A struck bell on `f`, ringing `dur` s: its partials, each decaying on its own, and the clapper's knock.
static func bell(f: float, dur: float) -> PackedFloat32Array:
	var b := _buf(dur)
	for p: Array in BELL:
		var w := TAU * f * float(p[0]) / RATE
		var amp := float(p[1])
		var k := exp(-1.0 / (dur * float(p[2]) * 0.32 * RATE))
		var ph := float(p[0])
		for i in b.size():
			b[i] += amp * sin(ph)
			ph += w
			amp *= k
	var n := 0.4
	for i in mini(b.size(), int(0.05 * RATE)):
		b[i] += randf_range(-n, n)
		n *= 0.995
	return b


## Repeats `n` times, `gap` s apart, each `fb` as loud as the one before (an echo off the hills).
static func _echo(b: PackedFloat32Array, gap: float, fb: float, n: int) -> PackedFloat32Array:
	var d := int(gap * RATE)
	var out := b.duplicate()
	out.resize(b.size() + d * n)
	for i in range(d, out.size()):
		out[i] += out[i - d] * fb
	return out


static func _tone(f: float, secs: float, decay: float) -> PackedFloat32Array:
	var b := _buf(secs)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * f * t) * exp(-t * decay)
	return b


static func _click() -> PackedFloat32Array:
	var b := _buf(0.3)
	for tick: Array in [[0.0, 1.0], [0.085, 0.55]]:
		var s0 := int(float(tick[0]) * RATE)
		for i in range(s0, mini(b.size(), s0 + int(0.06 * RATE))):
			var t := float(i - s0) / RATE
			b[i] += float(tick[1]) * (sin(TAU * 1900.0 * t) * 0.6 + randf_range(-0.5, 0.5)) * exp(-t * 90.0)
	return b


## An iron crank's pawl over its teeth: three dull clacks.
static func _ratchet() -> PackedFloat32Array:
	var b := _buf(0.3)
	for k in 3:
		var s0 := int(0.07 * k * RATE)
		for i in range(s0, mini(b.size(), s0 + int(0.05 * RATE))):
			var t := float(i - s0) / RATE
			b[i] += (sin(TAU * 520.0 * t) * 0.5 + randf_range(-0.6, 0.6)) * exp(-t * 120.0) * (1.0 - 0.2 * k)
	return b


## An organ with no wind: a key's clack and a breathy wheeze that dies.
## A piece of armour falling: a few bright metallic clanks, bouncing to rest.
static func _clatter() -> PackedFloat32Array:
	var b := _buf(0.9)
	var hits := [[0.0, 1.0], [0.16, 0.6], [0.3, 0.4], [0.4, 0.25], [0.47, 0.15]]
	for h: Array in hits:
		var t0 := float(h[0])
		var amp := float(h[1])
		for i in range(int(t0 * RATE), b.size()):
			var t := float(i) / RATE - t0
			var s := sin(TAU * 1180.0 * t) * 0.5 + sin(TAU * 2730.0 * t) * 0.3 + sin(TAU * 4410.0 * t) * 0.2
			b[i] += s * amp * 0.5 * exp(-t * 22.0) + (randf_range(-1.0, 1.0) * amp * 0.4 * exp(-t * 200.0))
	return b


## Acid taking: a bright fizzing hiss.
static func _hiss(len: float) -> PackedFloat32Array:
	var b := _buf(len)
	var hp := 0.0
	var last := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + n - last)
		last = n
		var crackle := 1.0 if randf() < 0.004 else 0.0
		b[i] = (hp * 0.5 + crackle * randf_range(-0.8, 0.8)) * minf(1.0, t / 0.02) * exp(-t * 3.0 / len)
	return b


## A body melting: a long hiss with wet bubbling under it, sinking in pitch.
static func _melt() -> PackedFloat32Array:
	var b := _hiss(1.6)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(160.0, 60.0, t / 1.6)
		ph += TAU * f / RATE
		var bub := maxf(0.0, sin(TAU * 7.0 * t + sin(TAU * 2.3 * t) * 3.0))
		b[i] += sin(ph) * 0.35 * bub * bub * exp(-t * 1.2)
	return b


static func _wheeze() -> PackedFloat32Array:
	var b := _buf(0.9)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.08
		b[i] = lp * 0.8 * sin(PI * clampf(t / 0.8, 0.0, 1.0)) + sin(TAU * 98.0 * t) * 0.15 * exp(-t * 4.0)
		if t < 0.04:
			b[i] += randf_range(-0.8, 0.8) * exp(-t * 120.0)
	return b


## Two seconds that loop: a low electrical drone, its partials beating slowly.
static func _hum() -> PackedFloat32Array:
	var b := _buf(2.0)
	var parts := [[55.0, 0.7], [110.0, 0.5], [110.5, 0.35], [165.0, 0.22], [220.0, 0.12], [330.5, 0.08], [440.0, 0.04]]
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for p: Array in parts:
			s += float(p[1]) * sin(TAU * float(p[0]) * t)
		b[i] = s
	return b


## The lake's drone (user, 2026-12-03: "having it drone a bit would be better, its pretty tiring on the ears to
## have pumping the whole time"): low and steady, a root, its fifth and octaves, no two partials close enough to
## beat; every partial a whole number of cycles in the 4 s, so the loop has no seam.
static func _drone() -> PackedFloat32Array:
	var b := _buf(4.0)
	var parts := [[55.0, 0.8], [82.5, 0.3], [110.0, 0.45], [165.0, 0.16], [220.0, 0.07], [330.0, 0.03]]
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for p: Array in parts:
			s += float(p[1]) * sin(TAU * float(p[0]) * t)
		b[i] = s
	return b


static func _power() -> PackedFloat32Array:
	var b := _buf(2.6)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var thunk := sin(TAU * (70.0 - 30.0 * minf(t, 0.3)) * t) * exp(-t * 9.0) + randf_range(-0.6, 0.6) * exp(-t * 40.0)
		var rise := clampf((t - 0.25) / 1.6, 0.0, 1.0)
		ph += TAU * (180.0 + 620.0 * rise * rise) / RATE
		var whine := sin(ph) * 0.35 * rise * clampf((2.6 - t) / 0.6, 0.0, 1.0)
		var crackle := (randf_range(-1.0, 1.0) if randf() < 0.02 else 0.0) * 0.5 * rise
		b[i] = thunk + whine + crackle
	return b


## A soft rush of air: low-passed noise swelling in and out.
static func _whoomp(secs: float, cut: float) -> PackedFloat32Array:
	var b := _buf(secs)
	var y := 0.0
	var a := 1.0 - exp(-TAU * cut / RATE)
	for i in b.size():
		var t := float(i) / RATE
		y += a * (randf_range(-1.0, 1.0) - y)
		b[i] = y * minf(1.0, t / 0.05) * exp(-t * 7.0)
	return b


## The shrine answers: a strange chord swelling up under a high inharmonic chime.
static func _answer() -> PackedFloat32Array:
	var b := _buf(2.6)
	var chord := [[110.0, 0.6], [165.0, 0.45], [221.0, 0.4], [329.0, 0.25], [442.0, 0.18]]
	for i in b.size():
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.35) * exp(-maxf(0.0, t - 0.35) * 1.6)
		var s := 0.0
		for c: Array in chord:
			s += float(c[1]) * sin(TAU * float(c[0]) * t + 0.004 * float(c[0]) * sin(TAU * 5.0 * t))
		b[i] = s * env
	var chime := bell(880.0, 2.0)
	for i in chime.size():
		b[i] += chime[i] * 0.35
	return b


static func _wrong() -> PackedFloat32Array:
	var b := bell(233.0, 2.0)
	var c := bell(247.0, 2.0)
	for i in b.size():
		var t := float(i) / RATE
		var saw := fmod(t * 55.0, 1.0) * 2.0 - 1.0
		b[i] = b[i] * 0.6 + c[i] * 0.6 + saw * 0.45 * (0.5 + 0.5 * sin(TAU * 9.0 * t)) * exp(-t * 1.8)
	return b


## Energy loosed from a bell: a crackling rush that climbs away.
static func _arc() -> PackedFloat32Array:
	var b := _buf(2.6)
	var y := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var cut := 300.0 + 2500.0 * clampf(t / 0.6, 0.0, 1.0) * exp(-t * 0.8)
		y += (1.0 - exp(-TAU * cut / RATE)) * (randf_range(-1.0, 1.0) - y)
		ph += TAU * (300.0 + 500.0 * t) / RATE
		var env := minf(1.0, t / 0.08) * exp(-t * 1.3)
		b[i] = (y * 0.8 + sin(ph) * 0.25 + (randf_range(-1.0, 1.0) if randf() < 0.03 else 0.0) * 0.6) * env
	return b


static func _wake() -> PackedFloat32Array:
	var b := _buf(4.0)
	var chord := [[110.0, 0.5], [138.6, 0.4], [164.8, 0.4], [220.0, 0.35], [277.2, 0.2], [329.6, 0.2]]
	for i in b.size():
		var t := float(i) / RATE
		var boom := sin(TAU * 42.0 * t) * exp(-t * 2.2) * 1.2 + randf_range(-0.5, 0.5) * exp(-t * 18.0)
		var env := minf(1.0, t / 0.8) * exp(-maxf(0.0, t - 0.8) * 0.9)
		var s := 0.0
		for c: Array in chord:
			s += float(c[1]) * sin(TAU * float(c[0]) * t + 0.006 * float(c[0]) * sin(TAU * 4.5 * t))
		b[i] = boom + s * env
	return b


## The machine at work: a buzzing saw climbing, its tremolo quickening, sparks crackling.
static func _whirr() -> PackedFloat32Array:
	var b := _buf(2.4)
	var ph := 0.0
	var tr := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := t / 2.4
		ph += (70.0 + 230.0 * k * k) / RATE
		tr += TAU * (10.0 + 24.0 * k) / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var env := minf(1.0, t / 0.15) * clampf((2.4 - t) / 0.3, 0.0, 1.0)
		b[i] = (saw * (0.65 + 0.35 * sin(tr)) * 0.5 + (randf_range(-1.0, 1.0) if randf() < 0.015 else 0.0) * 0.7) * env
	return b


static func _settle() -> PackedFloat32Array:
	var b := _tone(660.0, 0.5, 9.0)
	var c := _tone(990.0, 0.5, 11.0)
	for i in b.size():
		b[i] = b[i] + c[i] * 0.6
	return b


## Light pouring into him: a rising shimmer and a rush that peaks, then a soft boom.
static func _engulf() -> PackedFloat32Array:
	var b := _buf(1.8)
	var phs := [0.0, 0.0, 0.0]
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := minf(1.0, t / 0.9)
		var s := 0.0
		for j in 3:
			phs[j] += TAU * (300.0 + 900.0 * k * k) * (1.0 + 0.5 * j) / RATE
			s += sin(float(phs[j])) / (1.0 + j)
		y += 0.2 * (randf_range(-1.0, 1.0) - y)
		var env := k * k if t < 0.9 else exp(-(t - 0.9) * 5.0)
		var boom := sin(TAU * 55.0 * (t - 0.9)) * exp(-(t - 0.9) * 4.0) if t > 0.9 else 0.0
		b[i] = (s * 0.5 + y * 0.6) * env + boom
	return b


## Leaves and stems torn: bursts of high noise.
static func _rustle(secs: float, bursts: int, gap: float) -> PackedFloat32Array:
	var b := _buf(secs)
	for k in bursts:
		var s0 := int(k * gap * 0.3 * RATE + randf() * 0.05 * RATE)
		var y := 0.0
		for i in range(s0, mini(b.size(), s0 + int(0.3 * RATE))):
			var t := float(i - s0) / RATE
			var x := randf_range(-1.0, 1.0)
			y += 0.35 * (x - y)
			b[i] += (x - y) * minf(1.0, t / 0.01) * exp(-t * 14.0) * (1.0 - 0.1 * k)
	return b


static func _chirp() -> PackedFloat32Array:
	var b := _buf(0.7)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * (400.0 + 700.0 * minf(1.0, t / 0.4)) / RATE
		b[i] = (sin(ph) * 0.6 + sin(TAU * 110.0 * t) * 0.4) * minf(1.0, t / 0.02) * exp(-t * 4.0)
	return b


static func _pulse() -> PackedFloat32Array:
	var b := _buf(0.9)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * 220.0 * t) + 0.5 * sin(TAU * 441.0 * t)) * sin(PI * t / 0.9)
	return b


static func _shockwave() -> PackedFloat32Array:
	var b := _buf(1.4)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += 0.1 * (randf_range(-1.0, 1.0) - y)
		b[i] = sin(TAU * (60.0 - 20.0 * t) * t) * exp(-t * 3.0) + y * 2.0 * exp(-t * 4.0) + randf_range(-0.4, 0.4) * exp(-t * 30.0)
	return b


## One pipe-organ note on middle C (Odditron's keys pitch it to the others): a flue pipe's stack of
## harmonics with a quieter octave under it, a breathy chiff as the pipe speaks, held a second, then let go.
static func _organ_note() -> PackedFloat32Array:
	var f := 261.63
	var secs := 1.7
	var b := _buf(secs)
	var parts := [[0.5, 0.35], [1.0, 1.0], [2.0, 0.45], [3.0, 0.22], [4.0, 0.12], [6.0, 0.05]]
	for i in b.size():
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.05) * (1.0 if t < 1.2 else exp(-(t - 1.2) * 9.0))
		var trem := 1.0 + 0.04 * sin(TAU * 5.2 * t)
		var v := 0.0
		for pa: Array in parts:
			v += float(pa[1]) * sin(TAU * f * float(pa[0]) * t)
		b[i] = v * env * trem * 0.32
	var n := 0.18   # the chiff
	for i in mini(b.size(), int(0.07 * RATE)):
		b[i] += randf_range(-n, n)
		n *= 0.9985
	return b


## A hand bell shaken: three quick strikes of a small bronze bell.
static func _hand_bell() -> PackedFloat32Array:
	var one := bell(880.0, 1.1)
	var out := _buf(1.6)
	for k in 3:
		var at := int((0.0 + k * 0.17) * RATE)
		for i in one.size():
			if at + i < out.size():
				out[at + i] += one[i] * (0.5 - k * 0.1)
	return out


## A ring of iron keys shaken as a man walks: a handful of small bright clinks bunched together, never evenly,
## each its own pitch, and the dull knock of the ring under them. Random every time it's made (Sfx takes).
static func _keys() -> PackedFloat32Array:
	var out := _buf(0.6)
	var n := randi_range(4, 8)
	var t := 0.0
	for k in n:
		t += randf_range(0.015, 0.09)
		var at := int(t * RATE)
		var f := randf_range(2100.0, 4600.0)
		var amp := randf_range(0.18, 0.4)
		var dec := randf_range(0.03, 0.07)
		for i in int(dec * 4.0 * RATE):
			if at + i >= out.size():
				break
			var s := float(i) / RATE
			var e := exp(-s / dec)
			out[at + i] += amp * e * (sin(TAU * f * s) * 0.6 + sin(TAU * f * 1.47 * s) * 0.3 + sin(TAU * f * 2.31 * s) * 0.15)
			if i < 60:
				out[at + i] += randf_range(-0.15, 0.15) * amp * (1.0 - i / 60.0)
		if k == 0 or randf() < 0.3:   # the ring knocking against his belt
			for i in int(0.05 * RATE):
				if at + i >= out.size():
					break
				var s := float(i) / RATE
				out[at + i] += 0.12 * exp(-s / 0.012) * sin(TAU * 420.0 * s)
	return out
