shader_type spatial;
// Cave rock that can turn into something living.
// UV on floors: x how trodden, y nearness to the foot of a wall.
// Vertex colour: R wetness, G flesh, B nearness to an amber or mineral seam, A up to 0.72 openness (cavity), above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "biplanar.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;

global uniform float pulse;
global uniform float breath;

group_uniforms rock;
uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wall_scale = 0.28;
uniform float ground_scale = 0.36;
uniform vec3 wall_tint : source_color = vec3(0.75, 0.78, 0.82);
uniform vec3 band_tint : source_color = vec3(0.95, 0.82, 0.68);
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

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 dx = dFdx(wpos), dy = dFdy(wpos);
	Planes pl = planes(wpos, n, dx, dy);
	vec4 mask = COLOR;
	vec4 macro = sample_noise(noise, pl, 0.021);
	vec4 mid = sample_noise(noise, pl, 0.17);
	float flesh = clamp(mask.g + flesh_bias, 0.0, 1.0);
	float ground = smoothstep(0.55, 0.82, n.y + (mid.x - 0.5) * 0.35);

	vec3 albedo = vec3(0.0); vec3 wn = n; vec2 rh = vec2(0.8, 0.5);
	if (ground < 0.98) {
		// Two scales of the same rock hide the repeat
		vec3 a = sample_color(wall_albedo, pl, wall_scale).rgb;
		vec3 far = sample_color(wall_albedo, pl, wall_scale * 0.23).rgb;
		a = a * mix(vec3(1.0), far / max(dot(far, vec3(0.333)), 0.02), 0.45) * mix(0.7, 1.4, macro.x);
		float band = texture(noise, vec2(wpos.y * 0.11 + macro.y * 0.35 + wpos.x * 0.004, 0.37)).x;
		float fine_band = texture(noise, vec2(wpos.y * 0.42 + macro.y * 0.6 + wpos.z * 0.01, 0.81)).y;
		// Beds: warm and cool, pale and dark, so walls read as layers from across a cave
		albedo = a * mix(wall_tint, band_tint, smoothstep(0.42, 0.62, band)) * mix(0.55, 1.45, smoothstep(0.36, 0.64, band * 0.65 + fine_band * 0.35));
		wn = sample_nrh(wall_nrh, pl, wall_scale, n, relief, rh);
		// The same map eleven metres wide gives planes and ledges one to four metres across
		vec2 bh;
		vec3 broad = sample_nrh(wall_nrh, pl, wall_scale * 0.31, n, relief * 1.15, bh);
		wn = normalize(wn + (broad - n) * 0.95);
		albedo *= mix(0.62, 1.22, smoothstep(0.25, 0.75, bh.y));
	}
	float worn = 0.0, silt = 0.0;
	if (ground > 0.02) {
		// Three floors in patches some metres across: broken stone, bare bedrock, fine silt. Feet wear a path; stones gather at the walls.
		vec4 zone = texture(noise, wpos.xz * 0.031 + 0.37);
		float foot = clamp(UV.y + (mid.y - 0.5) * 0.5, 0.0, 1.0);
		worn = smoothstep(0.25, 0.75, UV.x + (mid.z - 0.5) * 0.45);
		silt = smoothstep(0.50, 0.60, zone.y + (mid.x - 0.5) * 0.22 - foot * 0.10) * (1.0 - worn);
		float bed = smoothstep(0.52, 0.60, zone.x + (mid.w - 0.5) * 0.20 - foot * 0.08) * (1.0 - silt);
		vec2 grh;
		vec3 gn = sample_nrh(ground_nrh, pl, ground_scale * mix(1.0, 0.62, step(0.5, foot)), n, relief * mix(1.0, 1.35, foot), grh);
		vec3 g = sample_color(ground_albedo, pl, ground_scale * mix(1.0, 0.62, step(0.5, foot))).rgb;
		vec3 dust = sample_color(ground_albedo, pl, ground_scale * 0.13).rgb;
		if (bed > 0.02) {
			vec2 brh;
			vec3 bn = sample_nrh(wall_nrh, pl, wall_scale * 0.8, n, relief * 0.8, brh);
			float b = smoothstep(0.35, 0.65, bed + (brh.y - grh.y) * 0.6);
			g = mix(g, sample_color(wall_albedo, pl, wall_scale * 0.8).rgb * 1.05, b); gn = normalize(mix(gn, bn, b)); grh = mix(grh, brh, b);
		}
		float fine = max(worn * 0.75, silt * 0.9) * smoothstep(0.85, 0.45, grh.y * (1.0 - 0.5 * worn));
		g = mix(g, mix(dust, vec3(dot(dust, vec3(0.333))), 0.3) * mix(vec3(0.82, 0.76, 0.68), vec3(1.22, 1.14, 1.02), worn), fine);
		gn = normalize(mix(gn, n, fine * 0.8)); grh = mix(grh, vec2(0.82, 0.42), fine * 0.7);
		g *= ground_tint * mix(0.65, 1.35, macro.y) * mix(1.0, 0.72, foot);
		float t = clamp(ground + (grh.y - rh.y) * 0.5 * ground * (1.0 - ground) * 4.0, 0.0, 1.0);
		albedo = mix(albedo, g, t); wn = normalize(mix(wn, gn, t)); rh = mix(rh, grh, t);
	}
	float open = min(mask.a / 0.72, 1.0), edge = max(mask.a - 0.72, 0.0) / 0.28;
	albedo = pow(albedo, vec3(contrast)) * brightness;
	// Hollows hold dirt and shade; broken edges are pale and dry
	albedo *= mix(0.30, 1.0, smoothstep(0.15, 0.95, open)) * (1.0 + 0.75 * edge * smoothstep(0.35, 0.65, rh.y + edge * 0.25));
	float metal = 0.0, rough = clamp(rh.x * 1.05, 0.05, 1.0), spec = 0.5;
	vec3 emit = vec3(0.0);

	// Water: darkens and glosses, runs down walls, settles in the low places of the floor
	float wet = clamp(mask.r + wet_bias + rain * smoothstep(-0.2, 0.7, n.y), 0.0, 1.0);
	float level = n.y > 0.75 ? smoothstep(0.62, 0.20, rh.y + macro.x * 0.55 - 0.22 - wet * 0.32 - silt * 0.10 - worn * 0.05) * smoothstep(0.25, 0.7, wet) : 0.0;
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
		vec3 f = sample_color(flesh_albedo, pl, flesh_scale).rgb * flesh_tint * mix(0.6, 1.25, macro.z);
		// Veins creep out first, the skin follows
		float t = smoothstep(0.0, 1.0, clamp(flesh * 1.7 - (1.0 - frh.y) * 0.7 * (1.0 - flesh), 0.0, 1.0));
		albedo = mix(albedo, f * mix(1.0, 0.75, wet), t);
		wn = normalize(mix(wn, fn, t));
		rough = mix(rough, mix(frh.x, 0.12, wet * 0.7), t);
		SSS_STRENGTH = 0.55 * t;
		emit += vein_glow * vein_energy * t * frh.y * frh.y * (0.25 + 0.75 * pulse);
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
