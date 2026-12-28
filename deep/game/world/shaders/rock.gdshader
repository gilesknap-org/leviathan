shader_type spatial;
// Cave rock that can turn into something living.
// UV on floors: x how trodden, y nearness to the foot of a wall.
// Vertex colour: R wetness, G flesh, B nearness to an amber or mineral seam, A up to 0.72 openness (cavity), above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "biplanar.gdshaderinc"
#include "shore.gdshaderinc"
#include "rest.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;

global uniform float pulse;
global uniform float breath;

group_uniforms rock;
#include "stone.gdshaderinc"
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float ground_scale = 0.36;
uniform vec3 ground_tint : source_color = vec3(0.78, 0.75, 0.72);
uniform float brightness = 0.85;
uniform float contrast = 1.0;
uniform float relief = 1.15;
uniform float rain = 0.0;
uniform float wet_bias = 0.0;
// 0 for loose stones: they are rock all round, with no floor lying on top
uniform float floor_layer : hint_range(0.0, 1.0) = 1.0;
// 1: gravel under foot, stones from grit to fist, bare rock only in small patches with dirt along their edges, and hardly any smooth silt
uniform float gravel : hint_range(0.0, 1.0) = 0.0;
// With gravel: how far each place is from the nearest rails, 1 from 2.5 m, over the area x, z, width, depth. Coal dust and ruts lie by them.
uniform sampler2D tracks : hint_default_white, filter_linear, repeat_disable;
uniform vec4 tracks_area = vec4(0.0, 0.0, 1.0, 1.0);
group_uniforms seam;
uniform vec3 seam_color : source_color = vec3(1.0, 0.36, 0.06);
uniform float seam_glow = 2.6;
group_uniforms flesh;
uniform sampler2D flesh_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flesh_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float flesh_scale = 0.30;
uniform vec3 flesh_tint : source_color = vec3(0.92, 0.80, 0.78);
uniform vec3 vein_glow : source_color = vec3(1.0, 0.22, 0.12);
uniform float vein_energy = 0.10;
uniform float breathe = 0.05;
uniform float flesh_bias = 0.0;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	float f = clamp(COLOR.g + flesh_bias, 0.0, 1.0);
	wpos = rest_place(VERTEX, MODEL_MATRIX);
	wnormal = rest_normal(NORMAL, MODEL_NORMAL_MATRIX);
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
	float away = moves() ? length(VERTEX) : length(wpos - CAMERA_POSITION_WORLD);
	vec4 macro = sample_noise(noise, pl, 0.021);
	vec4 mid = sample_noise(noise, pl, 0.17);
	float flesh = clamp(mask.g + flesh_bias, 0.0, 1.0);
	float shore = shore_near(wpos);
	// Shingle rolls off anything steep and leaves the rock bare
	float ground = smoothstep(mix(0.62, 0.84, shore), mix(0.86, 0.97, shore), n.y + (mid.x - 0.5) * mix(0.40, 0.14, shore)) * floor_layer;

	float worn = 0.0, silt = 0.0, bed = 0.0, foot = 0.0, loose = 0.0, soot = 0.0, rut = 0.0;
	if (ground > 0.02) {
		// Floors in patches some metres across: bedrock showing through, broken stone or shingle, fine silt or sand. Feet wear a path.
		vec4 zone = texture(noise, wpos.xz * 0.031 + 0.37);
		foot = clamp(UV.y + (mid.y - 0.5) * 0.5, 0.0, 1.0);
		worn = smoothstep(0.25, 0.75, UV.x + (mid.z - 0.5) * 0.45);
		silt = smoothstep(0.50, 0.60, zone.y + (mid.x - 0.5) * 0.22 - foot * 0.10) * (1.0 - worn);
		bed = smoothstep(0.50, 0.60, zone.x + (mid.w - 0.5) * 0.20 - foot * 0.08 - shore * 0.10) * (1.0 - silt);
		if (gravel > 0.0) {
			silt *= 1.0 - 0.8 * gravel;
			worn *= 1.0 - 0.55 * gravel;
			bed = mix(bed, smoothstep(0.74, 0.82, texture(noise, wpos.xz * 0.070 + 0.37).x + (mid.w - 0.5) * 0.25 - foot * 0.08), gravel);
			vec2 at = (wpos.xz - tracks_area.xy) / tracks_area.zw;
			float rail = texture(tracks, at).r * 2.5;
			if (rail < 2.4 && away < 30.0) {
				soot = gravel * smoothstep(2.3, 0.3, rail + (mid.w - 0.5) * 1.6);
				// Two narrow ones, trodden by those who push: broken off here and there
				rut = gravel * smoothstep(0.17, 0.04, abs(rail - 0.92 + (mid.x - 0.5) * 0.30)) * smoothstep(0.38, 0.52, mid.y);
			}
		}
	}

	vec2 rh = vec2(0.8, 0.5);
	vec3 wn = n, albedo = vec3(0.1);
	if (ground < 0.97 || bed > 0.03) {
		albedo = stone_face(pl, n, macro, mid, away, relief, wn, rh);
	}
	if (ground > 0.02) {
		vec2 gh = vec2(0.0); vec3 gn = vec3(0.0), g = vec3(0.0); float trough = 0.0;
		float shingle = smoothstep(0.40, 0.60, shore + (mid.y - 0.5) * 0.6);
		if (shingle > 0.0) {
			// The sea sorts its stones: ridges of cobbles left by old tides along the beach, gravel between them and finer still at the water
			float up = wpos.y - shore_height;
			float ridge = sin(up * 7.0 + (macro.x - 0.5) * 9.0 + (mid.z - 0.5) * 2.5) * 0.5 + 0.5;
			float coarse = smoothstep(0.45, 0.80, ridge + (mid.y - 0.5) * 0.5) * smoothstep(0.25, 0.9, up);
			trough = (1.0 - coarse) * smoothstep(0.42, 0.62, macro.z + (mid.w - 0.5) * 0.4);
			if (coarse < 0.98) { gn = sample_nrh(pebble_nrh, pl, 1.35, n, relief * 0.8, gh); g = sample_color(pebble_albedo, pl, 1.35).rgb; }
			if (coarse > 0.02) {
				vec2 bh; vec3 bn = sample_nrh(pebble_nrh, pl, 0.50, n, relief, bh);
				float k = smoothstep(0.35, 0.65, coarse + (bh.y - gh.y) * 0.6 * step(coarse, 0.98));
				g = mix(g, sample_color(pebble_albedo, pl, 0.50).rgb, k); gn = normalize(mix(gn, bn, k)); gh = mix(gh, bh, k);
			}
			// Wet stones are dark, and no brighter than their neighbours
			g *= 1.45 / (1.0 + 3.6 * dot(g, vec3(0.333))) * mix(0.45, 1.15, smoothstep(0.05, 0.7, gh.y)) * vec3(1.04, 1.0, 0.92);
		}
		if (shingle < 1.0) {
			vec2 hh;
			vec3 hn = sample_nrh(ground_nrh, pl, ground_scale, n, relief, hh);
			gn = mix(hn, gn, shingle); gh = mix(hh, gh, shingle);
			g = mix(sample_color(ground_albedo, pl, ground_scale).rgb * 1.45, g, shingle);
		}
		// Loose stones in drifts, for as far as they can be told apart
		float drift = gravel > 0.0 ? gravel * smoothstep(9.0, 5.0, away) * smoothstep(0.36, 0.58, mid.z + (macro.w - 0.5) * 0.5 + (0.5 - gh.y) * 0.4) * (1.0 - 0.8 * rut) : 0.0;
		if (drift > 0.01) {
			vec2 sh; vec2 bh;
			vec3 sn = sample_nrh(pebble_nrh, pl, 1.80, n, relief, sh);
			vec3 bn = sample_nrh(pebble_nrh, pl, 0.52, n, relief * 1.2, bh);
			float big = smoothstep(0.52, 0.68, bh.y * 0.7 + 0.5 * smoothstep(0.35, 0.70, mid.w + (macro.z - 0.5) * 0.5));
			vec3 stones = mix(sample_color(pebble_albedo, pl, 1.80).rgb * 0.8, sample_color(pebble_albedo, pl, 0.52).rgb, big);
			sn = normalize(mix(sn, bn, big)); sh = mix(sh, bh, big);
			loose = drift * smoothstep(0.22, 0.46, sh.y + drift * 0.15 - gh.y * 0.25);
			// They broke off these walls: something of their colour, and none much paler than its neighbours
			float grey = dot(stones, vec3(0.333));
			stones = mix(stones, grey * wall_tint / dot(wall_tint, vec3(0.333)), 0.35) * 1.5 / (1.0 + 3.0 * grey);
			g = mix(g, stones * mix(0.35, 1.15, smoothstep(0.05, 0.7, sh.y)), loose);
			gn = normalize(mix(gn, sn, loose)); gh = mix(gh, vec2(max(sh.x, 0.72), sh.y), loose);
		}
		float b = smoothstep(mix(0.35, 0.42, gravel), mix(0.65, 0.60, gravel), bed + (rh.y - gh.y) * 0.7);
		// Fines fill the gaps between the stones first, and cover them where it is silted or walked on
		float fine = smoothstep(0.05, 0.30, max(max(worn * 0.70, silt * mix(0.95, 0.80, shore)), rut) + mix(0.16, 0.10, shore) + trough * 0.55 * shingle - gh.y);
		if (fine > 0.01) {
			vec2 sh;
			vec3 sn = sample_nrh(fines_nrh, pl, 0.55, n, relief, sh);
			vec3 dust = sample_color(fines_albedo, pl, 0.55).rgb * mix(vec3(0.80, 0.76, 0.70), vec3(1.05, 1.02, 0.98), worn) * mix(vec3(1.0), vec3(1.02, 0.90, 0.76), shore) * mix(0.70, 1.25, mid.w);
			g = mix(g, dust, fine * 0.92); gn = normalize(mix(gn, sn, fine * 0.85)); gh = mix(gh, vec2(sh.x, 0.25 + 0.3 * sh.y), fine * 0.8);
		}
		g *= ground_tint * mix(0.72, 1.28, macro.y) * mix(1.0, 0.74, foot);
		g *= (1.0 - 0.45 * rut) * mix(1.0, mix(0.22, 0.75, smoothstep(0.25, 0.75, gh.y)), soot);
		float t = clamp(ground * (1.0 - b) * mix(1.6, 2.2, gravel) + (gh.y - rh.y) * 0.8 - 0.25, 0.0, 1.0) * smoothstep(0.02, 0.2, ground);
		albedo = mix(albedo, g, t) * (1.0 - 1.8 * gravel * b * (1.0 - b)); wn = normalize(mix(wn, gn, t)); rh = mix(rh, gh, t);
	}
	float open = min(mask.a / 0.72, 1.0), edge = max(mask.a - 0.72, 0.0) / 0.28;
	albedo = pow(albedo, vec3(contrast)) * brightness;
	// Hollows hold dirt and shade; broken edges are pale and dry
	albedo *= mix(0.34, 1.0, smoothstep(0.15, 0.95, open)) * (1.0 + 0.45 * edge * smoothstep(0.35, 0.65, rh.y + edge * 0.25));
	float metal = 0.0, rough = clamp(rh.x * 1.05, 0.05, 1.0), spec = 0.5;
	vec3 emit = vec3(0.0);

	float line = shore > 0.0 ? tide_line(wpos, shore, mid.x, rh.y, 1.0 - ground, albedo) : 0.0;

	// Water: darkens and glosses, runs down walls, settles in the low places of the floor
	float wet = clamp(mask.r + wet_bias + max(rain, 0.80 * shore) * smoothstep(-0.4, 0.6, n.y) + line * 0.7, 0.0, 1.0);
	float level = n.y > 0.75 ? smoothstep(0.62, 0.20, rh.y + macro.x * 0.55 - 0.22 - wet * 0.32 - silt * 0.10 - worn * 0.05) * smoothstep(0.25, 0.7, wet) : 0.0;
	float film = wet * (0.45 + 0.55 * smoothstep(0.35, 0.65, mid.y));
	// Loose stones drain: they only stay wet beside standing water
	film *= 1.0 - 0.7 * loose * smoothstep(0.90, 0.70, wet) * (1.0 - level);
	albedo *= mix(1.0, mix(0.42, 0.56, ground * shore), max(film, level));
	rough = mix(rough, mix(0.12, 0.30, ground) + 0.22 * rh.x, film * 0.92);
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
		vec3 f = sample_color(flesh_albedo, pl, flesh_scale).rgb * flesh_tint * mix(0.6, 1.25, macro.z);
		// Veins creep out first, the skin follows
		float t = smoothstep(0.0, 1.0, clamp(flesh * 1.7 - (1.0 - frh.y) * 0.7 * (1.0 - flesh), 0.0, 1.0));
		albedo = mix(albedo, f * mix(1.0, 0.75, wet), t);
		wn = normalize(mix(wn, fn, t));
		rough = mix(rough, mix(frh.x, 0.12, wet * 0.7), t);
		SSS_STRENGTH = 0.55 * t;
		emit += vein_glow * vein_energy * t * frh.y * frh.y * (0.25 + 0.75 * pulse);
	}

	vec3 eye = moves() ? now_to_rest((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, MODEL_NORMAL_MATRIX) : normalize(CAMERA_POSITION_WORLD - wpos);
	float facing = clamp(dot(wn, eye), 0.0, 1.0);
	float seam = mask.b * (1.0 - flesh) * (1.0 - 0.8 * smoothstep(0.5, 0.9, n.y));
	if (seam > 0.02) {
		// Branching veins far out, fused lumps at the heart. Ridges of smooth noise are lines, so the veins always connect.
		vec2 warp = (mid.xy - 0.5) * 0.10;
		Planes d0 = pl; d0.uv_a += warp; d0.uv_b += warp;
		float r1 = 1.0 - abs(sample_soft(noise, d0, 0.115, 2.2).x * 2.0 - 1.0) * 4.0;
		float r2 = 1.0 - abs(sample_soft(noise, d0, 0.29, 1.8).y * 2.0 - 1.0) * 4.6;
		float net = max(r1, r2 * 0.90) + (rh.y - 0.5) * 0.12;
		float line = mix(1.02, 0.10, pow(seam, 1.25));
		float body = smoothstep(line, line + 0.10, net);
		float heart = smoothstep(line + 0.06, line + 0.62, net);
		// Depth: inclusions that slide behind the surface as you move
		Planes d1 = planes(wpos - eye * 0.10, n, dx, dy);
		Planes d2 = planes(wpos - eye * 0.26, n, dx, dy);
		float deep = clamp(sample_noise(noise, d1, 0.60).w * 0.7 + sample_noise(noise, d2, 0.27).x * 0.75 - 0.18, 0.0, 1.0);
		float hot = clamp(heart * (0.45 + deep) * (0.55 + 0.45 * facing), 0.0, 1.0);
		vec3 tone = mix(seam_color * vec3(0.30, 0.06, 0.03), seam_color, smoothstep(0.0, 0.45, hot));
		tone = mix(tone, seam_color * vec3(1.0, 1.7, 2.6), smoothstep(0.55, 1.0, hot));
		albedo = mix(albedo, seam_color * vec3(0.20, 0.10, 0.06), body);
		rough = mix(rough, 0.09, body); wn = normalize(mix(wn, n, body * 0.7));
		float beat = 0.75 + 0.35 * pulse;
		emit += tone * seam_glow * body * (0.10 + 1.5 * hot * hot + 0.4 * hot) * beat;
		// The rock beside a vein catches its light
		float halo = smoothstep(line - 0.65, line, net) * (1.0 - body) * seam;
		emit += albedo * seam_color * halo * halo * seam_glow * 0.55 * beat;
	}

	if (moves()) wn = rest_to_now(wn, MODEL_NORMAL_MATRIX);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	// The dark has a direction: a faint sky-side light, a fainter back light, and a sheen on wet stone. Shape survives without a lamp.
	float top = clamp(dot(wn, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0);
	float back = pow(1.0 - facing, 3.0);
	emit += gloom * open * open * (albedo * (0.22 + (1.55 + 0.55 * shore) * top * top) + vec3(0.10) * back * (0.35 + 0.65 * top) + vec3(0.05) * back * max(film, level) * (1.0 - rough));
	EMISSION = emit;
	AO = open * mix(0.7, 1.0, rh.y);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
