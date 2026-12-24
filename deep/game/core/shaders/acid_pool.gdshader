shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Blisters that swell, thin out and burst, each in its own time.
float blister(vec2 p) {
	vec2 cell = floor(p);
	float own = hash(cell + 7.3);
	float age = fract(TIME * (0.35 + own * 0.5) + own * 9.0);
	vec2 middle = 0.5 + 0.22 * vec2(hash(cell) - 0.5, hash(cell + 3.1) - 0.5) * 2.0;
	float size = 0.27 * sqrt(age) * (0.4 + own * 0.6), far = length(fract(p) - middle);
	return smoothstep(size, size - 0.05, far) * mix(0.25, 1.0, smoothstep(size - 0.12, size, far)) * step(age, 0.94) * step(0.35, own);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 w = (NODE_POSITION_WORLD.xz + p * 2.0) * 1.7;
	w += 0.5 * vec2(noise(w.yx * 0.9 + 4.0), noise(w * 0.9 - TIME * 0.05));
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * w;
	float n = noise(w + TIME * 0.12) * 0.5 + noise(turned * 2.3 - TIME * 0.2) * 0.3 + noise(w * 5.1 + 9.0) * 0.2;
	float edge = 1.0 - smoothstep(0.62, 0.8, length(p) + (n - 0.5) * 0.42);
	float bubble = max(blister(turned * 3.1), blister(w * 5.3 + 2.7));
	float rim = edge * smoothstep(0.4, 0.75, length(p) + (n - 0.5) * 0.42);
	ALBEDO = mix(vec3(0.16, 0.26, 0.01), vec3(0.62, 0.9, 0.08), n * 0.6 + rim * 0.5);
	EMISSION = vec3(0.5, 0.85, 0.05) * (0.12 + rim * 0.9 + bubble * 0.7) * strength;
	ROUGHNESS = 0.08;
	ALPHA = edge * strength * 0.9;
}
