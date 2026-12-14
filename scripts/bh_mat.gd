class_name BhMat

static var _shaders := {}

const HEADER := """
global uniform vec2 bh_player_screen;
global uniform float bh_player_depth;
global uniform float bh_fade_radius;
global uniform vec2 bh_aim_screen;
global uniform float bh_aim_depth;
global uniform float bh_aim_radius;
global uniform int bh_fade_mode;
global uniform vec3 bh_cam_pos;
global uniform vec3 bh_fog_color;
global uniform float bh_fog_density;
global uniform float bh_fog_offset;
global uniform vec3 bh_hemi_sky;
global uniform vec3 bh_hemi_ground;
global uniform sampler2D bh_dark_map;
global uniform vec4 bh_dark_box;
global uniform vec4 bh_hunter;
global uniform vec2 bh_trail;
global uniform vec2 bh_face;     // where the hunter faces (x, z), for his cone of vision (Sight)
global uniform vec4 bh_cone;     // cos of the cone's half angle, the sense ring's radius, the dim outside, on
global uniform float bh_room_dim; // how bright a room he can't see into is drawn (Occlusion)
global uniform float bh_cut_y;   // the lift's ride (Lift): nothing above this is drawn...
global uniform float bh_floor_y; // ...nor below this
global uniform vec4 bh_ring;
global uniform vec4 bh_crash;
global uniform float bh_ring_pulse;
global uniform float bh_ring_floor;
global uniform float bh_ring_front;
global uniform vec4 bh_cold;
global uniform vec4 bh_fire;
global uniform vec4 bh_quake;    // a gravity wave through the ground (Heaven's Wrath): x, z of its centre, its
                                 // radius now, how high it heaves (0: none)

// Whether a cut piece stands between the hunter and the camera, which sits south-east of him (+x, +z).
// MapMeshes puts each piece's line in CUSTOM0: 1 a wall on x = y, 2 a wall on z = y, 3 a post at
// (y, z) (in front only if both its walls are), 0 or none: always. A whole wall goes one way, so
// nothing slides along it as he moves; one he stands in the doorway of still counts as in front.
bool bh_front(vec4 l) {
	const float GRACE = 0.4;
	if (l.x > 0.5 && l.x < 1.5) return l.y > bh_hunter.x - GRACE;
	if (l.x > 1.5 && l.x < 2.5) return l.y > bh_hunter.y - GRACE;
	if (l.x > 2.5) return l.y > bh_hunter.x - GRACE && l.z > bh_hunter.y - GRACE;
	return true;
}

// The dark map (Occlusion.paint): R how hidden a room is, G its top / 20 m, B a tree's fade, A whether
// he's been in it (its fog shows what's there only then).
vec4 bh_dark_at(vec3 p) {
	if (bh_dark_box.w < 0.5) return vec4(0.0);
	ivec2 sz = textureSize(bh_dark_map, 0);
	ivec2 c = ivec2(floor((p.xz - bh_dark_box.xy) * bh_dark_box.z));
	if (c.x < 0 || c.y < 0 || c.x >= sz.x || c.y >= sz.y) return vec4(0.0);
	return texelFetch(bh_dark_map, c, 0);
}

float bh_dark(vec4 dk, float y) {
	return y < dk.g * 20.0 ? dk.r : 0.0;
}

const float BH_RING_EDGE = 0.7;
const float BH_RING_SHIMMER = 0.06;
const float BH_COLD_FADE = 3.2;
const float BH_FIELD_OUT = 0.35;
const float BH_FIELD_GLOW = 0.13;
const float BH_PULSE_W = 0.6;
const float BH_PULSE_GLOW = 0.34;
const float BH_FIELD_REACH = 6.0;
const float BH_FIELD_UP = 1.0;
const float BH_FIELD_HIGH = 0.12;
const vec3 BH_FIELD = vec3(0.62, 0.95, 0.82);
const float BH_FRONT_AHEAD = 0.25;
const float BH_FRONT_WAKE = 1.5;
const vec3 BH_FRONT = vec3(0.34, 0.78, 0.66);

float bh_shimmer(vec3 p) {
	float a = TAU * bh_ring_pulse;
	return BH_RING_SHIMMER * (sin(p.x * 1.7 + p.y * 1.1 + a) * sin(p.z * 1.3 - p.y * 0.9 - a) + 0.5 * sin((p.x - p.z) * 2.9 + 2.0 * a));
}

float bh_in_ring(vec3 p) {
	float s = bh_shimmer(p);
	float near = 1.0 - smoothstep(bh_ring.z - BH_RING_EDGE, bh_ring.z + BH_RING_EDGE, distance(p.xz, bh_ring.xy) + s);
	float fell = bh_crash.z > 0.0 ? 1.0 - smoothstep(bh_crash.z - BH_RING_EDGE, bh_crash.z + BH_RING_EDGE, distance(p.xz, bh_crash.xy) + s) : 0.0;
	return max(near, fell);
}

float bh_hash(vec2 frag) {
	return fract(sin(dot(floor(frag), vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 bh_cast(vec3 c, float k) {
	return mix(c, dot(c, vec3(0.2126, 0.7152, 0.0722)) * bh_cold.rgb, k);
}

float bh_cold_at(vec3 p) {
	float near = 1.0 - smoothstep(bh_ring.z - BH_COLD_FADE, bh_ring.z + BH_RING_EDGE, distance(p.xz, bh_ring.xy));
	float fell = bh_crash.z > 0.0 ? 1.0 - smoothstep(bh_crash.z - BH_COLD_FADE, bh_crash.z + BH_RING_EDGE, distance(p.xz, bh_crash.xy)) : 0.0;
	return bh_cold.a * max(near, fell);
}

bool bh_era_drawn(vec2 era, vec3 p, float d, bool shadow_pass) {
	if (era.x + era.y > 1.5) return true;
	float inside = bh_ring.w > 0.0 ? bh_in_ring(p) : 0.0;
	bool in_ring = shadow_pass ? inside > 0.5 : d < inside;
	return (in_ring ? era.x : era.y) > 0.5;
}

vec3 bh_field(vec3 p) {
	float d = distance(p.xz, bh_ring.xy);
	float r = bh_ring.z;
	float reach = clamp(r, 0.0, BH_FIELD_REACH);
	float fill = 1.0 - smoothstep(0.0, reach + BH_FIELD_OUT, d);
	float f = bh_ring_pulse;
	float front = f * reach;
	float wave = exp(-pow((d - front) / BH_PULSE_W, 2.0)) * smoothstep(0.0, 0.08, f) * fill;
	float low = mix(1.0, BH_FIELD_HIGH, smoothstep(0.0, BH_FIELD_UP, p.y - bh_ring_floor));
	float past = d - r;
	float lip = bh_ring_front * (past > 0.0 ? exp(-pow(past / BH_FRONT_AHEAD, 2.0)) : exp(past / BH_FRONT_WAKE));
	return BH_FIELD * bh_ring.w * low * (BH_FIELD_GLOW * fill + BH_PULSE_GLOW * wave) + BH_FRONT * lip;
}

"""

const BODY := """
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform float emissive_intensity = 1.0;
uniform float opacity = 1.0;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
#ifdef CUT
// per mesh, so each building lowers on its own (Occlusion.cut_for)
instance uniform float cut_h = 1000.0;
varying flat vec4 cut_line;
#endif

// line of sight (Sight): an unseen zombie, and the arrows in it, dissolve out (1 drawn, 0 gone)
instance uniform float bh_seen = 1.0;
instance uniform vec2 bh_era = vec2(1.0);

varying vec3 world_p;
varying float in_past;
#ifdef FLAME
instance uniform float bh_tainted = 0.0;
varying vec4 flame;
#endif
#ifdef COALS
varying float soaked;
varying flat float kindled;
#endif
#ifdef SMOKE
varying float puff;
#endif
#ifdef PANE
varying flat vec4 wick;
varying flat float kindled;
#endif

void vertex() {
#ifdef FLAME
	{
		float u = UV.x;
		float home = bh_seed(MODEL_MATRIX[3].xz);
		float seed = CUSTOM0.z + home;
		float tall = CUSTOM0.w;
		float t = bh_fire.x * 1.15 + seed * 17.0;
		float wet = bh_fire.w * UV2.x;
		float burn = bh_flicker(UV2.y + home, wet);
		vec2 off = VERTEX.xz - CUSTOM0.xy;
		float foot_y = VERTEX.y - u * tall;
		float lick = step(1.5, UV.y);
		float c = fract(t * 0.8);
		float leap = 1.0 + 0.3 * burn + 0.2 * sin(t * 6.1) + 0.12 * sin(t * 11.3 + 1.0);
		float bulge = 1.0 + 0.28 * sin(t * 9.0 - u * 6.0) * u;
		leap = mix(leap, 1.0, lick);
		float shrink = mix(1.0, smoothstep(0.0, 0.18, c) * (1.0 - c), lick);
		float small = 1.0 - smoothstep(0.12, 0.25, tall * length(MODEL_MATRIX[1].xyz));
		leap = max(leap, 0.62) * mix(1.0, mix(0.6, 0.85, small), wet);
		shrink *= mix(1.0, 0.85, wet);
		VERTEX.y = foot_y + u * tall * leap * shrink + lick * c * tall * 3.6;
		VERTEX.xz = CUSTOM0.xy + off * bulge * shrink;
		float rise = u * u * tall * leap + lick * c * tall * 1.6;
		vec2 sway = 0.2 * vec2(sin(t * 4.7 - u * 3.6), sin(t * 3.9 + 2.0 - u * 3.1));
		VERTEX.xz += rise * (sway + bh_fire.yz * UV2.x);
		flame = vec4(u, fract(UV.y), lick * c, wet);
	}
#endif
#ifdef COALS
	soaked = bh_fire.w * UV2.x;
	kindled = UV2.y;
#endif
#ifdef SMOKE
	{
		float seed = CUSTOM0.z;
		float wet = bh_fire.w * UV2.x;
		float c = fract(bh_fire.x * 0.17 + seed);
		float amount = mix(0.3, 1.05, smoothstep(0.0, 0.8, wet));
		float size = mix(0.09, mix(0.3, 0.6, wet), pow(c, 0.7)) * (0.75 + 0.5 * fract(seed * 7.3));
		float lean = c * c;
		vec3 foot = vec3(CUSTOM0.x, CUSTOM0.w, CUSTOM0.y);
		vec3 rel = VERTEX - foot;
		foot.y += 3.4 * (1.0 - pow(1.0 - c, 1.6));
		foot.xz += lean * (vec2(0.45, 0.12) + bh_fire.yz * 4.0) + 0.16 * c * vec2(sin(bh_fire.x * 0.9 + seed * 20.0), cos(bh_fire.x * 0.7 + seed * 31.0));
		NORMAL = normalize(rel);
		VERTEX = foot + rel * size;
		puff = smoothstep(0.0, 0.14, c) * pow(1.0 - c, 1.1) * mix(0.3, 0.85, wet) * smoothstep(UV.x - 0.06, UV.x + 0.06, amount);
	}
#endif
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the ground (and what lies flat on it) heaves in a ring running out from a gravity wave, a trough behind
	// it; standing things don't move
	if (bh_quake.w > 0.001 && world_p.y < 0.08 && NORMAL.y > 0.9) {
		float x = distance(world_p.xz, bh_quake.xy) - bh_quake.z;
		float lift = bh_quake.w * (exp(-x * x / 2.2) - 0.5 * exp(-(x + 2.0) * (x + 2.0) / 1.5));
		VERTEX.y += lift;
		world_p.y += lift;
	}
#ifdef BEND
	float stem = max(world_p.y, 0.0);
	vec2 now = world_p.xz - bh_hunter.xy;
	vec2 then = world_p.xz - bh_trail;
	vec2 push = normalize(now + vec2(1e-4, 0.0)) * (1.0 - smoothstep(0.25, 1.2, length(now)))
		+ normalize(then + vec2(1e-4, 0.0)) * (1.0 - smoothstep(0.25, 1.2, length(then)));
	push = push / max(1.0, length(push)) * 0.85;
	push += vec2(sin(TIME * 1.7 + world_p.x * 0.7 + world_p.z * 0.4), sin(TIME * 1.3 + world_p.z * 0.6 - world_p.x * 0.3)) * 0.07;
	vec2 shift = push * stem * min(stem, 1.0);
	float sink = dot(shift, shift) * 0.45 / max(stem, 0.05);
	VERTEX.xz += shift;
	VERTEX.y -= sink;
	world_p.xz += shift;
	world_p.y -= sink;
#endif
#ifdef PANE
	wick = CUSTOM0;
	kindled = UV2.y;
#endif
#ifdef CUT
	cut_line = CUSTOM0;
#endif
}

void fragment() {
	// the shadow pass renders from the light: no dither, no cut there (Three's depth pass has neither)
	bool shadow_pass = distance(CAMERA_POSITION_WORLD, bh_cam_pos) > 0.05;
	float depth = -VERTEX.z;
	vec4 dk = shadow_pass ? vec4(0.0) : bh_dark_at(world_p);
	if (!shadow_pass && (world_p.y > bh_cut_y || world_p.y < bh_floor_y)) discard;
	// in a hidden room he's never been in (the dark map's A), what's in it isn't drawn, nor its shadow; it
	// dissolves as the room hides (user, 2026-12-02: "don't render them unless we've been in the room")
	float role = COLOR.a;   // MapMeshes: 1 the building itself, 0.5 its floor, 0.25 what's in it
	if (role < 0.4) {
		vec4 dc = shadow_pass ? bh_dark_at(world_p) : dk;
		float dd = bh_dark(dc, world_p.y);
		if (dd > 0.0 && dc.a < 0.5) {
			float hs = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (shadow_pass ? dd > 0.5 : hs < dd) discard;
		}
	}
	if (bh_seen < 1.0) {   // its shadow too, or a shadow would give it away
		float ds = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
		if (ds > bh_seen) discard;
	}
	if (!bh_era_drawn(bh_era, world_p, bh_hash(FRAGCOORD.xy), shadow_pass)) discard;
#ifdef CUT
	// a lowered building drops the walls in front of the hunter to cut_h, each wall whole (a cut along
	// a line through him slid along the walls as he moved, which the user found distracting); the
	// walls behind him stay up, so the room still reads
	float ch = bh_front(cut_line) ? cut_h : 1000.0;
	if (!shadow_pass && world_p.y > ch) discard;
	// a building wall's own ends never show (MapBuilder._wall: posts and trims cover them, or they meet the
	// next piece flush inside it); down through a lowered wall's open top those flush ends z-fought, specks
	// blinking along its foot as the camera moved (user, 2026-12-02). So once it's lowered they're left out
	if (!shadow_pass && ch < 999.0 && cut_line.w > 0.5 && cut_line.x > 0.5 && cut_line.x < 2.5) {
		vec3 fn = cross(dFdx(world_p), dFdy(world_p));
		if (abs(cut_line.x < 1.5 ? fn.z : fn.x) > 0.9 * length(fn)) discard;
	}
#endif
#ifdef CUT_CAP
	// single-sided walls draw both sides only so a sliced wall shows its inside (and the end of a
	// wall cut part-way along); anywhere else a back face would fight with the faces flush in front of
	// it (and shadows stay one-sided as before)
	if (!FRONT_FACING && (shadow_pass || world_p.y < ch - 0.6)) discard;
#endif
#ifdef TREE
	if (dk.b > 0.0) {
		int qy = int(FRAGCOORD.y) & 3;
		int qx = (int(FRAGCOORD.x) & 3) ^ qy;
		float d = (float((qx & 1) * 8 + (qy & 1) * 4 + ((qx >> 1) & 1) * 2 + ((qy >> 1) & 1)) + 0.5) / 16.0;
		if (d > 1.0 - 0.8 * dk.b) discard;
	}
#endif
#ifdef FADE
	// fade mode 0: off; 1: clean see-through circle; 2: the web game's dither
	if (!shadow_pass && bh_fade_mode == 1) {
		if (depth < bh_player_depth - 1.0 && length(FRAGCOORD.xy - bh_player_screen) / bh_fade_radius < 0.7) discard;
	} else if (!shadow_pass && bh_fade_mode == 2) {
		float keep = 1.0;
		if (depth < bh_player_depth - 1.0)
			keep = smoothstep(0.45, 1.0, length(FRAGCOORD.xy - bh_player_screen) / bh_fade_radius);
#ifdef FADE_AIM
		if (depth < bh_aim_depth - 1.0)
			keep = min(keep, smoothstep(0.3, 1.0, length(FRAGCOORD.xy - bh_aim_screen) / bh_aim_radius));
#endif
		if (keep < 1.0) {
			float d = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (d > keep) discard;
		}
	}
#endif
	vec3 base = albedo;
	float a = opacity;
#ifdef VC
	base *= COLOR.rgb;
#endif
#ifdef MAP
	vec4 t = texture(tex, vec2(UV.x, 1.0 - UV.y));
	base *= t.rgb;
	a *= t.a;
#endif
	// and the building itself plain: one wall colour, no seams, trims or frames to read (user: "like generic
	// walls though no detail")
	float dark = bh_dark(dk, world_p.y);
	if (dark > 0.0 && dk.a < 0.5 && role > 0.9) {
		base = mix(base, vec3(0.43, 0.415, 0.385), dark);
	}
	vec3 n = NORMAL;
#ifdef FLAT
	n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) n = -n;
	NORMAL = n;
#endif
	ALBEDO = base;
#ifdef LIT
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float w = 0.5 * dot(n, up) + 0.5;
	EMISSION = base * mix(bh_hemi_ground, bh_hemi_sky, w) / PI + emissive * emissive_intensity;
#endif
#ifdef FLAME
	{
		float k = clamp(flame.x * 1.15 + flame.z * 0.9 - flame.y * 0.55 + 0.26 + 0.16 * flame.w, 0.0, 1.0);
		vec3 hot = mix(vec3(1.0, 0.8, 0.4), vec3(1.0, 0.144, 0.051), bh_tainted);
		vec3 mid = mix(vec3(1.0, 0.42, 0.06), vec3(0.63, 0.012, 0.005), bh_tainted);
		vec3 low = mix(vec3(0.75, 0.11, 0.012), vec3(0.3, 0.004, 0.002), bh_tainted);
		vec3 c = k < 0.45 ? mix(hot, mid, k / 0.45) : mix(mid, low, (k - 0.45) / 0.55);
		float facet = 0.82 + 0.3 * abs(n.x);
		ALBEDO = vec3(0.0);
		EMISSION = c * facet * mix(1.25, 0.95, flame.w);
	}
#endif
#ifdef PANE
	{
		float burn = bh_flicker(kindled, 0.0);
		vec3 at = vec3(wick.x, wick.y + wick.w * 0.36, wick.z);
		vec3 ray = -normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
		vec3 rel = at - world_p;
		vec3 miss = rel - ray * dot(rel, ray);
		miss.y *= 0.55;
		miss.x += 0.01 * sin(bh_fire.x * 6.0 + kindled * TAU);
		float d = length(miss) / (wick.w * (0.5 + 0.1 * burn));
		vec3 c = mix(vec3(1.0, 0.82, 0.45), vec3(1.0, 0.42, 0.09), smoothstep(0.12, 0.6, d));
		c = mix(c, vec3(0.62, 0.17, 0.025), smoothstep(0.55, 1.25, d));
		ALBEDO = vec3(0.0);
		EMISSION = c * (1.1 + 0.12 * burn);
	}
#endif
#ifdef COALS
	{
		vec2 q = floor(world_p.xz * 14.0);
		float h = fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
		float breath = 0.5 + 0.5 * sin(bh_fire.x * (0.7 + h * 1.6) + h * 40.0);
		float heat = clamp(breath * (0.35 + 0.65 * h) + 0.12 * bh_flicker(kindled, soaked), 0.0, 1.0) * (1.0 - 0.55 * soaked);
		ALBEDO = vec3(0.02);
		EMISSION = mix(vec3(0.12, 0.015, 0.004), vec3(1.15, 0.34, 0.05), heat);
	}
#endif
#ifdef SMOKE
	a *= puff * pow(max(dot(n, VIEW), 0.0), 1.3);
#endif
#ifdef ALPHA_ON
	ALPHA = a;
#endif
#ifdef FOG_ON
	float fd = max(depth - bh_fog_offset, 0.0);
	FOG = vec4(bh_fog_color, 1.0 - exp(-bh_fog_density * bh_fog_density * fd * fd));
#endif
#ifdef CUT
	// inside of a sliced wall: flat dark, like looking down into masonry
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.00654, 0.00604, 0.00544);
#ifdef FOG_ON
		FOG = vec4(0.0);
#endif
	}
#endif
	// a room the hunter can't see into: just darker, not black (user, 2026-12-02, after black and then a
	// few fogs: "lets just have it be dark in there, but not black - simple")
	if (dark > 0.0) {
		float dim = mix(1.0, bh_room_dim, dark);
		ALBEDO *= dim;
#ifdef LIT
		EMISSION *= dim;
#endif
	}
	// outside his cone of vision (and its ring round him) everything is drawn a little darker, the edge soft
	if (!shadow_pass && bh_cone.w > 0.5) {
		vec2 v = world_p.xz - bh_hunter.xy;
		float dist = length(v);
		float cone = smoothstep(bh_cone.x - 0.1, bh_cone.x + 0.1, dot(v, bh_face) / max(dist, 1e-4));
		float ring = 1.0 - smoothstep(bh_cone.y - 0.4, bh_cone.y + 0.4, dist);
		float k = mix(bh_cone.z, 1.0, max(cone, ring));
		ALBEDO *= k;
#ifdef LIT
		EMISSION *= k;
#endif
	}
	in_past = 0.0;
	if (!shadow_pass && bh_ring.w > 0.0) {
#ifndef BURNS
		in_past = bh_cold_at(world_p);
		ALBEDO = bh_cast(ALBEDO, in_past);
#ifdef LIT
		EMISSION = bh_cast(EMISSION, in_past);
#endif
#endif
		vec3 field = bh_field(world_p);
#ifdef LIT
		EMISSION += field;
#else
		ALBEDO += field;
#endif
	}
}
"""

const LIGHT := """
void light() {
	// Three: directDiffuse += albedo/π · colour·intensity · NdotL · attenuation; Godot's LIGHT_COLOR carries an extra π
	DIFFUSE_LIGHT += bh_cast(LIGHT_COLOR, in_past) * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / (PI * PI);
}
"""


static func shader_for(info: Dictionary, vc: bool, uv: bool, recv: bool, occl := "") -> Shader:
	var lit: bool = info.kind != "basic"
	var alpha: bool = info.transparent or info.blend == "add"
	var defs := PackedStringArray()
	var modes := PackedStringArray()
	if lit:
		defs.append("LIT")
		modes.append("ambient_light_disabled")
		modes.append("specular_disabled")
	else:
		modes.append("unshaded")
	if info.flat:
		defs.append("FLAT")
	if info.get("bend", false):
		defs.append("BEND")
	var burn := String(info.get("burn", ""))
	if burn != "":
		defs.append(burn)
		defs.append("BURNS")
	if vc:
		defs.append("VC")
	if uv and info.map >= 0:
		defs.append("MAP")
	if alpha:
		defs.append("ALPHA_ON")
		modes.append("blend_add" if info.blend == "add" else "blend_mix")
		modes.append("depth_draw_always" if info.depthWrite else "depth_draw_never")
	if not info.depthTest:
		modes.append("depth_test_disabled")
	if info.fog:
		defs.append("FOG_ON")
	else:
		modes.append("fog_disabled")
	if info.fade != "":
		defs.append("FADE")
		if info.fade == "aim":
			defs.append("FADE_AIM")
	var cut: bool = info.cut != "" or occl == "cut"
	if cut:
		defs.append("CUT")
	if occl == "tree":
		defs.append("TREE")
	if cut and info.side == "front":
		defs.append("CUT_CAP")
	if cut and info.side != "back":
		modes.append("cull_disabled")
	else:
		match info.side:
			"double":
				modes.append("cull_disabled")
			"back":
				modes.append("cull_front")
	if not recv:
		modes.append("shadows_disabled")
	var key := ",".join(defs) + "|" + ",".join(modes)
	if _shaders.has(key):
		return _shaders[key]
	var code := "shader_type spatial;\nrender_mode " + ", ".join(modes) + ";\n"
	for d in defs:
		code += "#define " + d + "\n"
	code += HEADER + (Burn.glsl() if burn != "" else "") + BODY + (LIGHT if lit else "")
	var sh := Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh


static func info(over: Dictionary) -> Dictionary:
	var d := { "kind": "lambert", "color": "#ffffff", "emissive": "#000000", "emissiveIntensity": 0.0, "opacity": 1.0,
		"transparent": false, "blend": "normal", "flat": true, "map": -1, "depthWrite": true, "depthTest": true,
		"fog": true, "fade": "", "cut": "", "side": "front", "anim": "", "bend": false }
	d.merge(over, true)
	return d


static func make(info: Dictionary, vc: bool, uv: bool, recv: bool, textures: Array, occl := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader_for(info, vc, uv, recv, occl)
	m.set_shader_parameter("albedo", Color.html(info.color))
	m.set_shader_parameter("emissive", Color.html(info.emissive))
	m.set_shader_parameter("emissive_intensity", float(info.emissiveIntensity))
	m.set_shader_parameter("opacity", float(info.opacity))
	if uv and info.map >= 0:
		m.set_shader_parameter("tex", textures[int(info.map)])
	return m


static var _sprite_shaders := {}

static func sprite(s: Dictionary, textures: Array) -> ShaderMaterial:
	var modes := PackedStringArray(["unshaded", "skip_vertex_transform", "cull_disabled", "shadows_disabled"])
	modes.append("blend_add" if s.blend == "add" else "blend_mix")
	modes.append("depth_draw_always" if s.depthWrite else "depth_draw_never")
	if not s.depthTest:
		modes.append("depth_test_disabled")
	if not s.fog:
		modes.append("fog_disabled")
	var key := ",".join(modes)
	if not _sprite_shaders.has(key):
		var code := "shader_type spatial;\nrender_mode " + ", ".join(modes) + ";\n" + HEADER + """
uniform vec3 color : source_color = vec3(1.0);
uniform float opacity = 1.0;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 scale = vec2(1.0);
uniform float rot = 0.0;
uniform vec2 center = vec2(0.5);
uniform bool use_fog = true;
void vertex() {
	vec2 p = (VERTEX.xy - (center - vec2(0.5))) * scale;
	float c = cos(rot), s = sin(rot);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	vec4 mv = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	VERTEX = mv.xyz + vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = color * t.rgb;
	ALPHA = opacity * t.a;
	vec3 wp = MODEL_MATRIX[3].xyz;
	vec4 sdk = bh_dark_at(wp);
	ALBEDO *= 1.0 - bh_dark(sdk, wp.y) * (sdk.a < 0.5 ? 1.0 : 1.0 - bh_room_dim);   // never been in: gone
	if (use_fog) {
		float fd = max(-VERTEX.z - bh_fog_offset, 0.0);
		FOG = vec4(bh_fog_color, 1.0 - exp(-bh_fog_density * bh_fog_density * fd * fd));
	}
}
"""
		var sh := Shader.new()
		sh.code = code
		_sprite_shaders[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _sprite_shaders[key]
	m.set_shader_parameter("color", Color.html(s.color))
	m.set_shader_parameter("opacity", float(s.opacity))
	m.set_shader_parameter("scale", Vector2(s.scale[0], s.scale[1]))
	m.set_shader_parameter("rot", float(s.rotation))
	m.set_shader_parameter("center", Vector2(s.center[0], s.center[1]))
	m.set_shader_parameter("use_fog", bool(s.fog))
	if int(s.tex) >= 0:
		m.set_shader_parameter("tex", textures[int(s.tex)])
	return m
