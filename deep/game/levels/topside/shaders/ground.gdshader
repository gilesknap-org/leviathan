shader_type spatial;
// Her back. Hide like bark on the steep, turf on the shoulders, sand where she has risen out of the sea, and the old
// tide line, bleached and hung with weed. Vertex colour as in rock.gdshader: A up to 0.72 openness, above that edges.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "res://world/shaders/stone.gdshaderinc"
#include "swell.gdshaderinc"

uniform sampler2D fines_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float brightness = 1.0;
uniform vec3 turf_a : source_color = vec3(0.26, 0.33, 0.12);
uniform vec3 turf_b : source_color = vec3(0.46, 0.45, 0.21);
uniform vec3 sand_a : source_color = vec3(0.78, 0.66, 0.50);
uniform vec3 weed : source_color = vec3(0.16, 0.15, 0.06);
uniform float sea_level = -2.6;
uniform vec3 wind_dir = vec3(0.85, 0.0, 0.5);

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	VERTEX.y += swell(wpos.xz, CAMERA_POSITION_WORLD) * smoothstep(4.0, 14.0, wpos.y);
}

void fragment() {
	vec3 n = normalize(wnormal);
	Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos));
	vec4 mask = textureLod(ground_m, ground_uv(wpos.xz), 0.0);
	vec4 macro = sample_noise(noise, pl, 0.017);
	vec4 mid = sample_noise(noise, pl, 0.13);
	vec4 fine = sample_noise(noise, pl, 0.9);
	float open = min(COLOR.a / 0.72, 1.0), edge = max(COLOR.a - 0.72, 0.0) / 0.28;
	float dist = length(VERTEX);

	// Bare stone, unless something thick lies on it: three scans, and dark runs where the rain comes down the steep
	float steep = 1.0 - smoothstep(0.55, 0.85, n.y);
	float run = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
	float cover = max(smoothstep(0.54, 0.72, n.y - 0.11 + (mid.x - 0.5) * 0.12) * smoothstep(0.08, 0.45, mask.r + (fine.y - 0.5) * 0.35),
			smoothstep(0.3, 0.7, mask.b - 0.2) * smoothstep(0.55, 0.8, n.y));
	vec2 rh = vec2(0.8, 0.5);
	vec3 wn = n, col = vec3(0.3);
	if (cover < 0.985) {
		col = stone_face(pl, n, macro, mid, dist, 1.25, wn, rh) * brightness;
		float plate = texture(noise, vec2(run * 0.23 + (mid.x - 0.5) * 0.35, wpos.y * 0.055 + macro.y * 0.5)).x;
		col *= mix(1.0, mix(0.55, 1.08, smoothstep(0.38, 0.56, plate + (rh.y - 0.5) * 0.15)), smoothstep(0.60, 0.30, abs(n.y)) * 0.7);
	}
	// Lichen, orange and grey-green, where the salt wind reaches
	float lichen = smoothstep(0.60, 0.72, mid.y * 0.5 + fine.x * 0.35 + rh.y * 0.25) * smoothstep(1.5, 8.0, wpos.y);
	col = mix(col, mix(vec3(0.46, 0.42, 0.24), vec3(0.60, 0.33, 0.08), smoothstep(0.55, 0.7, macro.z)), lichen * 0.36);
	// Bird-white under the ledges of the cliffs
	float white = smoothstep(0.50, 0.66, texture(noise, vec2(run * 0.19 + mid.x * 0.4, wpos.y * 0.05 + mid.y * 0.3)).z * 0.75 + fine.x * 0.25) * smoothstep(0.56, 0.66, texture(noise, wpos.xz * 0.011 + wpos.y * 0.02).w) * smoothstep(0.55, 0.30, abs(n.y)) * smoothstep(5.0, 9.0, wpos.y);
	col = mix(col, vec3(0.56, 0.54, 0.49), white * 0.26 * smoothstep(0.25, 0.7, rh.y));
	float rough = mix(0.72, 0.98, rh.x);
	col *= mix(0.40, 1.0, smoothstep(0.1, 0.9, open)) * (1.0 + 0.45 * edge * smoothstep(0.35, 0.65, rh.y));

	// Turf: what the blades stand in, and all that is left of them far away
	float up = smoothstep(0.54, 0.72, n.y + (rh.y - 0.5) * 0.22 + (mid.x - 0.5) * 0.12);
	float grass = up * smoothstep(0.08, 0.45, mask.r + (fine.y - 0.5) * 0.35);
	vec2 gust = wpos.xz * 0.012 - wind_dir.xz * TIME * 0.055;
	float wave = texture(noise, gust).x * 0.6 + texture(noise, gust * 2.7).y * 0.4;
	vec3 turf = mix(turf_a, turf_b, smoothstep(0.30, 0.72, macro.x * 0.55 + mid.z * 0.45)) * (0.55 + 0.75 * fine.z) * mix(0.82, 1.28, smoothstep(0.35, 0.65, wave));
	turf = mix(turf, vec3(0.30, 0.15, 0.17), smoothstep(0.58, 0.70, macro.y * 0.7 + mid.w * 0.3) * 0.55);
	// Between the blades it is dark
	turf *= mix(0.80, 1.0, smoothstep(12.0, 55.0, dist));
	// Moss, thatch and short blades, for the eye that looks at its feet
	float thatch = texture(noise, wpos.xz * vec2(2.3, 1.9)).x * 0.5 + texture(noise, wpos.zx * vec2(7.9, 6.1)).y * 0.5;
	turf *= mix(1.0, mix(0.45, 1.5, smoothstep(0.32, 0.68, thatch)), smoothstep(40.0, 8.0, dist));
	turf = mix(turf, vec3(0.36, 0.34, 0.14), smoothstep(0.60, 0.80, texture(noise, wpos.xz * 1.1 + 0.3).z) * 0.22);
	vec2 erh;
	vec3 en = sample_nrh(earth_nrh, pl, 0.42, n, 0.8, erh);
	col = mix(col, turf, grass); wn = normalize(mix(wn, en, grass)); rough = mix(rough, 0.95, grass);

	// Trodden earth and the yard's gravel
	// Two sizes of it, swapped by the metre, so that nobody sees it repeat
	vec3 e = mix(sample_color(earth_albedo, pl, 0.42).rgb, sample_color(earth_albedo, pl, 0.137).rgb, smoothstep(0.38, 0.62, mid.y));
	e = min(e, vec3(0.42)) ;
	float path = smoothstep(0.25, 0.6, mask.g + (erh.y - 0.5) * 0.5) * smoothstep(0.55, 0.75, n.y);
	col = mix(col, e * vec3(1.25, 1.02, 0.78) * mix(0.8, 1.15, mid.x), path * 0.9); wn = normalize(mix(wn, mix(n, en, 0.5), path)); rough = mix(rough, 0.93, path);

	// Sand: rippled, dark where it is wet, shells in the hollows
	float sand = smoothstep(0.3, 0.7, mask.b + (rh.y - 0.5) * 0.4) * smoothstep(0.55, 0.8, n.y);
	if (sand > 0.01) {
		float r = wpos.x * 3.2 + (mid.x - 0.5) * 9.0 + (fine.y - 0.5) * 1.2;
		float ripple = sin(r * 2.4) * smoothstep(1.2, -0.6, wpos.y);
		vec2 grit;
		vec3 fn = sample_nrh(fines_nrh, pl, 0.55, n, 1.0, grit);
		vec3 sn = normalize(fn + vec3(cos(r * 2.4) * 0.16 * smoothstep(1.2, -0.6, wpos.y), 0.0, 0.0));
		vec3 s = sand_a * mix(0.82, 1.12, macro.y) * mix(0.78, 1.18, grit.y) * (1.0 + ripple * 0.05);
		s = mix(s, vec3(0.42, 0.36, 0.30), smoothstep(0.62, 0.74, mid.y * 0.5 + fine.z * 0.5) * 0.45);
		col = mix(col, s, sand); wn = normalize(mix(wn, sn, sand)); rough = mix(rough, 0.9, sand);
	}

	// and lies against the foot of the cliffs, as high as the wind has thrown it
	if (n.y < 0.75) {
		vec2 front = wpos.xz + normalize(n.xz + vec2(1e-4)) * 1.6;
		float pile = textureLod(ground_m, ground_uv(front), 0.0).b * smoothstep(1.25, 0.35, wpos.y - ground_height(front) + (mid.x - 0.5) * 1.6 + (rh.y - 0.5) * 0.7) * smoothstep(-0.2, 0.25, n.y);
		col = mix(col, sand_a * mix(0.75, 1.05, fine.x), pile * 0.9); rough = mix(rough, 0.95, pile);
		sand = max(sand, pile);
	}

	// Until last night the sea stood at 0. Below that everything is still wet, weedy and new to the light.
	float line = wpos.y + (mid.x - 0.5) * 1.3 + (fine.x - 0.5) * 0.35;
	float drowned = smoothstep(0.25, -0.25, line);
	if (drowned > 0.0) {
		// Laid on from three sides, in the cracks first; it hangs in strings only from a sheer wall
		vec4 tuft = sample_noise(noise, pl, 0.42);
		float strings = texture(noise, vec2(run * 0.55, wpos.y * 0.22)).x;
		float hang = smoothstep(0.42, 0.56, mix(tuft.x, strings, smoothstep(0.45, 0.20, abs(n.y)) * 0.7) * 0.6 + mid.y * 0.35 + (0.5 - rh.y) * 0.55);
		vec3 w = mix(weed, vec3(0.17, 0.22, 0.06), smoothstep(0.45, 0.65, mid.z)) * (0.6 + 0.8 * fine.y) * mix(0.55, 1.45, rh.y);
		float bare = 1.0 - sand;
		col = mix(col, mix(col * 0.62, w, hang * 0.85), drowned * bare);
		// A salt-white crust of barnacles marks the old line itself
		float crust = exp(-pow((line + 0.05) / 0.30, 2.0)) * smoothstep(0.50, 0.62, fine.w * 0.4 + mid.x * 0.4 + rh.y * 0.35) * mix(1.0, 0.35, smoothstep(0.55, 0.9, n.y)) * bare;
		col = mix(col, vec3(0.66, 0.62, 0.53), crust * 0.62);
		rough = mix(rough, mix(0.42, 0.28, hang), drowned * bare);
	}
	float damp = smoothstep(sea_level + 1.35, sea_level + 0.35, wpos.y + (mid.x - 0.5) * 0.7);
	col *= mix(1.0, 0.48, damp);
	rough = mix(rough, 0.16, damp * mix(0.6, 0.95, sand)); wn = normalize(mix(wn, n, damp * 0.55 * sand));

	// Down the blowhole the hide turns to throat, and the daylight gives out
	float throat = smoothstep(3.9, 3.3, distance(wpos.xz, vec2(-5.0, 18.0))) * smoothstep(45.1, 43.6, wpos.y);
	float deep = smoothstep(44.4, 38.0, wpos.y);
	col = mix(col, vec3(0.42, 0.13, 0.12) * (0.5 + 0.7 * fine.x), throat * 0.85) * mix(1.0, 0.05, throat * deep);
	rough = mix(rough, 0.35, throat);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	AO = mix(0.35, 1.0, open) * mix(0.8, 1.0, rh.y);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
