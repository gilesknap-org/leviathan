shader_type spatial;
render_mode unshaded;
uniform int game = 0;
uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);
uniform float lit = 0.1;
float box(vec2 p, vec2 at, vec2 size) { vec2 d = abs(p - at) - size; return step(max(d.x, d.y), 0.0); }
void fragment() {
	vec2 p = floor(UV * vec2(64.0, 52.0)) / vec2(64.0, 52.0); float t = floor(TIME * 12.0) / 12.0; vec3 c = vec3(0.02, 0.02, 0.05); int g = game % 5;
	if (g == 0) { for (int i = 0; i < 5; i++) for (int k = 0; k < 3; k++) c += tint * box(p, vec2(0.16 + float(i) * 0.15 + 0.06 * sin(t), 0.2 + float(k) * 0.13), vec2(0.045, 0.035)); c += vec3(1.0, 0.9, 0.3) * box(p, vec2(0.5 + 0.35 * sin(t * 1.3), 0.88), vec2(0.06, 0.025)); }
	else if (g == 1) { float road = 0.5 + 0.18 * sin(p.y * 5.0 + t * 2.0); c = mix(vec3(0.1, 0.6, 0.2), vec3(0.2), step(abs(p.x - road), 0.08 + p.y * 0.25)); c += vec3(1.0) * step(abs(p.x - road), 0.012) * step(0.5, fract(p.y * 8.0 - t * 4.0)); c = mix(vec3(0.3, 0.6, 1.0), c, step(0.3, p.y)); c += tint * box(p, vec2(road, 0.85), vec2(0.06, 0.05)); }
	else if (g == 2) { c += tint * box(p, vec2(0.08, 0.5 + 0.3 * sin(t * 2.0)), vec2(0.02, 0.1)) + tint * box(p, vec2(0.92, 0.5 + 0.3 * sin(t * 2.3)), vec2(0.02, 0.1)) + vec3(1.0) * box(p, vec2(abs(fract(t * 0.4) * 2.0 - 1.0) * 0.8 + 0.1, abs(fract(t * 0.53) * 2.0 - 1.0) * 0.8 + 0.1), vec2(0.018)); c += vec3(0.4) * step(abs(p.x - 0.5), 0.008) * step(0.5, fract(p.y * 10.0)); }
	else if (g == 3) { float depth = fract(t * 0.2) * 0.6; c = mix(vec3(0.45, 0.25, 0.1), vec3(0.3, 0.7, 1.0), step(p.y, 0.25)); c *= 0.8 + 0.4 * step(0.5, fract(p.x * 6.0 + floor(p.y * 9.0) * 0.5)); c = mix(c, vec3(0.05), box(p, vec2(0.5, 0.25 + depth * 0.5), vec2(0.05, depth * 0.5))); c += vec3(1.0, 0.8, 0.1) * box(p, vec2(0.5, 0.25 + depth), vec2(0.05, 0.05)); }
	else { vec2 q = p - 0.5; float a = atan(q.y, q.x); c += tint * step(0.5, fract(a * 1.9 + length(q) * 5.0 - t)) * 0.7; c += vec3(1.0, 0.3, 0.5) * step(length(q), 0.12 + 0.03 * sin(t * 5.0)); }
	float scan = 0.75 + 0.25 * step(0.5, fract(UV.y * 104.0)); ALBEDO = c * scan * lit * 2.2;
}
