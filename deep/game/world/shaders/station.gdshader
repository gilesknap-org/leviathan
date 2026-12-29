shader_type spatial;
// Painted, bare or poured surfaces of the station. No UVs needed.
// Vertex colour: R edge wear, G grime, B wetness, A cavity.
render_mode diffuse_burley, specular_schlick_ggx;
#include "biplanar.gdshaderinc"
#include "age.gdshaderinc"
#include "rest.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.7);
uniform float albedo_mix : hint_range(0.0, 1.0) = 0.0;
uniform float scale = 0.6;
uniform float relief = 0.6;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.55;
uniform float rough_map : hint_range(0.0, 1.0) = 0.5;
uniform float wear : hint_range(0.0, 2.0) = 1.0;
uniform vec3 under : source_color = vec3(0.36, 0.33, 0.31);
uniform float under_metal = 0.75;
uniform float chips : hint_range(0.0, 1.0) = 0.25;
uniform float grime : hint_range(0.0, 2.0) = 1.0;
uniform vec3 grime_color : source_color = vec3(0.09, 0.07, 0.05);
uniform float streaks : hint_range(0.0, 2.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
// Tiles: size in metres, 0 for none
uniform float tile = 0.0;
uniform vec3 grout : source_color = vec3(0.12, 0.12, 0.11);
uniform bool local_space = false;
uniform bool no_colors = false;

varying vec3 spos;
varying vec3 snormal;
varying flat mat3 back;

void vertex() {
	if (local_space) {
		spos = VERTEX; snormal = NORMAL; back = MODEL_NORMAL_MATRIX;
	} else {
		spos = rest_place(VERTEX, MODEL_MATRIX); snormal = rest_normal(NORMAL, MODEL_NORMAL_MATRIX); back = mat3(1.0);
		if (moves()) for (int i = 0; i < 3; i++) back[i] = rest_to_now(back[i], MODEL_NORMAL_MATRIX);
	}
}

void fragment() {
	vec4 mask = no_colors ? vec4(0.0, 0.1, 0.0, 1.0) : COLOR;
	vec3 n = normalize(snormal);
	Planes pl = planes(spos, n, dFdx(spos), dFdy(spos));
	vec4 macro = sample_noise(noise, pl, 0.09);
	vec4 age = sample_color(wear_map, pl, 0.36);
	vec2 rh;
	vec3 wn = sample_nrh(nrh_map, pl, scale, n, relief, rh);
	vec3 base = tint;
	if (albedo_mix > 0.0) base = mix(tint, sample_color(albedo_map, pl, scale).rgb * tint * 1.6, albedo_mix);
	else base *= mix(0.88, 1.10, rh.y);
	base *= mix(0.84, 1.12, macro.x);
	float rough = mix(roughness, clamp(roughness * rh.x * 1.8, 0.03, 1.0), rough_map);
	float metal = metallic;
	float floorish = smoothstep(0.75, 0.95, n.y), seam = 0.0;

	if (tile > 0.0) {
		vec2 cell = pl.uv_a / tile + 0.5;
		vec2 id = floor(cell);
		vec2 g = abs(fract(cell) - 0.5) * tile;
		g = tile * 0.5 - g;
		float to_edge = min(g.x, g.y);
		vec2 px = fwidth(pl.uv_a);
		float w = max(px.x, px.y);
		// Joints are four millimetres wide, dirt and all; far off they fade instead of thickening, but late: they are what makes it a floor
		seam = (1.0 - smoothstep(0.002, 0.002 + max(w, 0.002), to_edge)) * clamp(0.011 / max(w, 0.001), 0.0, 1.0);
		vec2 h = fract(sin(vec2(dot(id, vec2(12.9, 78.2)), dot(id, vec2(39.3, 11.1)))) * 43758.5);
		base *= mix(0.76, 1.16, h.x * h.x);
		rough = clamp(rough + (h.y - 0.5) * 0.14, 0.05, 1.0);
		// No tile lies quite flat, and all have lost their sharp edge
		wn = normalize(wn + vec3(h.x - 0.5, 0.0, h.y - 0.5) * 0.022 * floorish);
		base = mix(base, grout, seam * 0.9); rough = mix(rough, 0.92, seam);
	}

	// Paint goes first at edges, then where damp got in
	float damp = smoothstep(0.60, 0.88, macro.z);
	vec2 bare = chipped(age.r, clamp((mask.r * 0.40 + chips * (0.012 + 0.22 * damp)) * wear, 0.0, 0.85));
	float rusty = smoothstep(0.30, 0.62, macro.w * 0.55 + age.g * 0.45);
	vec3 metal_c = mix(under, vec3(0.17, 0.070, 0.030) * (0.6 + 0.8 * age.a), rusty * 0.85 * under_metal);
	base = mix(base, base * 0.6 + under * 0.35, bare.y * 0.5);
	base = mix(base, metal_c, bare.x); metal = mix(metal, under_metal * (1.0 - rusty * 0.85), bare.x); rough = mix(rough, mix(0.42, 0.88, rusty), bare.x);
	rough = clamp(rough + (age.a - 0.5) * mix(0.20, 0.45, floorish) * (1.0 - metallic * 0.5), 0.04, 1.0);

	// Dirt in hollows and joints, rust and wash down the walls, foot-dirt on the floor
	float wall = 1.0 - smoothstep(0.35, 0.7, abs(n.y));
	base = mix(base, base * vec3(0.62, 0.42, 0.28), smoothstep(0.15, 0.8, age.b) * wall * streaks * (0.45 + 0.5 * damp));
	float share = clamp((mask.g + (1.0 - mask.a) * 0.6) * 0.85 + 0.08 + 0.16 * wall * smoothstep(0.35, 0.75, macro.y) + 0.45 * floorish * smoothstep(0.42, 0.72, macro.y) + seam * 0.4, 0.0, 1.0) * grime;
	float dirt = smoothstep(1.0 - share - 0.30 - 0.25 * floorish, 1.0 - share + 0.40, age.g) * min(share * 2.0, 1.0) * (1.0 - 0.40 * floorish);
	// From afar stains run into each other: a hard-edged patch the size of a door reads as camouflage
	float far = smoothstep(9.0, 34.0, -VERTEX.z);
	dirt = mix(dirt, 0.30 * share + 0.35 * dirt, far * wall);
	// Rain has washed it down in streaks, and bared ribs and corners still show from far off
	// Along the wall by the nearer axis: measured along the normal's own tangent, a round thing far from the origin gets a hundred fine stripes
	float along = abs(n.x) > abs(n.z) * 1.02 ? -sign(n.x) * spos.z : sign(n.z) * spos.x;
	float run = textureLod(noise, vec2(along * 0.55, spos.y * 0.03 + 0.3), clamp(log2(max(-VERTEX.z, 1.0) * 0.30), 0.0, 5.0)).y;
	base *= 1.0 - wall * min(grime * streaks, 1.0) * mix(0.35, 0.75, far) * smoothstep(0.42, 0.66, run);
	base = mix(base, under * 0.55, far * mask.r * min(wear, 1.0) * 0.55);
	base = mix(base, base * 0.22 + grime_color * 0.45, min(dirt, 0.92)); rough = mix(rough, 0.90, dirt * 0.7); metal *= 1.0 - dirt * 0.6;

	float wet = clamp(mask.b + wetness, 0.0, 1.0);
	if (wet > 0.0) {
		float pool = n.y > 0.8 ? smoothstep(0.58, 0.40, macro.x + macro.y * 0.35 - wet * 0.32 + (rh.y - 0.5) * 0.12) * smoothstep(0.1, 0.5, wet) : 0.0;
		float film = wet * smoothstep(0.25, 0.6, age.g * 0.4 + macro.y * 0.7);
		base *= mix(1.0, 0.5, max(film, pool)); rough = mix(mix(rough, 0.22, film * 0.8), 0.04, pool); wn = normalize(mix(wn, n, pool * 0.95)); metal *= 1.0 - pool;
	}

	ALBEDO = base * mix(0.6, 1.0, mask.a);
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = gloom * 0.7 * base * (1.0 - metal * 0.3) * (0.75 + 0.35 * (back * wn).y) * mask.a;
	AO = mask.a; AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(back * wn, 0.0)).xyz);
}
