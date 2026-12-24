shader_type spatial;
// Painted, bare or poured surfaces of the station. No UVs needed.
// Vertex colour: R edge wear, G grime, B wetness, A cavity.
render_mode diffuse_burley, specular_schlick_ggx;
#include "biplanar.gdshaderinc"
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
		spos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; snormal = normalize(MODEL_NORMAL_MATRIX * NORMAL); back = mat3(1.0);
	}
}

void fragment() {
	vec4 mask = no_colors ? vec4(0.0, 0.1, 0.0, 1.0) : COLOR;
	vec3 n = normalize(snormal);
	Planes pl = planes(spos, n, dFdx(spos), dFdy(spos));
	vec4 macro = sample_noise(noise, pl, 0.09);
	vec4 fine = sample_noise(noise, pl, 0.71);
	vec2 rh;
	vec3 wn = sample_nrh(nrh_map, pl, scale, n, relief, rh);
	vec3 base = tint;
	if (albedo_mix > 0.0) base = mix(tint, sample_color(albedo_map, pl, scale).rgb * tint * 1.6, albedo_mix);
	base *= mix(0.86, 1.12, macro.x);
	float rough = mix(roughness, clamp(roughness * rh.x * 1.8, 0.03, 1.0), rough_map);
	float metal = metallic;

	if (tile > 0.0) {
		vec2 g = abs(fract(pl.uv_a / tile + 0.5) - 0.5) * tile;
		float w = max(fwidth(pl.uv_a.x), fwidth(pl.uv_a.y)) + 0.0025;
		float line = 1.0 - smoothstep(0.002, 0.002 + w, min(g.x, g.y));
		vec2 id = floor(pl.uv_a / tile + 0.5);
		base *= 0.92 + 0.16 * fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
		base = mix(base, grout, line * 0.85); rough = mix(rough, 0.9, line);
	}

	// Paint goes first at edges, then in chips
	float edge = mask.r * (0.55 + 0.9 * fine.x) * wear;
	float bare = smoothstep(0.62, 0.78, edge + chips * (fine.y * 0.75 + macro.y * 0.55 - 0.18) * step(0.001, wear));
	float rusty = smoothstep(0.45, 0.62, macro.z * 0.6 + fine.z * 0.5);
	vec3 metal_c = mix(under, vec3(0.23, 0.10, 0.045), rusty * 0.8);
	base = mix(base, metal_c, bare); metal = mix(metal, under_metal * (1.0 - rusty * 0.85), bare); rough = mix(rough, mix(0.42, 0.85, rusty), bare);

	// Dirt in hollows and low down, runs below edges, dust on top
	float wall = 1.0 - smoothstep(0.35, 0.7, abs(n.y));
	float side = abs(n.x) > abs(n.z) ? spos.z : spos.x;
	float run = texture(noise, vec2(side * 0.85, spos.y * 0.045 + macro.x * 0.05)).y * texture(noise, vec2(side * 2.3, spos.y * 0.10)).x;
	float dirt = clamp((mask.g + (1.0 - mask.a) * 0.6) * (0.45 + 0.9 * macro.x) + smoothstep(0.24, 0.42, run) * wall * streaks * 0.55, 0.0, 1.0) * grime;
	dirt = clamp(dirt + smoothstep(0.5, 0.78, macro.y) * 0.28 * grime, 0.0, 0.92);
	base = mix(base, grime_color * (0.6 + 0.8 * fine.x), dirt * 0.8); rough = mix(rough, 0.88, dirt * 0.7); metal *= 1.0 - dirt * 0.7;

	float wet = clamp(mask.b + wetness, 0.0, 1.0);
	if (wet > 0.0) {
		float pool = n.y > 0.8 ? smoothstep(0.58, 0.40, macro.x + macro.y * 0.35 - wet * 0.32 + (rh.y - 0.5) * 0.12) * smoothstep(0.1, 0.5, wet) : 0.0;
		float film = wet * smoothstep(0.25, 0.6, fine.x * 0.4 + macro.y * 0.7);
		base *= mix(1.0, 0.5, max(film, pool)); rough = mix(mix(rough, 0.22, film * 0.8), 0.04, pool); wn = normalize(mix(wn, n, pool * 0.95)); metal *= 1.0 - pool;
	}

	ALBEDO = base * mix(0.6, 1.0, mask.a);
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = gloom * 0.7 * base * (1.0 - metal * 0.6) * (0.75 + 0.35 * (back * wn).y) * mask.a;
	AO = mask.a; AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(back * wn, 0.0)).xyz);
}
