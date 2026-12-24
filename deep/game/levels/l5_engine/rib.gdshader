shader_type spatial;
// The great ribs of the Workings: old, brown in the grain, pale only where the light has worn them.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
global uniform vec3 gloom;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D nrh_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 wnormal;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 n = normalize(wnormal); Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos)); vec2 rh;
	vec3 wn = sample_nrh(nrh_map, pl, 0.42, n, 1.1, rh); vec4 a = sample_noise(noise, pl, 0.09), b = sample_noise(noise, pl, 0.5);
	vec3 c = mix(vec3(0.13, 0.075, 0.045), vec3(0.50, 0.40, 0.28), smoothstep(0.25, 0.8, rh.y * 0.6 + a.x * 0.6 - 0.1)) * mix(0.55, 1.1, b.y);
	c *= mix(0.35, 1.0, smoothstep(-0.7, 0.5, n.y));		// soot under, light on top
	ALBEDO = c; ROUGHNESS = mix(0.85, 0.5, rh.y); SPECULAR = 0.35; EMISSION = gloom * c * (0.25 + 0.6 * clamp(n.y * 0.5 + 0.5, 0.0, 1.0)); NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
