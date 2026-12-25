shader_type spatial;
// One lip of green water that comes in over the port rail as the bow goes under: a strip that climbs the side, curls over,
// falls inboard and breaks white, from the stem aft. The mesh carries only how far along (x) and how far over (y).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec2 lip = vec2(-99.0, 0.0);        // when, how hard
uniform mat4 from_boat;
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 lies;                          // along, over, how much is left
varying vec3 out_of;
varying vec3 world;

float soft(vec2 p) { return sin(p.x * 1.7 + sin(p.y * 1.3)) * 0.5 + sin(p.x * 3.9 - p.y * 2.7 + 1.0) * 0.3 + sin(p.x * 8.3 + p.y * 6.1) * 0.2; }
// Where the water is at a place of the strip, in the boat's own space
vec3 lie(vec2 g, float age) {
	float a = age - g.x * 0.40, much = lip.y * pow(max(sin(3.1416 * clamp(g.x * 0.94 + 0.05, 0.0, 1.0)), 0.0), 0.7);
	float head = smoothstep(0.0, 0.62, a), tail = smoothstep(0.40, 1.25, a), s = mix(tail, head, g.y);
	float z = -6.55 + g.x * 2.6 + max(a, 0.0) * 0.8 * s, t = clamp(-z / 7.0, 0.0, 0.985);
	float half_wide = 2.42 * pow(1.0 - pow(clamp((t - 0.05) / 0.95, 0.0, 1.0), 2.9), 0.62);
	float deck = 0.92 + 0.95 * pow(t, 2.1), rail = deck + 0.72 + 0.28 * smoothstep(0.35, 0.95, t);
	vec2 p0 = vec2(half_wide + 0.42, rail - 0.75), p1 = vec2(half_wide + 0.30, rail + 0.75 * much), p2 = vec2(half_wide - 0.45, rail + 0.62 * much), p3 = vec2(max(half_wide - 0.85, 0.1), deck + 0.10);
	float r = 1.0 - s; vec2 q = p0 * r * r * r + p1 * 3.0 * r * r * s + p2 * 3.0 * r * s * s + p3 * s * s * s;
	float wave = soft(vec2(g.x * 9.0, s * 5.0 - clock * 4.0)) * 0.07 * much;
	return vec3(-(q.x + wave), q.y + wave * 0.8, z);
}
void vertex() {
	vec2 g = VERTEX.xy; float age = clock - lip.x;
	vec3 p = lie(g, age), u = lie(g + vec2(0.02, 0.0), age) - p, v = lie(g + vec2(0.0, 0.03), age) - p;
	out_of = normalize(mat3(from_boat) * (cross(v, u) + vec3(0.0, 1e-5, 0.0)));
	world = (from_boat * vec4(p, 1.0)).xyz;
	float a = age - g.x * 0.40;
	lies = vec3(g, smoothstep(0.0, 0.10, a) * smoothstep(1.55, 0.95, a) * step(0.01, lip.y));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (age < 0.0 || age > 2.4) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	vec3 n = normalize(out_of), v = normalize(CAMERA_POSITION_WORLD - world);
	vec2 run = vec2(lies.x * 2.2, lies.y * 0.9 - clock * 0.9);
	float lace = texture(foam_map, run * vec2(1.0, 0.45)).r * 0.55 + texture(foam_map, run * vec2(2.7, 1.1) + 0.4).r * 0.45;
	n = normalize(n + vec3(lace - 0.5, 0.0, texture(foam_map, run * 1.6).b - 0.5) * 0.7);
	if (dot(n, v) < 0.0) n = -n;
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) + sky_glow(vec3(0.0, 0.1, -1.0)) * 0.8;
	// The head of it breaks, and so does the edge where it tears off the sea
	float white = smoothstep(0.55, 1.20, lies.y * 0.62 + lace * 0.80) + smoothstep(0.80, 1.0, lace + (1.0 - lies.z) * 0.3) * 0.6;
	white = clamp(white, 0.0, 1.0);
	vec3 green = above * vec3(0.13, 0.33, 0.31) * (0.55 + 0.9 * lace) + LANTERN * in_beam(world) * vec3(0.02, 0.05, 0.04);
	vec3 col = mix(green + sky_glow(reflect(-v, n)) * f, above * vec3(1.05, 1.16, 1.18) * (0.6 + 0.7 * lace), white);
	float ends = smoothstep(0.0, 0.10, lies.x) * smoothstep(1.0, 0.86, lies.x);
	float torn = smoothstep(0.02, 0.30, lies.z * 1.25 - (1.0 - lace) * (1.0 - lies.z * 0.55) * 0.9);
	float front = smoothstep(1.0, 0.90 - 0.25 * lace, lies.y);
	ALBEDO = col;
	ALPHA = clamp(ends * torn * front * mix(0.86, 0.97, white), 0.0, 1.0);
}
