class_name Lens
extends CanvasLayer

const LAYER := -1
const ORDER := ["film", "etched", "tintype", "off"]
const ENV_KEYS := ["glow", "glow_threshold"]
const NEUTRAL := {
	"glow": 0.0, "glow_threshold": 1.0,
	"exposure": 1.0, "black": 0.0, "contrast": 0.0, "saturation": 1.0,
	"shadows": Color(0.5, 0.5, 0.5), "highlights": Color(0.5, 0.5, 0.5), "split": 0.0,
	"ink": 0.0, "ink_edge": Vector2(0.1, 0.3), "ink_color": Color(0, 0, 0), "hatch": 0.0, "paper": 0.0,
	"duotone": 0.0, "duo_dark": Color(0, 0, 0), "duo_light": Color(1, 1, 1), "keep": Vector2(0.3, 0.5),
	"fringe": 0.0, "vignette": 0.0, "vignette_color": Color(0, 0, 0), "grain": 0.0,
}
const PRESETS := {
	"off": {},
	"film": {
		"base": { "glow": 0.7, "glow_threshold": 0.75, "black": 0.05, "contrast": 0.55, "saturation": 1.08,
			"shadows": Color("#1d4a58"), "highlights": Color("#ffc08a"), "split": 0.3, "fringe": 0.7,
			"vignette": 0.45, "vignette_color": Color("#0a0608"), "grain": 0.035 },
		"day": { "glow": 0.5, "glow_threshold": 1.05, "exposure": 1.02, "split": 0.2, "saturation": 1.04 },
		"night": { "glow": 1.1, "glow_threshold": 0.45, "saturation": 0.95, "shadows": Color("#1a2c5c"),
			"highlights": Color("#f0b880"), "split": 0.45, "vignette": 0.5, "grain": 0.045, "exposure": 1.3,
			"black": 0.0, "contrast": 0.15 },
	},
	"etched": {
		"base": { "glow": 0.45, "glow_threshold": 0.8, "black": 0.06, "contrast": 0.45, "saturation": 0.8,
			"shadows": Color("#2a4656"), "highlights": Color("#efcf9c"), "split": 0.28,
			"ink": 0.85, "ink_edge": Vector2(0.09, 0.26), "ink_color": Color("#17120e"), "hatch": 0.3, "paper": 0.07,
			"vignette": 0.35, "vignette_color": Color("#120c08") },
		"day": { "glow_threshold": 1.05 },
		"night": { "glow": 0.9, "glow_threshold": 0.45, "ink": 0.7, "ink_edge": Vector2(0.06, 0.2),
			"ink_color": Color("#03050a"), "hatch": 0.0, "shadows": Color("#1c2c4c"), "split": 0.4, "vignette": 0.45,
			"exposure": 1.3, "black": 0.0, "contrast": 0.15 },
	},
	"tintype": {
		"base": { "glow": 0.6, "glow_threshold": 0.8, "black": 0.05, "contrast": 0.4,
			"duotone": 0.88, "duo_dark": Color("#1a1510"), "duo_light": Color("#ece0c6"), "keep": Vector2(0.22, 0.42),
			"vignette": 0.7, "vignette_color": Color("#0c0906"), "grain": 0.025 },
		"day": { "glow_threshold": 1.05 },
		"night": { "glow": 1.0, "glow_threshold": 0.45, "duo_dark": Color("#04070d"), "duo_light": Color("#a8bcd8"),
			"vignette": 0.8, "exposure": 1.15 },
	},
}
const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 anchor;
uniform float exposure;
uniform float black;
uniform float contrast;
uniform float saturation;
uniform vec3 shadows;
uniform vec3 highlights;
uniform float split;
uniform float ink;
uniform vec2 ink_edge;
uniform vec3 ink_color;
uniform float hatch;
uniform float paper;
uniform float duotone;
uniform vec3 duo_dark;
uniform vec3 duo_light;
uniform vec2 keep;
uniform float fringe;
uniform float vignette;
uniform vec3 vignette_color;
uniform float grain;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float edge(vec2 uv, vec2 px) {
	float tl = luma(textureLod(screen, uv + vec2(-px.x, -px.y), 0.0).rgb);
	float t = luma(textureLod(screen, uv + vec2(0.0, -px.y), 0.0).rgb);
	float tr = luma(textureLod(screen, uv + vec2(px.x, -px.y), 0.0).rgb);
	float l = luma(textureLod(screen, uv + vec2(-px.x, 0.0), 0.0).rgb);
	float r = luma(textureLod(screen, uv + vec2(px.x, 0.0), 0.0).rgb);
	float bl = luma(textureLod(screen, uv + vec2(-px.x, px.y), 0.0).rgb);
	float b = luma(textureLod(screen, uv + vec2(0.0, px.y), 0.0).rgb);
	float br = luma(textureLod(screen, uv + vec2(px.x, px.y), 0.0).rgb);
	float gx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl);
	float gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
	return length(vec2(gx, gy)) / sqrt(0.25 * (tl + tr + bl + br) + 0.04);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 d = uv - 0.5;
	float r2 = dot(d, d) * 2.0;
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	if (fringe > 0.0) {
		vec2 o = d * r2 * fringe * 0.006;
		c.r = textureLod(screen, uv + o, 0.0).r;
		c.b = textureLod(screen, uv - o, 0.0).b;
	}
	float e = ink > 0.0 ? smoothstep(ink_edge.x, ink_edge.y, edge(uv, px)) * ink : 0.0;
	float chroma = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	c = max(c * exposure - black, 0.0) / (1.0 - black);
	float l = luma(c);
	c = mix(vec3(l), c, saturation);
	c = mix(c, mix(duo_dark, duo_light, l), duotone * (1.0 - smoothstep(keep.x, keep.y, chroma)));
	c += (shadows - luma(shadows)) * split * (1.0 - l) + (highlights - luma(highlights)) * split * l;
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
	vec2 w = FRAGCOORD.xy - anchor;
	float lines = smoothstep(0.35, 0.0, abs(fract((w.x + w.y) / 4.0) - 0.5) - 0.2);
	e = max(e, hatch * lines * smoothstep(0.32, 0.08, l));
	c = mix(c, ink_color, e);
	c *= 1.0 - paper * noise(w / 3.0) - 0.5 * paper * noise(w / 23.0);
	c = mix(c, vignette_color, vignette * smoothstep(0.15, 1.0, r2));
	float g = hash(FRAGCOORD.xy + fract(floor(TIME * 24.0) * vec2(0.6180, 0.4142)) * 512.0) - 0.5;
	c += g * grain * (0.35 + 2.6 * l * (1.0 - l));
	COLOR = vec4(c, 1.0);
}
"""

var current := "off"
var env: Environment
var cam: Camera3D
var daylight: Daylight
var weather: Weather
var mat := ShaderMaterial.new()
var _rect := ColorRect.new()
var _applied_t := -1.0


func _init() -> void:
	name = "Lens"
	layer = LAYER
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	_rect.material = mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func setup(environment: Environment, camera: Camera3D, light: Daylight, preset: String) -> Lens:
	env = environment
	cam = camera
	daylight = light
	use(preset)
	return self


func use(preset: String) -> void:
	current = preset if PRESETS.has(preset) else ORDER[0]
	_applied_t = -1.0
	_rect.visible = current != "off"
	env.glow_enabled = current != "off"
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_bloom = 0.0
	_apply()


func cycle() -> void:
	use(ORDER[(ORDER.find(current) + 1) % ORDER.size()])


static func look(preset: String, t: float) -> Dictionary:
	var p: Dictionary = PRESETS[preset]
	var base := NEUTRAL.merged(p.get("base", {}), true)
	var s := Daylight.span(t)
	var a := base.merged(p.get(s[0], {}), true)
	var b := base.merged(p.get(s[1], {}), true)
	var out := {}
	for key: String in base:
		out[key] = lerp(a[key], b[key], float(s[2]))
	return out


func _process(_dt: float) -> void:
	if current == "off":
		return
	mat.set_shader_parameter("anchor", cam.unproject_position(Vector3.ZERO) if cam else Vector2.ZERO)
	_apply()


func _apply() -> void:
	var t := lerpf(daylight.t if daylight else 1.0, 1.0, weather.under if weather else 0.0)
	if current == "off" or t == _applied_t:
		return
	_applied_t = t
	var lk := look(current, t)
	env.glow_intensity = float(lk.glow)
	env.glow_hdr_threshold = float(lk.glow_threshold)
	for key: String in lk:
		if not ENV_KEYS.has(key):
			mat.set_shader_parameter(key, lk[key])
