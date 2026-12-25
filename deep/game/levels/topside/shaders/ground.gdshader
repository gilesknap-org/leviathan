shader_type spatial;
// Her back. Hide like bark on the steep, turf on the shoulders, sand where she has risen out of the sea, and the old
// tide line, bleached and hung with weed. Vertex colour as in rock.gdshader: A up to 0.72 openness, above that edges.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "swell.gdshaderinc"

uniform sampler2D hide_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hide_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 hide_dark : source_color = vec3(0.30, 0.29, 0.29);
uniform vec3 hide_light : source_color = vec3(0.70, 0.66, 0.60);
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

	// Hide: long plates running down the slope, split like oak bark
	float steep = 1.0 - smoothstep(0.55, 0.85, n.y);
	vec2 rh;
	vec3 wn = sample_nrh(hide_nrh, pl, 0.17, n, 1.5, rh);
	vec2 rh2;
	vec3 wn2 = sample_nrh(hide_nrh, pl, 0.052, n, 1.6, rh2);
	wn = normalize(wn + (wn2 - n) * 0.9);
	vec3 tex = sample_color(hide_albedo, pl, 0.17).rgb;
	float run = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
	vec2 bark_uv = vec2(run * 0.23 + (mid.x - 0.5) * 0.35, wpos.y * 0.055 + macro.y * 0.5);
	float plate = texture(noise, bark_uv).x * 0.6 + texture(noise, bark_uv * vec2(2.7, 2.1)).y * 0.4;
	float split = smoothstep(0.40, 0.52, plate) * (1.0 - smoothstep(0.60, 0.72, plate) * 0.0);
	vec3 col = mix(hide_dark, hide_light, clamp(macro.x * 0.9 + rh2.y * 0.6 - 0.25, 0.0, 1.0)) * mix(vec3(0.75), tex * 2.1, 0.75);
	col *= mix(1.0, mix(0.34, 1.12, split), steep * 0.85);
	// Lichen, orange and grey-green, where the salt wind reaches
	float lichen = smoothstep(0.55, 0.72, mid.y * 0.6 + fine.x * 0.45) * smoothstep(1.5, 8.0, wpos.y);
	col = mix(col, mix(vec3(0.46, 0.42, 0.24), vec3(0.60, 0.33, 0.08), smoothstep(0.55, 0.7, macro.z)), lichen * 0.42);
	// Bird-white under the ledges of the cliffs
	float white = smoothstep(0.50, 0.66, texture(noise, vec2(run * 0.19 + mid.x * 0.4, wpos.y * 0.05 + mid.y * 0.3)).z * 0.75 + fine.x * 0.25) * smoothstep(0.56, 0.66, texture(noise, wpos.xz * 0.011 + wpos.y * 0.02).w) * steep * smoothstep(5.0, 9.0, wpos.y);
	col = mix(col, vec3(0.56, 0.54, 0.49), white * 0.26);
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
		vec3 sn = normalize(n + vec3(cos(r * 2.4) * 0.16 * smoothstep(1.2, -0.6, wpos.y), 0.0, 0.0) + (en - n) * 0.35);
		vec3 s = sand_a * mix(0.82, 1.12, macro.y) * (0.93 + 0.12 * fine.x) * (1.0 + ripple * 0.05);
		s = mix(s, vec3(0.42, 0.36, 0.30), smoothstep(0.62, 0.74, mid.y * 0.5 + fine.z * 0.5) * 0.45);
		col = mix(col, s, sand); wn = normalize(mix(wn, sn, sand)); rough = mix(rough, 0.9, sand);
	}

	// Until last night the sea stood at 0. Below that everything is still wet, weedy and new to the light.
	float line = wpos.y + (mid.x - 0.5) * 1.3 + (fine.x - 0.5) * 0.35;
	float drowned = smoothstep(0.25, -0.25, line);
	if (drowned > 0.0) {
		float hang = smoothstep(0.36, 0.56, texture(noise, vec2(run * 0.55, wpos.y * 0.12)).x * 0.7 + mid.y * 0.4);
		vec3 w = mix(weed, vec3(0.20, 0.27, 0.07), smoothstep(0.45, 0.65, mid.z)) * (0.6 + 0.8 * fine.y);
		float bare = 1.0 - sand;
		col = mix(col, mix(col * 0.55, w, hang), drowned * bare);
		// A salt-white crust of barnacles marks the old line itself
		float crust = exp(-pow((line + 0.05) / 0.30, 2.0)) * smoothstep(0.42, 0.62, fine.w * 0.6 + mid.x * 0.5) * bare;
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
