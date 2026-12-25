shader_type spatial;
// The radar's tube: rings, a sweep that leaves its light behind, and the sea's own echo round the boat.
uniform float at = 0.0;
uniform float power = 1.0;
const vec3 GLOW = vec3(0.16, 1.0, 0.52);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453);
}

float grain(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float sweep = at / 2.7;
	// How long ago the beam went over this place, in turns.
	float age = fract(sweep - turn);
	float round_ = floor(sweep - turn);
	float edge = fwidth(r) + 0.004;
	float rings = 0.0;
	for (int i = 1; i < 4; i++) {
		rings += 1.0 - smoothstep(0.0, edge, abs(r - 0.29 * float(i)));
	}
	float ahead = (1.0 - smoothstep(0.0, edge, abs(p.x))) * step(p.y, 0.0);
	// Echoes of the waves: many near the boat, each turn others, drawn as short arcs.
	vec2 cell = vec2(r * 34.0, turn * TAU * (5.0 + floor(r * 9.0) * 2.0));
	float sea = grain(cell + round_ * 17.3) * 0.65 + grain(cell * 2.3 + round_ * 5.1) * 0.35;
	sea = smoothstep(0.46 + r * 0.72, 0.70 + r * 0.72, sea) * smoothstep(0.03, 0.08, r);
	float after = exp(-age * 3.2);
	float beam = exp(-age * 60.0);
	float light = 0.012 + rings * 0.10 + ahead * 0.07 + sea * after * 0.75 + beam * 0.30 + after * 0.035;
	light *= 1.0 - smoothstep(0.90, 0.99, r);
	ALBEDO = vec3(0.006, 0.014, 0.011);
	ROUGHNESS = 0.18;
	EMISSION = mix(GLOW, vec3(0.7, 1.0, 0.85), clamp(sea * after - 0.5, 0.0, 0.5)) * light * power * 0.9;
}
