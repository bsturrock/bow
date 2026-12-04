class_name Grey
extends RefCounted
## Flat greybox materials in the game's own shader (BhMat), one per colour and occlusion kind.
## occl "cut": slices down with its building; "tree": dithers out in front of the hunter.

static var _mats := {}


static func mat(color: String, occl := "", vc := false) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color, occl, vc]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color }), vc, false, true, [], occl)
	return _mats[key]


## Something that gives off light: a lantern's glass, flames.
static func glow(color: String) -> ShaderMaterial:
	var key := "glow|" + color
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": 1.6 }), false, false, false, [])
	return _mats[key]


## Stained glass: lit a little by its own colour (the day behind it); `cut` with its building's walls.
static func glass(color: String, cut := true) -> ShaderMaterial:
	var key := "glass|%s|%s" % [color, cut]
	if not _mats.has(key):
		_mats[key] = BhMat.make(BhMat.info({ "color": color, "emissive": color, "emissiveIntensity": 0.55 }), true, false, true, [],
			"cut" if cut else "")
	return _mats[key]


## A water surface: the lake's teal glow (it breathes in Slice), the river darker, the bog murky.
static func water(kind: String) -> ShaderMaterial:
	var key := "water|" + kind
	if not _mats.has(key):
		var over: Dictionary = {
			"lake": { "color": "#0f2c33", "emissive": "#0d5a5a", "emissiveIntensity": 0.5, "anim": "lake" },
			"river": { "color": "#123a40", "emissive": "#0b3a3e", "emissiveIntensity": 0.25 },
			"bog": { "color": "#2c3022", "emissive": "#141c10", "emissiveIntensity": 0.15 },
		}.get(kind, {})
		_mats[key] = BhMat.make(BhMat.info(over), false, false, true, [])
		if kind == "bog":
			_bog_water(_mats[key])
	return _mats[key]


## The bog's water (user, 2026-12-04: "make the bog look more like water"): the game's own shader (its fog,
## dark rooms and cone of sight kept), and on it peat-dark water whose colour drifts in slow broad patches,
## a ripple run over it that catches the sun or the moon, and the sky caught in it in pale streaks where it
## lies flattest.
static func _bog_water(m: ShaderMaterial) -> void:
	var code: String = m.shader.code
	var parts := [
		["void fragment() {", """float bog_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float bog_sheen = 0.0;"""],
		["ALBEDO = base;", """	{
		vec2 q = world_p.xz;
		float t = TIME;
		float m = bog_noise(q * 0.15 + vec2(t * 0.012, t * 0.008)) * 0.6 + bog_noise(q * 0.5 - vec2(t * 0.01)) * 0.4;
		base *= mix(0.7, 1.3, m);
		vec2 r = q * 0.9 + vec2(t * 0.12, -t * 0.08);
		float h0 = bog_noise(r) + 0.5 * bog_noise(r * 2.3 + 7.0);
		float hx = bog_noise(r + vec2(0.08, 0.0)) + 0.5 * bog_noise((r + vec2(0.08, 0.0)) * 2.3 + 7.0);
		float hz = bog_noise(r + vec2(0.0, 0.08)) + 0.5 * bog_noise((r + vec2(0.0, 0.08)) * 2.3 + 7.0);
		vec3 tilt = (VIEW_MATRIX * vec4(h0 - hx, 0.0, h0 - hz, 0.0)).xyz * 1.1;
		n = normalize(n + tilt);
		NORMAL = n;
		bog_sheen = smoothstep(0.55, 0.85, bog_noise(q * 0.35 + vec2(-t * 0.02, t * 0.015))) * (0.6 + 0.4 * h0);
	}
	ALBEDO = base;"""],
		["EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity;",
			"EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity + bh_hemi_sky * bog_sheen * 0.045;"],
		["DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);",
			"""DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0), 40.0) * 0.012;"""],
		["specular_disabled", "specular_schlick_ggx"],
	]
	for pr: Array in parts:
		var old := String(pr[0]).replace("\\t", "\t").replace("\\n", "\n")
		if code.find(old) < 0:
			push_error("Grey._bog_water: no %s in the shader" % old.substr(0, 40))
			return
		code = code.replace(old, String(pr[1]))
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
