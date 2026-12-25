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
uniform sampler2D pebble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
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

// The same stone in larger pieces and from elsewhere on the scan
Planes other(Planes p) {
	p.uv_a = p.uv_a * 0.61 + vec2(3.7, 8.1); p.uv_b = p.uv_b * 0.61 + vec2(5.3, 1.9);
	p.dxa *= 0.61; p.dya *= 0.61; p.dxb *= 0.61; p.dyb *= 0.61;
	return p;
}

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

	// Where people walk on bare stone: the shelf on the beach, and the yard inside its outline
	vec2 from = abs(wpos.xz - vec2(47.0, 10.0)) / vec2(25.0, 37.0);
	float yard = smoothstep(1.0, 0.93, pow(dot(from * from, from), 0.3333)) * step(wpos.x, 73.0) * smoothstep(3.0, 1.0, abs(wpos.y - 17.5));
	float walked = max(yard, smoothstep(3.0, 1.5, wpos.y)) * smoothstep(0.62, 0.85, n.y) * smoothstep(50.0, 20.0, dist);

	// Bare stone, unless something thick lies on it: three scans, and dark runs where the rain comes down the steep
	float steep = 1.0 - smoothstep(0.55, 0.85, n.y);
	float run = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
	float cover = max(smoothstep(0.54, 0.72, n.y - 0.11 + (mid.x - 0.5) * 0.12) * smoothstep(0.08, 0.45, mask.r + (fine.y - 0.5) * 0.35),
			smoothstep(0.3, 0.7, mask.b - 0.2) * smoothstep(0.55, 0.8, n.y));
	vec2 rh = vec2(0.8, 0.5);
	vec3 wn = n, col = vec3(0.3);
	if (cover < 0.985) {
		// Patches of two sizes with a narrow seam between them, so that no hillside shows the scan again and again
		float swap = smoothstep(0.46, 0.54, texture(noise, (wpos.xz + wpos.y * vec2(0.7, 0.4)) * 0.013).y + (mid.z - 0.5) * 0.12);
		col = stone_face(swap > 0.5 ? other(pl) : pl, n, macro, mid, dist, 1.25, wn, rh) * brightness;
		if (swap > 0.01 && swap < 0.99) {
			vec3 wn2; vec2 rh2;
			vec3 col2 = stone_face(swap > 0.5 ? pl : other(pl), n, macro, mid, dist, 1.25, wn2, rh2) * brightness;
			float share = min(swap, 1.0 - swap);
			col = mix(col, col2, share); wn = normalize(mix(wn, wn2, share)); rh = mix(rh, rh2, share);
		}
		// The hill over the yard has its beds too: pale and dark ones, dipping north, with a little green along the ledges
		float hill = smoothstep(14.0, 19.0, wpos.y) * smoothstep(15.0, 40.0, dist) * smoothstep(0.80, 0.50, n.y);
		if (hill > 0.01) {
			float bed = wpos.y + run * 0.24 + (macro.x - 0.5) * 9.0;
			float layer = texture(noise, vec2(run * 0.007, bed * 0.055)).x * 0.65 + texture(noise, vec2(run * 0.03 + 0.4, bed * 0.17)).y * 0.35;
			col *= mix(1.0, mix(0.62, 1.16, smoothstep(0.32, 0.68, layer)), hill * 0.85);
			float ledge = smoothstep(0.55, 0.66, texture(noise, vec2(run * 0.021, bed * 0.11 + 0.3)).z * 0.7 + mid.y * 0.3) * smoothstep(0.25, 0.55, n.y);
			col = mix(col, mix(turf_a, turf_b, mid.x) * 0.55, ledge * hill * 0.75);
		}
		if (dist < 16.0) {
			// The cracks and crumbs one sees when looking at one's own feet
			float close = smoothstep(16.0, 6.0, dist);
			vec2 dh;
			vec3 dn = sample_nrh(wall_nrh, pl, 1.07, n, 1.3, dh);
			float bit = dot(sample_color(wall_albedo, pl, 1.07).rgb, vec3(0.333)) / 0.18;
			col *= mix(1.0, clamp(bit, 0.4, 1.8) * mix(0.70, 1.18, smoothstep(0.25, 0.75, dh.y)), close * 0.85);
			wn = normalize(wn + (dn - n) * close);
			rh.y = mix(rh.y, mix(rh.y, dh.y, 0.5), close);
		}
		if (walked > 0.01) {
			// One scan as it is, cracks and all: too many layers over each other turn to watercolour
			vec2 sh;
			vec3 sn = sample_nrh(wall_nrh, pl, 0.41, n, 1.5, sh);
			vec3 slab = sample_color(wall_albedo, pl, 0.41).rgb;
			slab = mix(vec3(dot(slab, vec3(0.333))), slab, 0.7) * mix(vec3(0.98, 0.93, 0.82), vec3(1.18, 1.05, 0.86), yard) * mix(0.45, 1.25, smoothstep(0.2, 0.75, sh.y)) * mix(0.85, 1.15, macro.x);
			col = mix(col, slab, walked * 0.88); wn = normalize(mix(wn, sn, walked * 0.8)); rh = mix(rh, sh, walked * 0.8);
		}
		float plate = texture(noise, vec2(run * 0.23 + (mid.x - 0.5) * 0.35, wpos.y * 0.055 + macro.y * 0.5)).x;
		col *= mix(1.0, mix(0.55, 1.08, smoothstep(0.38, 0.56, plate + (rh.y - 0.5) * 0.15)), smoothstep(0.60, 0.30, abs(n.y)) * 0.7);
	}
	// Lichen, orange and grey-green, where the salt wind reaches
	float lichen = smoothstep(0.60, 0.72, mid.y * 0.5 + fine.x * 0.35 + rh.y * 0.25) * smoothstep(1.5, 8.0, wpos.y) * (1.0 - walked);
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

	// Grit and small stones: over all of the yard, and on the shelf where a hollow holds them
	if (dist < 45.0 && n.y > 0.7) {
		float loose = max(max(yard, path * 0.8), 0.7 * smoothstep(0.50, 0.30, rh.y) * smoothstep(3.0, 1.5, wpos.y)) * (1.0 - grass) * smoothstep(0.7, 0.9, n.y) * smoothstep(45.0, 25.0, dist);
		if (loose > 0.02) {
			vec2 ph;
			vec3 pn = sample_nrh(pebble_nrh, pl, 1.15, n, 1.4, ph);
			vec3 stones = min(sample_color(pebble_albedo, pl, 1.15).rgb, vec3(0.30)) * mix(vec3(1.00, 0.86, 0.68), vec3(1.25, 1.10, 0.90), mid.x) * mix(0.55, 1.15, smoothstep(0.12, 0.6, ph.y));
			float lies = smoothstep(0.50, 0.66, loose * 0.52 + (ph.y - 0.36) * 0.8 + (mid.y - 0.5) * 1.5 + (macro.z - 0.5) * 0.8);
			col = mix(col, stones, lies); wn = normalize(mix(wn, pn, lies)); rough = mix(rough, 0.92, lies); rh.y = mix(rh.y, ph.y, lies);
		}
	}

	// Sand: rippled, dark where it is wet, shells in the hollows
	float soft = mix(0.2, 0.05, smoothstep(25.0, 8.0, dist));
	float sand = smoothstep(0.5 - soft, 0.5 + soft, mask.b + (0.5 - rh.y) * 0.5 + (fine.x - 0.5) * 0.12) * smoothstep(0.55, 0.8, n.y);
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
		// Underfoot it keeps to the cracks and dries first
		hang = mix(hang, smoothstep(0.50, 0.58, tuft.x * 0.45 + mid.y * 0.35 + (0.5 - rh.y) * 0.75 + 0.06), walked);
		float bare = 1.0 - sand;
		col = mix(col, mix(col * mix(0.62, 0.80, walked), w, hang * 0.85), drowned * bare);
		// A salt-white crust of barnacles marks the old line itself
		float crust = exp(-pow((line + 0.05) / 0.30, 2.0)) * smoothstep(0.50, 0.62, fine.w * 0.4 + mid.x * 0.4 + rh.y * 0.35) * mix(1.0, 0.35, smoothstep(0.55, 0.9, n.y)) * bare;
		col = mix(col, vec3(0.66, 0.62, 0.53), crust * 0.62);
		rough = mix(rough, mix(mix(0.42, 0.28, hang), 0.72, walked), drowned * bare);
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
