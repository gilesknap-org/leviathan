shader_type spatial;
// Green water on the foredeck: comes over the stem, runs aft, heaps against the wheelhouse and drains through the scuppers.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec4 throws[4];
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 deck;
varying float deep;
float depth_at(float z, float x) {
	float sum = 0.012;                                 // it is never dry in this weather
	for (int i = 0; i < 4; i++) {
		float age = clock - throws[i].x - 0.18; if (age < 0.0 || age > 6.0) continue;
		float front = -7.0 + age * 5.5;
		float body = smoothstep(front + 0.5, front - 0.9, z) * exp(-max(age - 0.4, 0.0) * 1.1);
		float heap = exp(-(z + 3.95) * (z + 3.95) / 0.2025) * smoothstep(0.45, 0.75, age) * exp(-max(age - 0.7, 0.0) * 2.4) * 0.9;
		sum += throws[i].y * (body * (0.22 + 0.10 * sin(z * 3.1 - clock * 6.0 + x * 1.7)) + heap * 0.30);
	}
	return sum;
}
void vertex() {
	deck = VERTEX.xz;
	deep = depth_at(VERTEX.z, VERTEX.x);
	VERTEX.y += deep;
	float e = 0.08;
	NORMAL = normalize(vec3(deep - depth_at(VERTEX.z, VERTEX.x + e), e, deep - depth_at(VERTEX.z + e, VERTEX.x)));
}
void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 run = deck + vec2(0.0, -clock * 1.6 * smoothstep(0.02, 0.15, deep));
	float lace = texture(foam_map, run / 2.4).r, small = texture(foam_map, run / 0.9 + 0.3).r;
	float white = smoothstep(0.75, 0.35, 1.0 - deep * 2.4) * smoothstep(0.45, 0.95, lace * 0.6 + small * 0.45) * 0.8;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(lace - 0.5, 0.0, small - 0.5) * 0.35);
	float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) + BOLT * flash * 0.05;
	EMISSION = mix(sky_glow(reflect(-v, n)) * f + above * vec3(0.06, 0.12, 0.12), vec3(0.75, 0.82, 0.84) * above * 1.3, white);
	ALBEDO = mix(vec3(0.01, 0.02, 0.022), vec3(0.20, 0.23, 0.24), white);
	ROUGHNESS = mix(0.08, 0.7, white);
	ALPHA = clamp(max(deep * 5.0, white) + 0.12, 0.0, 0.96);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
