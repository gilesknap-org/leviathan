shader_type spatial;
// Thin living sheets, ribs and vessels, lit from within. Vertex colour: R rib, G how freely it moves, B tone, A light behind.
// Textured in world space, so nothing stretches. Look straight through and it is pale and bright; look along it and it is dense.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "fever.gdshaderinc"
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D tissue : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 skin : source_color = vec3(0.42, 0.20, 0.22);
uniform vec3 dense : source_color = vec3(0.13, 0.04, 0.09);
uniform vec3 pale : source_color = vec3(1.0, 0.72, 0.62);
// Fixed light colour; black lets the place decide between rose and blue
uniform vec3 lamp : source_color = vec3(0.0);
uniform float energy = 1.0;
uniform float scale = 0.16;
uniform float relief = 0.8;
uniform float swell = 0.30;
uniform float flutter = 0.03;
uniform float sick_mask = 0.35;
uniform float through = 1.0;
uniform float current = 0.9;        // the beat seen running along it
varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(TIME * 0.9 + wpos.x * 0.9 + wpos.y * 0.6 + COLOR.b * 5.0);
	VERTEX += NORMAL * COLOR.g * (swell * breath + flutter * wave + 0.05 * pulse);
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Turned on its side, because the vessels of the texture run across and these sheets hang
	vec3 n = normalize(wnormal).yxz, at = wpos.yxz;
	Planes pl = planes(at, n, dFdx(at), dFdy(at));
	vec4 cloud = sample_noise(noise, pl, 0.043);
	Planes w = pl; vec2 warp = (sample_soft(noise, pl, 0.03, 4.0).xy - 0.5) * 2.2; w.uv_a += warp; w.uv_b += warp;
	vec4 v = sample_noise(veins, w, scale), v2 = sample_noise(veins, w, scale * 2.9);
	vec2 rh; vec3 wn = sample_nrh(tissue, w, scale * 1.4, n, relief, rh);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn.yxz, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0), rib = COLOR.r;
	float net = clamp(v.r * 0.85 + v.g * 0.16 + v2.g * 0.20, 0.0, 1.0);
	vec2 ill = sickness(wpos, sick_mask > 0.99 ? 1.0 : 0.0, cloud.x);
	float sick = ill.x;

	vec3 c = mix(skin * mix(0.7, 1.15, COLOR.b), dense, clamp(net * 0.8 + rib * 0.6, 0.0, 1.0)) * mix(0.6, 1.0, v.b);
	vec3 light = dot(lamp, vec3(1.0)) > 0.01 ? lamp : inner_light(wpos, cloud.y);
	float thin = pow(facing, 1.8) * (1.0 - 0.75 * net) * (1.0 - 0.95 * rib) * (0.65 + 0.35 * v.b) * mix(0.75, 1.0, cloud.z) * 1.05;
	// Deep colour where it is thick, washed out where it is thin
	vec3 glow = mix(light * light * 0.35, mix(light, light * pale * 1.6, 0.35), thin) * (0.05 + thin) * COLOR.a * energy * through;
	glow *= 0.85 + 0.28 * breath * COLOR.g + 0.22 * pulse;
	float run = fract(wpos.y * 0.045 - TIME / 9.0);
	glow += light * v.r * pow(run, 10.0) * current * COLOR.a;
	float rough = mix(0.30, 0.16, cloud.w);
	if (sick > 0.01) {
		vec3 bad = mix(vec3(0.015, 0.008, 0.028), vec3(0.085, 0.03, 0.11), v.b);
		vec3 fire = HOT * (pow(clamp(1.0 - v.b, 0.0, 1.0), 4.0) * 1.1 + thin * thin * 1.3) * COLOR.a * energy * (0.7 + 0.6 * pulse);
		c = mix(c, bad, sick); glow = mix(glow, fire, sick);
	}
	ALBEDO = c; ROUGHNESS = rough; SPECULAR = 0.6;
	SSS_STRENGTH = 0.4;
	EMISSION = glow + CURE * ill.y * 1.5 + gloom * c * 0.9 + vec3(0.5, 0.25, 0.28) * gloom * pow(clamp(1.0 - facing, 0.0, 1.0), 3.0) * 2.0;
}
