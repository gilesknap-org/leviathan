shader_type spatial;
// The morning behind the panes: sea below, a low sun, long clouds. No picture needed.
render_mode unshaded, cull_disabled, shadows_disabled;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * 9.6, (1.0 - UV.y) * 7.2);
	float line = 1.25;
	vec3 sky = mix(vec3(1.0, 0.56, 0.24), vec3(0.32, 0.42, 0.62), smoothstep(line, 6.6, p.y));
	sky = mix(vec3(1.0, 0.78, 0.42), sky, smoothstep(0.0, 1.7, abs(p.y - line) + abs(p.x - 4.6) * 0.16));
	float cloud = soft(vec2(p.x * 0.55 + TIME * 0.012, p.y * 2.3)) * 0.6 + soft(vec2(p.x * 1.4 - TIME * 0.02, p.y * 5.0)) * 0.4;
	sky = mix(sky, vec3(0.62, 0.34, 0.34), smoothstep(0.52, 0.78, cloud) * 0.55 * smoothstep(line, 3.0, p.y));
	vec2 sun = p - vec2(4.6, line + 0.42);
	sky += vec3(1.0, 0.72, 0.36) * exp(-dot(sun, sun) * 2.2) * 2.6;
	sky = mix(sky, vec3(3.6, 2.7, 1.5), smoothstep(0.30, 0.27, length(sun)));
	float wave = soft(vec2(p.x * 3.0 + TIME * 0.2, p.y * 26.0 - TIME * 0.5));
	vec3 sea = mix(vec3(0.10, 0.17, 0.24), vec3(0.36, 0.27, 0.25), p.y / line);
	sea += vec3(1.4, 0.8, 0.36) * smoothstep(0.52, 0.9, wave) * exp(-abs(p.x - 4.6) * (1.6 - p.y * 0.7));
	ALBEDO = (p.y > line ? sky : sea) * 0.85;
}
