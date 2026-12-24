shader_type spatial;
// Her hide out of the water: cliff-like plates, weed at the waterline, wet to the shoulder. Seen from a long way off.
#include "res://world/shaders/biplanar.gdshaderinc"
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 own; varying vec3 own_n;
void vertex() { own = VERTEX; own_n = NORMAL; }
void fragment() {
	vec3 n = normalize(own_n); Planes pl = planes(own, n, dFdx(own), dFdy(own)); vec2 rh, bh;
	vec3 wn = sample_nrh(nrh_map, pl, 0.075, n, 1.5, rh), big = sample_nrh(nrh_map, pl, 0.018, n, 1.8, bh); wn = normalize(wn + (big - n));
	float far = sample_noise(noise, pl, 0.012).x, mid = sample_noise(noise, pl, 0.05).y;
	vec3 c = sample_color(albedo_map, pl, 0.075).rgb * mix(vec3(0.62, 0.60, 0.52), vec3(0.95, 0.86, 0.70), smoothstep(0.35, 0.65, far)) * mix(0.35, 1.2, bh.y);
	c = mix(c, vec3(0.10, 0.12, 0.035), smoothstep(0.52, 0.66, mid) * smoothstep(0.1, 0.7, n.y) * 0.8);
	ALBEDO = c * mix(0.35, 1.0, COLOR.a) * mix(1.0, 0.45, COLOR.b); ROUGHNESS = mix(0.85, 0.3, max(COLOR.b, smoothstep(0.4, 0.6, mid) * 0.5)); AO = COLOR.a;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(wn, 0.0)).xyz);
}
