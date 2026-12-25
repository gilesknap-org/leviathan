shader_type spatial;
// The Cisterns' own rock: world/shaders/rock.gdshader plus the tide (wet below high water, a bright line where the
// water stands, light left behind as it falls), and points of light on roofs like glow-worms.
// UV on floors: y nearness to the foot of a wall.
// Vertex colour: R wetness, G flesh, B amber or mineral seam, A up to 0.72 openness (cavity), above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;

global uniform float pulse;
global uniform float breath;
global uniform float tide;

group_uniforms rock;
#include "res://world/shaders/stone.gdshaderinc"
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float ground_scale = 0.36;
uniform vec3 ground_tint : source_color = vec3(0.72, 0.70, 0.68);
uniform float brightness = 1.7;
uniform float contrast = 1.0;
uniform float relief = 1.25;
uniform float rain = 0.0;
uniform float wet_bias = 0.0;
group_uniforms seam;
uniform vec3 seam_color : source_color = vec3(1.0, 0.36, 0.06);
uniform float seam_glow = 0.9;
group_uniforms flesh;
uniform sampler2D flesh_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flesh_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float flesh_scale = 0.30;
uniform vec3 flesh_tint : source_color = vec3(0.92, 0.80, 0.78);
uniform vec3 vein_glow : source_color = vec3(1.0, 0.22, 0.12);
uniform float vein_energy = 0.10;
uniform float breathe = 0.05;
uniform float flesh_bias = 0.0;

group_uniforms tide;
const int POOLS = 8;
uniform vec4 pool[POOLS];		// centre x, z and radii of each pool's ellipse
uniform float pool_y[POOLS];
uniform float tide_reach = 1.25;
uniform float ebb = 0.0;		// 1 while the water falls
uniform vec3 tide_glow : source_color = vec3(0.10, 0.72, 1.0);
uniform vec3 worm_glow : source_color = vec3(0.16, 0.80, 1.0);
uniform float worm_energy = 5.0;
uniform float worms = 1.0;

varying vec3 wpos;
varying vec3 wnormal;
varying flat vec3 near;		// centre and height of the nearest pool
varying flat vec2 radii;

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Little lamps on the surface: one candidate to each cell of space.
float points(vec3 p, float scale, float density, float size) {
	vec3 q = p * scale, c = floor(q); vec3 h = hash3(c);
	if (h.x > density) return 0.0;
	vec3 at = c + 0.25 + 0.5 * hash3(c + 17.0);
	float d = length(q - at) / scale;
	return smoothstep(size, size * 0.25, d) * (0.45 + 0.55 * h.y) * (0.75 + 0.25 * sin(TIME * (0.3 + h.z) + h.y * 40.0));
}

// stone_face for walls so far off that only its largest layer can be made out, at half the reads.
vec3 stone_far(Planes pl, vec3 n, vec4 macro, vec4 mid, float strength, out vec3 wn, out vec2 rh) {
	wn = sample_nrh(cliff_nrh, pl, cliff_scale, n, strength * 1.25, rh);
	vec3 cliff = sample_color(cliff_albedo, pl, cliff_scale).rgb;
	vec3 tone = cliff / max(dot(cliff, vec3(0.333)), 0.02);
	return textureLod(wall_albedo, vec2(0.5), 9.0).rgb * mix(vec3(1.0), tone, 0.75) * mix(0.55, 1.30, smoothstep(0.05, 0.75, rh.y))
		* mix(wall_tint, band_tint, smoothstep(0.38, 0.66, macro.y * 0.7 + mid.z * 0.3)) * mix(0.80, 1.22, macro.x);
}

void vertex() {
	float f = clamp(COLOR.g + flesh_bias, 0.0, 1.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Found here once, or every pixel would go through all the pools
	float least = 1e9;
	for (int i = 0; i < POOLS; i++) {
		vec3 e = vec3((wpos.xz - pool[i].xy) / max(pool[i].zw, vec2(0.01)), (wpos.y - pool_y[i]) / 3.0);
		float d = dot(e, e);
		if (d < least) { least = d; near = vec3(pool[i].x, pool_y[i], pool[i].y); radii = max(pool[i].zw, vec2(0.01)); }
	}
	if (f > 0.05) {
		float phase = sin(dot(wpos, vec3(0.21, 0.13, 0.17)));
		VERTEX += NORMAL * f * breathe * (breath * (0.75 + 0.25 * phase) + pulse * 0.35);
	}
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 dx = dFdx(wpos), dy = dFdy(wpos);
	Planes pl = planes(wpos, n, dx, dy);
	vec4 mask = COLOR;
	vec4 macro = sample_noise(noise, pl, 0.021);
	vec4 mid = sample_noise(noise, pl, 0.17);
	float flesh = clamp(mask.g + flesh_bias, 0.0, 1.0);
	float away = length(wpos - CAMERA_POSITION_WORLD);
	float ground = smoothstep(0.55, 0.82, n.y + (mid.x - 0.5) * 0.35);

	float bed = 0.0, foot = 0.0, loose = 0.0;
	if (ground > 0.02) {
		// Broken stone, with the bedrock showing through in small patches
		foot = clamp(UV.y + (mid.y - 0.5) * 0.5, 0.0, 1.0);
		bed = smoothstep(0.74, 0.82, texture(noise, wpos.xz * 0.070 + 0.37).x + (mid.w - 0.5) * 0.25 - foot * 0.08);
	}

	vec3 albedo = vec3(0.1); vec3 wn = n; vec2 rh = vec2(0.8, 0.5);
	if (ground < 0.97 || bed > 0.25) {
		float far = smoothstep(22.0, 27.0, away);
		if (far < 1.0) albedo = stone_face(pl, n, macro, mid, away, relief, wn, rh);
		if (far > 0.0) {
			vec3 fn; vec2 frh;
			vec3 f = stone_far(pl, n, macro, mid, relief, fn, frh);
			albedo = mix(albedo, f, far); wn = normalize(mix(wn, fn, far)); rh = mix(rh, frh, far);
		}
		albedo *= mix(mix(0.70, 0.40, bed), 1.10, smoothstep(0.20, 0.70, rh.y));
		// Trodden and wet, a floor of the same stone is darker than the wall
		albedo *= mix(1.0, 0.72, ground);
	}
	if (ground > 0.02 && bed < 0.95) {
		vec2 gh;
		vec3 gn = sample_nrh(ground_nrh, pl, ground_scale, n, relief, gh);
		vec3 g = sample_color(ground_albedo, pl, ground_scale).rgb * 2.3;
		// Small stones in drifts, for as far as they can be told apart
		float drift = smoothstep(9.0, 5.0, away) * smoothstep(0.40, 0.62, mid.z + (macro.w - 0.5) * 0.5 + (0.5 - gh.y) * 0.4);
		if (drift > 0.01) {
			// From a fingernail to a fist, with grit in between
			vec2 sh; vec2 bh;
			vec3 sn = sample_nrh(pebble_nrh, pl, 1.80, n, relief, sh);
			vec3 bn = sample_nrh(pebble_nrh, pl, 0.52, n, relief * 1.2, bh);
			float big = smoothstep(0.52, 0.68, bh.y * 0.7 + 0.5 * smoothstep(0.35, 0.70, mid.w + (macro.z - 0.5) * 0.5));
			vec3 stones = mix(sample_color(pebble_albedo, pl, 1.80).rgb * 0.8, sample_color(pebble_albedo, pl, 0.52).rgb, big);
			sn = normalize(mix(sn, bn, big)); sh = mix(sh, bh, big);
			loose = drift * smoothstep(0.22, 0.46, sh.y + drift * 0.15 - gh.y * 0.25);
			g = mix(g, stones * vec3(1.0, 0.96, 0.90) * mix(0.35, 1.45, smoothstep(0.05, 0.7, sh.y)), loose);
			gn = normalize(mix(gn, sn, loose)); gh = mix(gh, vec2(max(sh.x, 0.72), sh.y), loose);
		}
		g *= ground_tint * mix(0.65, 1.35, macro.y) * mix(1.0, 0.74, foot);
		float b = smoothstep(0.42, 0.60, bed + (rh.y - gh.y) * 0.7);
		float t = clamp(ground * (1.0 - b) * 2.2 + (gh.y - rh.y) * 0.8 - 0.25, 0.0, 1.0) * smoothstep(0.02, 0.2, ground);
		// Dirt gathers where the bedrock comes through
		albedo = mix(albedo, g, t) * (1.0 - 1.8 * b * (1.0 - b)); wn = normalize(mix(wn, gn, t)); rh = mix(rh, gh, t);
	}
	float open = min(mask.a / 0.72, 1.0), edge = max(mask.a - 0.72, 0.0) / 0.28;
	albedo = pow(albedo, vec3(contrast)) * brightness;
	// Hollows hold dirt and shade; broken edges are pale and dry
	albedo *= mix(0.34, 1.0, smoothstep(0.15, 0.95, open)) * (1.0 + 0.45 * edge * smoothstep(0.35, 0.65, rh.y + edge * 0.25));
	float metal = 0.0, rough = clamp(rh.x * 1.05, 0.05, 1.0), spec = 0.5;
	vec3 emit = vec3(0.0);

	// Water: darkens and glosses, runs down walls, settles in the low places of the floor
	float wet = clamp(mask.r + wet_bias + rain * smoothstep(-0.2, 0.7, n.y), 0.0, 1.0);
	// The tide
	float shoreline = 0.0;
	vec2 e = (wpos.xz - near.xz) / radii;
	float h = wpos.y - near.y;
	if (abs(h) < 3.0 && dot(e, e) < 1.0) {
		float ragged = (mid.x - 0.5) * 0.16;
		float above = h - tide;
		float under_high = smoothstep(tide_reach + 0.12, tide_reach - 0.10, h + ragged);
		wet = max(wet, under_high * 0.95);
		shoreline += exp(-abs(above - 0.03) * 22.0) * 0.9 + 0.12 * exp(-abs(above) * 3.5);
		// Sparks stranded on the wet rock, fading as it drains
		float left = step(0.0, above) * under_high * exp(-above * 1.1);
		shoreline += left * (points(wpos, 5.5, 0.55, 0.035) * 5.0 + 0.05 * mid.w * mid.w) * (0.35 + 0.65 * ebb);
		// The crust at high water
		shoreline += 0.16 * exp(-abs(h - tide_reach + ragged) * 14.0) * smoothstep(0.35, 0.7, mid.y);
	}
	float level = n.y > 0.75 ? smoothstep(0.66, 0.12, rh.y + macro.x * 0.55 - 0.22 - wet * 0.32) * smoothstep(0.25, 0.7, wet) : 0.0;
	// Loose stones drain: they only stay wet beside standing water
	float film = wet * (0.55 + 0.45 * mid.y) * (1.0 - 0.7 * loose * smoothstep(0.90, 0.70, wet) * (1.0 - level));
	albedo *= mix(1.0, 0.42, max(film, level));
	rough = mix(rough, 0.24, film * 0.85);
	if (wet > 0.15 && n.y < 0.6) {
		float side = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
		float run = texture(noise, vec2(side * 0.55, wpos.y * 0.05 + TIME * 0.035)).y * texture(noise, vec2(side * 0.9, wpos.y * 0.11 + TIME * 0.06)).x;
		rough = mix(rough, 0.09, smoothstep(0.26, 0.36, run) * wet);
	}
	wn = normalize(mix(wn, n, level * 0.92));
	rough = mix(rough, 0.05, level);

	if (flesh > 0.01) {
		vec2 frh;
		vec3 fn = sample_nrh(flesh_nrh, pl, flesh_scale, n, 1.1, frh);
		vec3 f = sample_color(flesh_albedo, pl, flesh_scale).rgb * flesh_tint * mix(0.6, 1.25, macro.z) * mix(0.55, 1.0, open);
		// Veins creep out first, the skin follows
		float t = smoothstep(0.0, 1.0, clamp(flesh * 1.7 - (1.0 - frh.y) * 0.7 * (1.0 - flesh), 0.0, 1.0));
		albedo = mix(albedo, f * mix(1.0, 0.75, wet), t);
		wn = normalize(mix(wn, fn, t));
		rough = mix(rough, mix(frh.x, 0.12, wet * 0.7), t);
		SSS_STRENGTH = 0.55 * t;
		emit += vein_glow * vein_energy * t * frh.y * frh.y * (0.25 + 0.75 * pulse);
	}

	emit += tide_glow * shoreline * 0.85 * (0.8 + 0.4 * pulse);
	if (worms > 0.0 && n.y < 0.35) {
		float where = smoothstep(0.50, 0.72, macro.y + macro.z * 0.35 - 0.10) * smoothstep(0.35, -0.25, n.y);
		if (where > 0.01) {
			float w = points(wpos, 3.2, where * 0.75, 0.030) + 0.6 * points(wpos + 7.7, 6.5, where * 0.45, 0.016);
			emit += mix(worm_glow, vec3(0.25, 1.0, 0.62), macro.w) * w * worm_energy * worms;
			emit += worm_glow * where * 0.010 * worms;
		}
	}
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
	float seam = mask.b;
	if (seam > 0.02) {
		// Light from below the surface: two layers of noise that slide with the view
		Planes d1 = planes(wpos - eye * 0.10, n, dx, dy);
		Planes d2 = planes(wpos - eye * 0.28, n, dx, dy);
		float deep = sample_noise(noise, d1, 0.55).w * 0.6 + sample_noise(noise, d2, 0.24).x * 0.9;
		float core = smoothstep(0.35, 0.8, seam + (mid.w - 0.5) * 0.7 + (rh.y - 0.5) * 0.35);
		float rim = pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 2.0);
		albedo = mix(albedo, seam_color * 0.16, core);
		rough = mix(rough, 0.10, core); wn = normalize(mix(wn, n, core * 0.6));
		emit += mix(seam_color * vec3(0.8, 0.35, 0.2), seam_color * vec3(1.0, 1.25, 1.6), pow(deep, 2.0)) * seam_glow * core * (0.10 + pow(deep, 3.5) * 2.2 + rim * 0.15) * (0.75 + 0.35 * pulse);
	}

	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	// The dark has a direction: a faint light from above, a fainter one from behind, and a sheen on wet stone
	float top = clamp(dot(wn, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0);
	float back = pow(1.0 - clamp(dot(wn, eye), 0.0, 1.0), 3.0);
	EMISSION = emit + gloom * open * open * (albedo * (0.16 + 0.60 * top * top + 0.15 * back) + vec3(0.05) * back * max(film, level) * (1.0 - rough));
	AO = open * mix(0.7, 1.0, rh.y);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
