shader_type spatial;
// A dome of low cloud. Drawn like anything else, so the light it casts is not worked out again with every flash.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Behind everything, however near the camera's far plane is
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0); POSITION.z = POSITION.w * 1e-7;
}
float cloud(vec2 p, float t) {
	float a = texture(noise, p * 0.037 + vec2(0.0, t)).x, b = texture(noise, p * 0.101 + vec2(t * 0.4, t * 1.5) + a * 0.05).y;
	float c = texture(noise, p * 0.27 + vec2(-t, t * 2.2) + b * 0.04).z, e = texture(noise, p * 0.71 + vec2(t, t * 3.0)).x;
	return a * 0.50 + b * 0.27 + c * 0.15 + e * 0.08;
}
void fragment() {
	vec3 d = normalize(world - CAMERA_POSITION_WORLD);
	float h = max(d.y, 0.0);
	vec2 p = d.xz / (h + 0.11) * 1.9; float t = clock * 0.0060;
	float c = cloud(p, t);
	float thick = smoothstep(0.34, 0.66, c);
	// Lit from inside: the thin parts let through more, and the light has a middle
	float under = clamp((c - cloud(p + normalize(flash_dir.xz + 1e-4) * 0.35, t)) * 3.0 + 0.5, 0.0, 1.0);
	vec3 col = sky_glow(d) * mix(1.45, 0.55, thick);
	float near = max(dot(d, normalize(flash_dir)), 0.0);
	col += BOLT * flash * (0.035 + 1.05 * pow(near, 6.0)) * mix(1.0, 0.22, thick) * mix(0.55, 1.35, under);
	// Curtains of rain under the cloud
	float veil = texture(noise, vec2(atan(d.x, d.z) * 1.7 + clock * 0.004, h * 0.35 + 0.1)).y;
	vec3 low = sky_glow(vec3(d.x, 0.035, d.z));
	col = mix(col, low * mix(0.75, 1.15, veil), exp(-h * 9.0));
	ALBEDO = col;
}
