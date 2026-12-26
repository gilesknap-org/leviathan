shader_type spatial;
// Props of living tissue: growths, sacs, bone. Vertex colour B is wetness.
render_mode diffuse_burley, specular_schlick_ggx;
#include "biplanar.gdshaderinc"
// What the eye makes out in the dark, set by the level's look. Global illumination replaces ambient light, so shaders add it.
global uniform vec3 gloom;
global uniform float pulse;
global uniform float breath;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.9, 0.75, 0.72);
uniform float albedo_mix = 1.0;
uniform float scale = 1.2;
uniform float relief = 1.0;
uniform float roughness = 0.4;
uniform float translucency = 0.6;
uniform vec3 glow : source_color = vec3(1.0, 0.25, 0.12);
uniform float glow_energy = 0.0;
uniform float swell = 0.02;
varying vec3 wpos;
varying vec3 wnormal;

// Godot takes whatever names TIME in vertex() itself for moving, and draws all shadows near it in every picture
float now() {
	return TIME;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	VERTEX += NORMAL * swell * (0.6 * sin(now() * 0.9 + wpos.x * 1.7 + wpos.z * 1.3) + pulse);
}

void fragment() {
	vec3 n = normalize(wnormal);
	Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos));
	vec2 rh; vec3 wn = sample_nrh(nrh_map, pl, scale, n, relief, rh);
	vec3 c = mix(tint, sample_color(albedo_map, pl, scale).rgb * tint * 1.5, albedo_mix) * mix(0.7, 1.25, sample_noise(noise, pl, 0.4).x);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = c; ROUGHNESS = mix(roughness, 0.12, COLOR.b * 0.7); SPECULAR = 0.6;
	SSS_STRENGTH = translucency; BACKLIGHT = c * translucency * 0.8;
	EMISSION = gloom * c + glow * glow_energy * (0.35 + 0.65 * rim + rh.y * 0.5) * (0.6 + 0.5 * pulse);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
