shader_type spatial;
// Hanging threads of light. A ribbon turns to face the eye about its own length; beads of light run down it.
// UV: x side -1..1, y 0 at the root to 1 at the tip. COLOR.r phase, COLOR.g brightness, COLOR.b hue.
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, fog_disabled, depth_draw_never;
global uniform float pulse;
global uniform float breath;
uniform vec3 blue : source_color = vec3(0.05, 0.42, 1.0);
uniform vec3 green : source_color = vec3(0.10, 1.0, 0.62);
uniform float energy = 1.2;
uniform float width = 0.0055;
uniform float sway = 0.25;
uniform float speed = 0.09;
uniform float beads = 2.0;
uniform float near_fade = 0.6;
uniform float root_fade = 0.0;	// 1: they come out of the dark instead of out of the rock
varying float along;
varying float side;
varying vec3 mix_in;
varying float dim;

// Whole neighbourhoods lean to blue or to green. CisternThreads.region() is the same sum.
float region(vec3 p) {
	return smoothstep(-0.5, 0.9, sin(p.x * 0.11 + p.y * 0.07) + sin(p.z * 0.09 - p.y * 0.05 + 1.3));
}

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = UV.y; side = UV.x; mix_in = COLOR.rgb;
	mix_in.b = clamp(region(root) + (COLOR.b - 0.4) * 0.6, 0.0, 1.0);
	float ph = COLOR.r * 6.283 + root.x * 0.15 + root.z * 0.12;
	float loose = along * along;
	vec3 drift = vec3(sin(TIME * 0.5 + ph + along * 2.0), 0.0, cos(TIME * 0.41 + ph * 1.7 + along * 1.6)) * 0.35 + vec3(0.8, 0.0, 0.6) * breath;
	root += drift * sway * loose;
	vec3 eye = CAMERA_POSITION_WORLD - root;
	float far = length(eye);
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), eye) + vec3(1e-4, 0.0, 0.0));
	// Never thinner than about a pixel: far threads grow wider and fainter instead of breaking up
	float w = width * (1.0 + 1.5 * smoothstep(0.955, 0.975, along) * sqrt(clamp((1.0 - along) / 0.02, 0.0, 1.0)));
	float least = far * 0.0011;
	dim = clamp(w / least, 0.12, 1.0) * smoothstep(near_fade * 0.4, near_fade, far);
	root += across * side * max(w, least);
	VERTEX = (VIEW_MATRIX * vec4(root, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float core = 1.0 - side * side;
	float run = fract(along * beads - TIME * speed * (0.7 + 0.6 * mix_in.r) + mix_in.r * 7.0);
	float bead = pow(run, 14.0) + 0.35 * pow(run, 4.0);
	float tip = smoothstep(0.955, 0.985, along);
	vec3 c = mix(blue, green, mix_in.b * 0.75 + 0.25 * along);
	ALBEDO = c * energy * core * dim * mix_in.g * mix(1.0, smoothstep(0.0, 0.45, along), root_fade) * (0.12 + 0.10 * pulse + bead * 1.6 + tip * 2.2);
}
