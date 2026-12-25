shader_type spatial;
// Hairs and fingers on the floor. Vertex colour: R how far up (0 root, 1 tip), G tone, B stiffness. They lean with the wind of the breath.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, world_vertex_coords;
#include "fever.gdshaderinc"
uniform float wind = 0.0;
uniform float sick_mask = 0.0;
uniform vec3 root : source_color = vec3(0.13, 0.03, 0.06);
uniform vec3 tip : source_color = vec3(0.72, 0.44, 0.38);
varying vec3 at;

void vertex() {
	at = VERTEX;
	float up = COLOR.r * COLOR.r * (1.0 - COLOR.b);
	// Round the hall with the gallery wind, elsewhere along the passages
	float r = length(at.xz), hall = smoothstep(36.0, 28.0, r) * step(-3.0, at.y);
	vec2 way = mix(vec2(0.35, 0.94), vec2(-at.z, at.x) / max(r, 1.0), hall);
	float gust = sin(dot(at.xz, way) * 0.7 - TIME * 3.2) * 0.35 + sin(at.x * 1.7 + at.z * 1.3 + TIME * 1.1) * 0.25;
	vec2 lean = way * wind * (0.42 + 0.16 * gust) + vec2(gust, sin(at.z * 2.1 + TIME * 1.4) * 0.3) * 0.10;
	VERTEX.xz += lean * up;
	VERTEX.y -= dot(lean, lean) * up * 0.6;
}

void fragment() {
	float up = clamp(COLOR.r, 0.0, 1.0);          // with MSAA it falls below 0 at the edges, where pow() is NaN and the glow spreads it
	vec2 ill = sickness(at, sick_mask, 0.5);
	vec3 c = mix(root, tip, pow(up, 1.6) * mix(0.7, 1.1, COLOR.g));
	c = mix(c, c * vec3(0.62, 0.50, 0.70), COLOR.b);                                  // the short fingers are plum, so that nobody takes them for eggs
	c = mix(c, mix(vec3(0.022, 0.010, 0.030), vec3(0.15, 0.06, 0.14), up), ill.x);
	ALBEDO = c; ROUGHNESS = 0.32; SPECULAR = 0.55;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	EMISSION = mix(vec3(1.0, 0.36, 0.26) * (1.0 - 0.8 * COLOR.b), HOT * 2.2 * step(0.55, COLOR.g), ill.x) * pow(up, 5.0) * (0.10 + 0.10 * pulse) + gloom * c * 1.3 + CURE * ill.y * up;
}
