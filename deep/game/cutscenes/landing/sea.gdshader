shader_type spatial;
// The open sea in a storm at night. Swell from sea_waves, chop from a loop of real wind sea, foam that is born on crests and
// drawn out down their backs. It lights itself from the sky's own formula, so only lamps come through light().
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx, ambient_light_disabled, fog_disabled, shadows_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2DArray chop : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hull : filter_linear, repeat_disable;
uniform sampler2D shore : filter_linear, repeat_enable;
uniform float shore_turn = 0.0;
uniform vec2 shore_from = vec2(0.0);
uniform float shore_size = 1.0;
uniform float way = 4.0;                    // the boat's speed
uniform float known = 1.0;                  // 0 until the island has been seen: nothing gives it away
uniform vec4 lamps[8];                      // place in the scene, reach
uniform vec3 lamp_color[8];
varying vec3 at;                            // scene space, before the swell moved it
varying vec3 world;

vec3 chop_at(vec2 p, float t, float lod) {
	float f = fract(t / 8.0) * 32.0; float a = floor(f);
	return (mix(textureLod(chop, vec3(p / 36.0, a), lod), textureLod(chop, vec3(p / 36.0, mod(a + 1.0, 32.0)), lod), f - a).xyz - 0.5) * 8.0;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	float d = distance(at.xz + origin.xz, CAMERA_POSITION_WORLD.xz);
	vec3 s = swell_at(at.xz, clock);
	float keep = smoothstep(1500.0, 700.0, d);
	at.y = s.x * keep;
	at.y += chop_at(at.xz, clock, 1.0).z * 0.17 * smoothstep(130.0, 40.0, d) * mix(0.6, 1.0, shelter(at.xz));
	world = at + origin;
	VERTEX = world - MODEL_MATRIX[3].xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float hull_width(vec3 b) { return texture(hull, vec2((b.z + 7.3) / 14.75, (b.y + 1.6) / 4.6)).r * 3.0; }

void fragment() {
	vec3 b = (to_boat * vec4(world, 1.0)).xyz;
	float side = 9.0;
	if (abs(b.z) < 9.0 && abs(b.x) < 5.0) {
		float w = hull_width(b);
		if (abs(b.x) < w - 0.05 && abs(b.z) < 7.4) discard;
		side = max(abs(b.x) - w, 0.0) + max(abs(b.z) - 7.3, 0.0);
	}
	vec2 p = at.xz;
	vec3 to_eye = CAMERA_POSITION_WORLD - world; float dist = length(to_eye); vec3 v = to_eye / dist;
	float open_sea = shelter(p);
	vec3 s = swell_at(p, clock);

	// Chop, twice over: the second turned and larger, so that no pattern repeats
	float f = fract(clock / 8.0) * 32.0, fa = floor(f), fb = mod(fa + 1.0, 32.0);
	vec3 c1 = (mix(texture(chop, vec3(p / 36.0, fa)), texture(chop, vec3(p / 36.0, fb)), f - fa).xyz - 0.5) * 8.0;
	mat2 turn = mat2(vec2(0.883, 0.469), vec2(-0.469, 0.883));
	vec2 q = turn * p / 61.0 + 0.31;
	float g = fract(clock / 10.4 + 0.4) * 32.0, ga = floor(g), gb = mod(ga + 1.0, 32.0);
	vec3 c2 = (mix(texture(chop, vec3(q, ga)), texture(chop, vec3(q, gb)), g - ga).xyz - 0.5) * 8.0;
	c2.xy = c2.xy * turn;
	vec3 r1 = (texture(ripple, p / 5.0 + vec2(0.02, 0.16) * clock).xyz - 0.5) * 8.0;
	vec3 r2 = (texture(ripple, (turn * p) / 2.3 + vec2(-0.05, 0.27) * clock).xyz - 0.5) * 8.0;
	float gust = 0.55 + 0.9 * texture(foam_map, p / 310.0 + vec2(0.0, -0.02) * clock).b;
	float small = smoothstep(90.0, 8.0, dist);
	vec2 slope = s.yz + (c1.xy * 0.105 + c2.xy * 0.085) * gust * mix(0.55, 1.0, open_sea) + (r1.xy * 0.050 + r2.xy * 0.045) * small * gust;

	// Foam. Whole crests break, not all of them, and leave lace that the wave draws out behind it
	float high = s.x / (3.9 * max(open_sea, 0.42)) + c1.z * 0.05 + c2.z * 0.07;
	vec2 drift = p + slope * 1.5;
	float patches = texture(foam_map, p / 140.0 + 0.37).b;
	float lace = texture(foam_map, drift / 7.5).r;
	float lace2 = texture(foam_map, (turn * drift) / 19.0).r;
	float streak = texture(foam_map, vec2(drift.y / 34.0 - clock * 0.012, drift.x / 11.0)).g;
	float streak2 = texture(foam_map, vec2(drift.y / 90.0, drift.x / 31.0 + 0.4)).g;
	float back = smoothstep(0.10, -0.12, s.z);          // the side the wave has already left
	float crest = smoothstep(0.70, 1.05, high + (patches - 0.45) * 1.5) * mix(0.55, 1.0, open_sea);
	float web = lace * 0.62 + lace2 * 0.5;
	float white = smoothstep(1.02 - crest * 1.02, 1.28 - crest * 0.80, web) * smoothstep(0.02, 0.35, crest);
	float trail = smoothstep(0.30, 0.95, high + 0.35 + (patches - 0.5) * 1.3) * mix(0.35, 1.0, back) * mix(0.55, 1.0, open_sea);
	white = max(white, trail * smoothstep(0.50, 0.86, lace * 0.55 + streak2 * 0.62) * 0.55);
	white = max(white, smoothstep(0.56, 0.86, streak * 0.60 + streak2 * 0.52) * (0.10 + 0.42 * back * gust * open_sea));
	// Round the boat: the wave she pushes, the wash along her side, and what she leaves behind her
	float push = exp(-side * 1.15) * 1.1 + exp(-side * 0.42) * 0.32 * smoothstep(-7.5, 2.0, b.z);
	float aft = b.z - 6.5;
	if (aft > 0.0 && aft < 160.0) {
		float arm = abs(abs(b.x) - (1.7 + aft * 0.17));
		push = max(push, exp(-aft * 0.018) * (smoothstep(2.6 + aft * 0.03, 0.4, abs(b.x)) * 0.85 + exp(-arm * arm * 0.7) * 0.45));
	}
	push *= smoothstep(0.0, 2.5, way) * 0.75 + 0.25;
	white = max(white, smoothstep(1.0 - push, 1.32 - push * 0.75, web * 0.85 + 0.12) * min(push * 1.6, 1.0));
	// Against the cliffs it goes white and falls back
	vec2 sp = p - shore_from;
	float land = length(sp) - texture(shore, vec2((atan(sp.x, sp.y) - shore_turn) / TAU, 0.5)).r * 200.0 * shore_size;
	float surf = smoothstep(9.0, 0.0, land - 2.0 - 3.0 * sin(clock * 0.8 + patches * 9.0));
	white = max(white, known * surf * smoothstep(0.55, 1.05, web + surf * 0.30));
	float thick = white * (0.65 + 0.35 * lace);

	// Far water shows its slopes as roughness
	float blur = clamp(dist / 420.0, 0.0, 1.0);
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (dot(n, v) < 0.02) n = normalize(n + v * (0.02 - dot(n, v)));
	float facing = max(dot(n, v), 0.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 5.0) * mix(0.85, 0.42, blur);
	vec3 r = reflect(-v, n); r.y = abs(r.y) + 0.04; r = normalize(r);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 0.6 + sky_glow(normalize(vec3(n.x, 0.55, n.z))) * 0.8;

	// Light that has gone into the wave and comes out green near a thin crest
	vec3 body = vec3(0.0020, 0.0060, 0.0078) + above * vec3(0.030, 0.085, 0.090);
	float thin = smoothstep(0.35, 1.25, high) * (0.35 + 0.65 * pow(max(dot(-v, normalize(flash_dir)), 0.0), 2.0));
	body += thin * vec3(0.030, 0.105, 0.098) * (above * 5.0 + BOLT * flash * 0.10);
	float lit_by_beam = in_beam(world + vec3(0.0, 2.0, 0.0));
	float lit_by_search = in_search(world);
	vec3 glare = LANTERN * (lit_by_beam * 0.10 + lit_by_search * 0.9);
	vec3 water = body * (1.0 - fresnel) + sky_glow(r) * fresnel + glare * vec3(0.010, 0.017, 0.016);
	vec3 froth = vec3(0.70, 0.78, 0.80) * (above * 2.3 + BOLT * flash * 0.13 * max(dot(n, normalize(flash_dir + vec3(0.0, 0.8, 0.0))), 0.0) + glare);

	// Lamps ashore, broken up on the water
	vec3 spark = vec3(0.0);
	float rough = mix(0.055, 0.20, blur);
	for (int i = 0; i < 8; i++) {
		if (lamps[i].w <= 0.0) continue;
		vec3 to = lamps[i].xyz + origin - world; float far = length(to); to /= far;
		vec3 half_way = normalize(to + v); float c = max(dot(n, half_way), 0.0);
		float a2 = rough * rough, dd = c * c * (a2 - 1.0) + 1.0;
		spark += lamp_color[i] * a2 / (dd * dd) * 0.030 * (0.05 + 0.95 * pow(1.0 - max(dot(half_way, v), 0.0), 5.0)) / (1.0 + far * far / (lamps[i].w * lamps[i].w));
	}
	vec3 col = mix(water + spark, froth, clamp(thick, 0.0, 1.0));
	col = far_rain(col, CAMERA_POSITION_WORLD, world);
	EMISSION = col;
	ALBEDO = mix(vec3(0.004, 0.012, 0.014), vec3(0.62, 0.68, 0.70), thick) * exp(-dist * rain_far);
	ROUGHNESS = mix(mix(0.10, 0.34, blur), 0.8, thick);
	SPECULAR = mix(0.5, 0.2, thick);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
