shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 w = (NODE_POSITION_WORLD.xz + p * 2.0) * 1.7;
	float n = noise(w + TIME * 0.12) * 0.6 + noise(w * 2.7 - TIME * 0.2) * 0.4;
	float edge = 1.0 - smoothstep(0.62, 0.8, length(p) + (n - 0.5) * 0.42);
	float bubble = smoothstep(0.74, 0.8, noise(w * 6.0 + vec2(0.0, TIME * 0.7)));
	float rim = edge * smoothstep(0.4, 0.75, length(p) + (n - 0.5) * 0.42);
	ALBEDO = mix(vec3(0.16, 0.26, 0.01), vec3(0.62, 0.9, 0.08), n * 0.6 + rim * 0.5);
	EMISSION = vec3(0.5, 0.85, 0.05) * (0.25 + rim * 1.4 + bubble * 1.6) * strength;
	ROUGHNESS = 0.08;
	ALPHA = edge * strength * 0.9;
}
