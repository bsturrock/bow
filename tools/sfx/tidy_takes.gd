extends SceneTree
## Tidies generated sound takes for the game (no Python audio packages needed: Godot decodes MP3).
## Each take loses the silence before it starts, is cut to its cue's length with a fade, mixed to mono,
## peak-normalised to -1 dBFS like the rest of assets/audio/sfx, and saved as WAV.
##
## Then a take much denser than its cue's others (RMS over the median + MATCH_DB) is turned down to
## that, so the takes of one cue play at about the same loudness; or, with `@<dB>` after the cap, every
## take is set to that RMS (turned down only: the peaks are already at -1 dBFS). With `~<fraction>`, the
## take starts where it first reaches that fraction of its peak instead of LEAD: past a quiet build-up to
## its main hit, so it lands with the layers it plays alongside.
##
##   godot --headless --path . -s res://tools/sfx/tidy_takes.gd -- <in dir> <out dir> <cue>=<max s>[~<lead>][@<RMS dB>] ...
## Takes in <in dir> are named <cue>_<n>.mp3; they come out as <out dir>/<cue>_0<n>.wav. With <out dir>
## "-" it only prints each take's length, peak, RMS and onset (to compare with the sounds in the game).

const LEAD := 0.02       # the take starts where it first reaches this fraction of its peak (-34 dB)
const TAIL := 0.003      # and ends where it last reaches this one (-50 dB), if that's before its cap
const PEAK := 0.891      # -1 dBFS
const MATCH_DB := 4.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or (args.size() < 3 and args[1] != "-"):
		print("usage: -- <in dir> <out dir> <cue>=<max seconds> ...")
		quit(1)
		return
	var src: String = args[0]
	var dst: String = args[1]
	var files := DirAccess.get_files_at(src)
	files.sort()
	if dst == "-":
		for f: String in files:
			if f.ends_with(".mp3") or f.ends_with(".wav"):
				var x := _decode(src.path_join(f))
				print("%s: %.2f s, peak %.1f dBFS, RMS %.1f dBFS, onset %.0f ms" % [f, x.size() / AudioServer.get_mix_rate(),
					linear_to_db(_peak(x)), linear_to_db(_rms(x)), _onset(x) * 1000.0])
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(dst)
	var caps := {}
	var levels_at := {}   # cue -> RMS dB every take is set to
	var leads := {}       # cue -> where it starts, as a fraction of its peak
	for a: String in args.slice(2):
		var kv := a.split("=")
		var cap_db := kv[1].split("@")
		var cap_lead := cap_db[0].split("~")
		caps[kv[0]] = float(cap_lead[0])
		if cap_lead.size() > 1:
			leads[kv[0]] = float(cap_lead[1])
		if cap_db.size() > 1:
			levels_at[kv[0]] = float(cap_db[1])
	var takes := {}   # cue -> [[path, out]]
	for f: String in files:
		if not f.ends_with(".mp3"):
			continue
		var cue := f.get_basename().rsplit("_", true, 1)[0]
		if not caps.has(cue):
			continue
		var n := int(f.get_basename().rsplit("_", true, 1)[1])
		if not takes.has(cue):
			takes[cue] = []
		takes[cue].append([src.path_join(f), dst.path_join("%s_%02d.wav" % [cue, n])])
	for cue: String in takes:
		var lead := float(leads.get(cue, LEAD))
		var cut: Array = takes[cue].map(func(t: Array) -> PackedFloat32Array: return _cut(_decode(t[0]), float(caps[cue]), lead))
		var levels: Array = cut.map(func(x: PackedFloat32Array) -> float: return linear_to_db(_rms(x)))
		var sorted := levels.duplicate()
		sorted.sort()
		var median: float = (sorted[(sorted.size() - 1) / 2] + sorted[sorted.size() / 2]) / 2.0
		for i in cut.size():
			var over: float = levels[i] - (float(levels_at[cue]) if levels_at.has(cue) else median + MATCH_DB)
			var x: PackedFloat32Array = cut[i]
			if over > 0.0:
				var g := db_to_linear(-over)
				for k in x.size():
					x[k] *= g
			_save(x, takes[cue][i][1])
			print("%s: %.2f s, RMS %.1f dBFS%s" % [String(takes[cue][i][1]).get_file(), x.size() / AudioServer.get_mix_rate(),
				linear_to_db(_rms(x)), " (down %.1f dB to match)" % over if over > 0.0 else ""])
	quit(0)


## Seconds before the take first reaches LEAD of its peak (how late it sounds after it's played).
func _onset(x: PackedFloat32Array) -> float:
	var p := _peak(x)
	for i in x.size():
		if absf(x[i]) >= p * LEAD:
			return i / AudioServer.get_mix_rate()
	return 0.0


## The take, mono, at the mix rate.
func _decode(path: String) -> PackedFloat32Array:
	var stream: AudioStream = AudioStreamMP3.load_from_file(path) if path.ends_with(".mp3") else AudioStreamWAV.load_from_file(path)
	var pb := stream.instantiate_playback()
	pb.start(0.0)
	var rate := AudioServer.get_mix_rate()
	var x := PackedFloat32Array()
	var guard := 0
	while guard < 4000:
		guard += 1
		var frames := pb.mix_audio(1.0, 4096)
		if frames.is_empty():
			break
		for v: Vector2 in frames:
			x.append((v.x + v.y) * 0.5)
		if x.size() > int(rate * stream.get_length()) + 4096:
			break
	pb.stop()
	return x


static func _peak(x: PackedFloat32Array) -> float:
	var p := 0.0
	for s in x:
		p = maxf(p, absf(s))
	return p


static func _rms(x: PackedFloat32Array) -> float:
	var sq := 0.0
	for s in x:
		sq += s * s
	return sqrt(sq / maxf(1.0, x.size()))


## Silence off the front, the tail past -50 dB or the cap (faded), peak at -1 dBFS.
func _cut(x: PackedFloat32Array, cap: float, lead := LEAD) -> PackedFloat32Array:
	var rate := AudioServer.get_mix_rate()
	var peak := _peak(x)
	if peak <= 0.0:
		return x
	var a := 0
	while a < x.size() and absf(x[a]) < peak * lead:
		a += 1
	a = maxi(0, a - int(0.005 * rate))
	var b := x.size() - 1
	while b > a and absf(x[b]) < peak * TAIL:
		b -= 1
	b = mini(x.size(), b + int(0.05 * rate))
	var capped := b - a > int(cap * rate)
	b = mini(b, a + int(cap * rate))
	var n := b - a
	var fade := mini(n, int((0.25 if capped else 0.05) * rate))
	var g := PEAK / peak
	var y := PackedFloat32Array()
	y.resize(n)
	for i in n:
		var k := 1.0 if i < n - fade else float(n - i) / fade
		y[i] = clampf(x[a + i] * g * k, -1.0, 1.0)
	return y


func _save(x: PackedFloat32Array, out: String) -> void:
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size():
		data.encode_s16(i * 2, int(x[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(AudioServer.get_mix_rate())
	wav.stereo = false
	wav.data = data
	wav.save_to_wav(out)
