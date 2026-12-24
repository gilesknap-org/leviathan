shader_type spatial;
// Skin of a floating cap: pale, wet, veined with light from the middle to the rim.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
uniform float tint = 0.4;
varying vec3 at;

float vein(float a, float r, float n) {
	float bend = sin(r * 7.0 + n) * 0.12;
	float d = abs(fract((a + bend / 6.283) * n) - 0.5) * 2.0;
	return smoothstep(0.86, 1.0, d) * smoothstep(0.05, 0.3, r);
}

void vertex() { at = VERTEX; }

void fragment() {
	float a = UV.x, r = min(UV.y, 1.0), below = smoothstep(0.98, 1.1, UV.y);
	vec3 light = mix(vec3(0.05, 0.42, 1.0), vec3(0.12, 1.0, 0.62), tint);
	float rings = 0.5 + 0.5 * sin(r * 34.0 + sin(a * 31.0) * 0.6);
	float v = max(vein(a, r, 13.0), vein(a + 0.02, r, 29.0) * smoothstep(0.45, 0.7, r) * 0.6);
	float rim = smoothstep(0.84, 1.0, r) * (1.0 - below);
	ALBEDO = mix(vec3(0.10, 0.16, 0.17), vec3(0.30, 0.38, 0.36), rings * 0.35 + rim * 0.5) * (1.0 - 0.4 * v);
	EMISSION = light * (v * 0.10 + rim * 0.55 + below * 0.05) * (0.8 + 0.5 * pulse);
	ROUGHNESS = 0.28 + rings * 0.12;
	SPECULAR = 0.5;
	SSS_STRENGTH = 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
