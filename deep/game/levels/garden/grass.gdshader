shader_type spatial;
// Hairs, fingers and ribbons on the ground. Vertex colour: R how far up (0 root, 1 tip), G tone, B stiffness, A glow. They lean with the
// air, part before feet, and light up as a note runs through them.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, world_vertex_coords;
#include "garden.gdshaderinc"
uniform float sway = 1.0;
uniform float shine = 1.0;
varying vec3 tint;
varying float lit;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = fract(sin(dot(floor(root * 4.0), vec3(12.99, 7.23, 37.71))) * 43758.5), up = COLOR.r * COLOR.r * (1.0 - COLOR.b);
	tint = hue(root + vec3(sin(mine * 40.0), 0.0, cos(mine * 40.0)) * 9.0 * mine + (COLOR.g - 0.5) * 6.0);
	float guest = fract(mine * 17.31);
	if (guest > 0.72) tint = mix(tint, HUE[int(guest * 1000.0) % GLADES], 0.75);
	float gust = sin(dot(root.xz, vec2(0.23, 0.61)) - TIME * 1.3) * 0.5 + sin(root.x * 0.9 + root.z * 0.7 + TIME * 0.7) * 0.4;
	vec2 lean = vec2(0.35, -0.8) * (0.12 + 0.12 * gust) + vec2(gust, sin(root.z + TIME)) * 0.06;
	for (int i = 0; i < 4; i++) {
		vec2 off = VERTEX.xz - walkers[i].xz;
		float d = length(off), close = smoothstep(walkers[i].w, 0.15, d) * smoothstep(2.0, 0.6, abs(root.y - walkers[i].y));
		lean += off / max(d, 0.05) * close * 0.9;
	}
	VERTEX.xz += lean * up * sway;
	VERTEX.y -= dot(lean, lean) * up * 0.5;
	lit = ringing(VERTEX);
}

void fragment() {
	float up = clamp(COLOR.r, 0.0, 1.0);      // at the root interpolation may slip below 0, and pow() of that is not a number: one such pixel burns out the bloom
	vec3 c = mix(tint * vec3(0.16, 0.13, 0.20), mix(tint, vec3(1.0, 0.88, 0.78), 0.18 * COLOR.g), pow(up, 1.1) * mix(0.75, 1.05, COLOR.g));
	ALBEDO = c; ROUGHNESS = 0.5; SPECULAR = 0.35;
	NORMAL = normalize(mix(NORMAL * (FRONT_FACING ? 1.0 : -1.0), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.45));      // soft as fur, not a bundle of wires
	BACKLIGHT = tint * 0.4;
	EMISSION = tint * COLOR.a * pow(up, 3.0) * shine * (0.22 + 0.10 * pulse) + tint * lit * up * 2.4 + gloom * c * (0.5 + 0.9 * up);
}
