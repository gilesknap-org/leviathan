shader_type spatial;
// A flock drawn in one call. Every bird has its own circle; it flaps, glides, banks into the turn, and scatters upward
// when `alarm` is raised. Mesh: X is the span, UV.x how far out along the wing, COLOR the plumage.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
uniform vec3 middle = vec3(0.0);
uniform float spread = 60.0;
uniform float alarm = 0.0;
uniform float speed = 7.0;
varying vec3 tint;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 local = VERTEX - at;
	float a = INSTANCE_CUSTOM.x, b = INSTANCE_CUSTOM.y, c = INSTANCE_CUSTOM.z;
	float r = mix(9.0, spread, sqrt(b)) * (1.0 + alarm * 0.5);
	float turn = c > 0.5 ? 1.0 : -1.0;
	float t = a * 6.2832 + TIME * speed / r * turn * (1.0 + alarm * 0.7);
	vec3 home = middle + (at - middle);
	vec3 p = home + vec3(cos(t) * r, sin(t * 2.3 + a * 9.0) * 2.6 + sin(TIME * 0.23 + a * 20.0) * 3.0 + alarm * (8.0 + 14.0 * b), sin(t) * r * 0.72);
	vec3 ahead = normalize(vec3(-sin(t), 0.10 * cos(t * 2.3 + a * 9.0), cos(t) * 0.72) * turn);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	float bank = -turn * mix(0.75, 0.2, b);
	vec3 up = normalize(cross(ahead, side));
	vec3 s2 = side * cos(bank) + up * sin(bank), u2 = up * cos(bank) - side * sin(bank);
	// Mostly it hangs on the wind; every so often it remembers to flap
	float busy = max(smoothstep(0.35, 0.75, sin(TIME * 0.6 + a * 31.0)), alarm);
	float flap = sin(TIME * 9.0 + a * 60.0) * busy * 0.75 + 0.16;
	local.y += abs(local.x) * flap * UV.x + abs(local.x) * 0.06;
	VERTEX = p + s2 * local.x + u2 * local.y - ahead * local.z;
	NORMAL = normalize(u2 + vec3(0.0, 0.4, 0.0));
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
	BACKLIGHT = tint * 0.5;
}
