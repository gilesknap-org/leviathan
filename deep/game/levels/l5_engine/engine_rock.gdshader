shader_type spatial;
// The world's cave rock with a different living skin in each part of this level: the chamber, then the healed places on the way out.
// Vertex colour: R wetness, G flesh, B nearness to an amber or mineral seam, A up to 0.72 openness (cavity), above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;

global uniform float pulse;
global uniform float breath;

group_uniforms rock;
#include "res://world/shaders/stone.gdshaderinc"
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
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

uniform float life = 1.0;
uniform float healed = 0.0;

float near(vec3 p, vec3 c, float r) { return smoothstep(r + 5.0, r - 3.0, distance(p, c)); }

// tint of rock and skin, colour and strength of the light in the veins
void region(vec3 p, out vec3 stone, out vec3 skin, out vec3 glow, out float energy, out float pattern, out float blood, out float vault) {
	blood = mix(0.42, 0.72, healed);
	stone = mix(vec3(0.52, 0.46, 0.50), vec3(0.72, 0.56, 0.54), healed); skin = mix(vec3(0.46, 0.30, 0.37), vec3(0.95, 0.60, 0.58), healed);
	glow = mix(vec3(1.0, 0.16, 0.06), vec3(1.0, 0.42, 0.32), healed); energy = mix(0.07, 0.30, healed) * life; pattern = 0.0;
	float g = max(near(p, vec3(22.0, 58.0, -84.0), 27.0), smoothstep(53.0, 58.0, p.z));
	stone = mix(stone, vec3(0.70, 0.86, 0.80), g); skin = mix(skin, vec3(1.0, 0.74, 0.66), g); glow = mix(glow, vec3(0.20, 0.95, 0.72), g); energy = mix(energy, 0.26, g); pattern = max(pattern, g);
	float h = near(p, vec3(-26.0, 76.0, -125.0), 30.0) * (1.0 - g);
	vault = h; stone = mix(stone, vec3(0.62, 0.52, 0.60), h); skin = mix(skin, mix(vec3(0.42, 0.30, 0.42), vec3(0.86, 0.66, 0.62), smoothstep(62.0, 100.0, p.y)), h); glow = mix(glow, vec3(1.0, 0.66, 0.34), h); energy = mix(energy, 0.06, h); pattern = max(pattern, h * 0.4);
	float b = near(p, vec3(-78.0, 100.0, -132.0), 24.0) * (1.0 - h);
	stone = mix(stone, vec3(0.55, 0.92, 1.0), b); skin = mix(skin, vec3(0.50, 0.85, 0.95), b); glow = mix(glow, vec3(0.10, 0.75, 1.0), b); energy = mix(energy, 0.30, b); pattern = max(pattern, b * 0.7);
	float w = smoothstep(108.0, 116.0, p.y) * smoothstep(-150.0, -156.0, p.z);
	stone = mix(stone, vec3(0.86, 0.80, 0.68), w); skin = mix(skin, vec3(1.25, 0.90, 0.76), w); glow = mix(glow, vec3(1.0, 0.55, 0.22), w); energy = mix(energy, 0.10, w);
	blood = mix(mix(blood, 0.9, max(g, max(b, w))), 0.18, h);
}
varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	float f = clamp(COLOR.g + flesh_bias, 0.0, 1.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (f > 0.05) {
		float phase = sin(dot(wpos, vec3(0.21, 0.13, 0.17)));
		VERTEX += NORMAL * f * breathe * (breath * (0.75 + 0.25 * phase) + pulse * 0.35);
	}
}

// A round wall turns from one side of the scan to the other. Mixed half and half that is a curtain of streaks, so one side ends where the other begins, along a ragged line.
void ragged(inout Planes o, float along) {
	if (o.a.x == 1 || o.b.x == 1 || o.wb < 0.02) return;
	float x = o.a.x == 0 ? o.wa : o.wb;
	x = smoothstep(0.42, 0.58, x + (along - 0.5) * 4.4 * x * (1.0 - x));
	o.wa = o.a.x == 0 ? x : 1.0 - x;
	o.wb = 1.0 - o.wa;
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 dx = dFdx(wpos), dy = dFdy(wpos);
	Planes pl = planes(wpos, n, dx, dy);
	vec4 mask = COLOR;
	vec4 macro = sample_noise(noise, pl, 0.021);
	vec4 mid = sample_noise(noise, pl, 0.17);
	float flesh = clamp(mask.g + flesh_bias, 0.0, 1.0);
	float ground = smoothstep(0.55, 0.82, n.y + (mid.x - 0.5) * 0.35);

	vec3 stone, skin, glow; float energy, pattern, blood, vault; region(wpos, stone, skin, glow, energy, pattern, blood, vault);
	float grass = smoothstep(156.0, 160.0, wpos.y) * smoothstep(0.55, 0.85, n.y + (mid.y - 0.5) * 0.5);
	vec3 albedo = vec3(0.1), wn = n; vec2 rh = vec2(0.8, 0.5);
	// From here on the skin covers the stone altogether, so nobody needs to look the stone up
	bool bare = flesh < 0.72;
	float foot = 0.0, worn = 0.0, silt = 0.0, bed = 0.0;
	// Under the open sky at the end of the way out
	float outside = max(smoothstep(152.0, 158.0, wpos.y), smoothstep(-100.0, -106.0, wpos.x) * step(125.0, wpos.y));
	if (bare && ground > 0.02) {
		// As the world's rock: bedrock showing through, broken stone, fine silt. Feet wear a path.
		vec4 zone = texture(noise, wpos.xz * 0.031 + 0.37);
		foot = clamp(UV.y + (mid.y - 0.5) * 0.5, 0.0, 1.0);
		worn = smoothstep(0.25, 0.75, UV.x + (mid.z - 0.5) * 0.45);
		silt = smoothstep(0.50, 0.60, zone.y + (mid.x - 0.5) * 0.22 - foot * 0.10) * (1.0 - worn) * (1.0 - 0.75 * outside);
		bed = smoothstep(0.50, 0.60, zone.x + (mid.w - 0.5) * 0.20 - foot * 0.08) * (1.0 - silt);
	}
	if (bare && (ground < 0.97 || bed > 0.03)) {
		// These walls are seen whole from thirty metres off: bent slowly, or the scan's edges line up into a grid
		Planes bent = pl;
		vec2 bend = (sample_soft(noise, pl, 0.012, 3.5).zy - 0.5) * 1.6;
		bent.uv_a += bend; bent.uv_b += bend;
		ragged(bent, mid.x);
		float away = length(wpos - CAMERA_POSITION_WORLD);
		albedo = stone_face(bent, n, macro, mid, away, relief, wn, rh);
		if (away < 34.0) {
			// Grit, as far as a lamp still shows it
			vec2 gh;
			vec3 grit = sample_nrh(grain_nrh, bent, 0.62, n, 1.0, gh);
			float close = smoothstep(34.0, 14.0, away);
			wn = normalize(wn + (grit - n) * 0.8 * close);
			albedo *= mix(1.0, 0.45 + 1.1 * gh.y, close);
		}
	}
	if (bare && ground > 0.02) {
		vec2 gh;
		vec3 gn = sample_nrh(ground_nrh, pl, ground_scale, n, relief, gh);
		vec3 g = sample_color(ground_albedo, pl, ground_scale).rgb * 1.45;
		float b = smoothstep(0.35, 0.65, bed + (rh.y - gh.y) * 0.7);
		float fine = smoothstep(0.05, 0.30, max(worn * 0.70, silt * 0.95) + 0.16 - gh.y);
		if (fine > 0.01) {
			vec2 sh;
			vec3 sn = sample_nrh(fines_nrh, pl, 0.55, n, relief, sh);
			vec3 dust = sample_color(fines_albedo, pl, 0.55).rgb * mix(vec3(0.80, 0.76, 0.70), vec3(1.05, 1.02, 0.98), worn) * mix(0.70, 1.25, mid.w);
			g = mix(g, dust, fine * 0.92); gn = normalize(mix(gn, sn, fine * 0.85)); gh = mix(gh, vec2(sh.x, 0.25 + 0.3 * sh.y), fine * 0.8);
		}
		g *= ground_tint * mix(0.72, 1.28, macro.y) * mix(1.0, 0.74, foot);
		float t = clamp(ground * (1.0 - b) * 1.6 + (gh.y - rh.y) * 0.8 - 0.25, 0.0, 1.0) * smoothstep(0.02, 0.2, ground);
		albedo = mix(albedo, g, t); wn = normalize(mix(wn, gn, t)); rh = mix(rh, gh, t);
	}
	// Broad dark and pale beds, wider than any scan
	albedo *= mix(0.55, 1.25, smoothstep(0.34, 0.66, macro.z * 0.75 + mid.w * 0.25));
	// The last climb is laid down in beds, black ones between the brown
	float climb_ = smoothstep(108.0, 116.0, wpos.y) * smoothstep(-150.0, -156.0, wpos.z) * (1.0 - outside);
	if (climb_ > 0.0) {
		float bed_ = textureLod(noise, vec2((wpos.x + wpos.z) * 0.006, wpos.y * 0.055 + (macro.x - 0.5) * 0.35), 1.0).z * 0.8 + mid.y * 0.2;
		albedo *= mix(1.0, mix(0.20, 1.15, smoothstep(0.38, 0.60, bed_)), climb_);
	}
	albedo *= mix(stone, vec3(0.95, 1.06, 1.05), outside);
	albedo = mix(albedo, dot(albedo, vec3(0.5)) * mix(vec3(0.72, 0.62, 0.24), vec3(0.36, 0.44, 0.15), smoothstep(0.35, 0.65, macro.w + mid.z * 0.3 - 0.1)), grass * 0.85);
	float open = min(mask.a / 0.72, 1.0), edge = max(mask.a - 0.72, 0.0) / 0.28;
	albedo = pow(albedo, vec3(contrast)) * brightness;
	// Hollows hold dirt and shade; broken edges are pale and dry
	albedo *= mix(0.34, 1.0, smoothstep(0.15, 0.95, open)) * (1.0 + 0.45 * edge * smoothstep(0.35, 0.65, rh.y + edge * 0.25));
	float metal = 0.0, rough = clamp(rh.x * 1.05, 0.05, 1.0), spec = 0.5;
	vec3 emit = vec3(0.0);

	// Water: darkens and glosses, runs down walls, settles in the low places of the floor
	float wet = clamp(mask.r + wet_bias + rain * smoothstep(-0.2, 0.7, n.y), 0.0, 1.0);
	float level = n.y > 0.75 ? smoothstep(0.62, 0.20, rh.y + macro.x * 0.55 - 0.22 - wet * 0.32) * smoothstep(0.25, 0.7, wet) : 0.0;
	float film = wet * (0.55 + 0.45 * mid.y);
	albedo *= mix(1.0, 0.42, max(film, level));
	rough = mix(rough, 0.20, film * 0.9);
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
		vec3 f = sample_color(flesh_albedo, pl, flesh_scale).rgb * mix(0.6, 1.25, macro.z);
		// Wine, plum and near black, not raw red: the only warm thing in the room is what comes out of her
		f = mix(vec3(dot(f, vec3(0.45, 0.35, 0.20))) * vec3(1.05, 0.88, 1.0), f, blood) * skin;
		// Veins creep out first, the skin follows
		float t = smoothstep(0.0, 1.0, clamp(flesh * 1.7 - (1.0 - frh.y) * 0.7 * (1.0 - flesh), 0.0, 1.0));
		albedo = mix(albedo, f * mix(1.0, 0.75, wet), t);
		wn = normalize(mix(wn, fn, t));
		rough = mix(rough, mix(frh.x, 0.12, wet * 0.7), t);
		SSS_STRENGTH = 0.55 * t;
		emit += glow * energy * t * frh.y * frh.y * (0.35 + 0.90 * pulse) * mix(1.0, 0.06 + 1.6 * smoothstep(0.50, 0.70, macro.y), pattern);
		// The great hall: light climbs its walls from floor to crown, as the blood would
		if (vault > 0.01) {
			float round_ = atan(wpos.z + 128.0, wpos.x + 28.0) / 6.2832;
			float flute = pow(1.0 - abs(texture(noise, vec2(round_ * 3.0 + (macro.x - 0.5) * 0.10, wpos.y * 0.004)).x * 2.0 - 1.0), 16.0);
			float climb = 0.10 + pow(0.5 + 0.5 * sin(wpos.y * 0.20 - TIME * 0.9 + texture(noise, vec2(round_ * 2.0, 0.3)).y * 9.0), 4.0);
			emit += mix(vec3(1.0, 0.58, 0.24), vec3(0.85, 0.42, 0.80), smoothstep(0.4, 0.6, macro.w)) * flute * climb * vault * t * (0.5 + 0.5 * frh.y) * 1.1 * smoothstep(0.75, 0.35, abs(n.y));
		}
		// Well places are patterned: rings and spots that light one after another
		if (pattern > 0.0) {
			float cell = smoothstep(0.60, 0.74, sample_noise(noise, pl, 0.24).z) * smoothstep(0.35, 0.8, frh.y);
			vec3 hue = mix(glow, mix(vec3(1.0, 0.45, 0.30), vec3(0.72, 0.40, 1.0), smoothstep(0.4, 0.62, macro.y)), smoothstep(0.42, 0.62, macro.w) * 0.8);
			// in beds with dark between them, and fading before it turns to noise
			float bed = smoothstep(0.46, 0.62, sample_noise(noise, pl, 0.034).y) * mix(0.25, 1.0, smoothstep(34.0, 9.0, distance(CAMERA_POSITION_WORLD, wpos)));
			emit += hue * cell * pattern * bed * t * (0.55 + 0.45 * sin(TIME * 0.8 + macro.x * 22.0) + 0.5 * pulse) * 0.9;
		}
	}

	vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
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

	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	// The dark has a direction: a faint sky-side light, a fainter back light, and a sheen on wet stone. Shape survives without a lamp.
	float top = clamp(dot(wn, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0);
	float back = pow(1.0 - facing, 3.0);
	emit += gloom * open * open * (albedo * (0.22 + 1.55 * top * top) + vec3(0.10) * back * (0.35 + 0.65 * top) + vec3(0.05) * back * max(film, level) * (1.0 - rough));
	EMISSION = emit;
	AO = open * mix(0.7, 1.0, rh.y);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
