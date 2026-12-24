shader_type spatial;
// The lid over the blowhole: a ring of muscle that draws back when she lets it. Radius in UV.x, turn in UV.y.
render_mode cull_disabled, specular_schlick_ggx;
global uniform float breath;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float radius = 3.4;
uniform vec3 skin : source_color = vec3(0.42, 0.30, 0.31);
uniform vec3 inner : source_color = vec3(0.62, 0.26, 0.28);
varying float ridge;

void vertex() {
	float r = UV.x, a = UV.y * 6.28318;
	float hole = mix(0.02, 0.80, open) + 0.015 * breath * open;
	float fold = abs(sin(a * 9.0 + sin(a * 4.0) * 0.5));
	float at = mix(hole, 1.0, r);
	ridge = fold * (1.0 - r) * (1.0 - 0.45 * open);
	float dome = (1.0 - at * at) * mix(0.55, 0.12, open) * (1.0 + 0.25 * breath);
	VERTEX = vec3(cos(a) * at * radius, dome + ridge * 0.24 + 0.15 * open * smoothstep(0.5, 0.0, r), sin(a) * at * radius);
	NORMAL = normalize(vec3(cos(a) * at * 0.8, 1.0, sin(a) * at * 0.8) + vec3(-sin(a), 0.0, cos(a)) * cos(a * 18.0) * 0.6 * (1.0 - r));
}

void fragment() {
	float grain = texture(noise, vec2(UV.y * 9.0, UV.x * 1.3)).x;
	ALBEDO = mix(inner, skin, smoothstep(0.0, 0.45, UV.x + (grain - 0.5) * 0.3)) * mix(0.55, 1.15, ridge * 2.0 + grain * 0.5);
	ROUGHNESS = mix(0.24, 0.6, UV.x);
	SPECULAR = 0.6;
	SSS_STRENGTH = 0.3;
	EMISSION = inner * 0.05 * (1.0 - UV.x);
}
