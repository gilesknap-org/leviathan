// The ground and everything that grows on it, and how she lifts them when she breathes.
// ground_h: height in metres, half a metre to a pixel. ground_m: grass, trodden, sand, swell.
global uniform float breath;
global uniform float pulse;
uniform sampler2D ground_h : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D ground_m : filter_linear, repeat_disable, hint_default_black;
const vec2 GROUND_AT = vec2(-130.25, -170.25);
const vec2 GROUND_SIZE = vec2(260.5, 340.5);
const float SWELL = 0.75;

vec2 ground_uv(vec2 xz) { return (xz - GROUND_AT) / GROUND_SIZE; }
float ground_height(vec2 xz) { return textureLod(ground_h, ground_uv(xz), 0.0).r; }

// Far hills rise and fall; the ground near the eye holds still, because the feet on it are not moved. The sea does that part.
float swell(vec2 xz, vec3 eye) {
	float share = textureLod(ground_m, ground_uv(xz), 0.0).a;
	float away = smoothstep(26.0, 85.0, distance(xz, eye.xz));
	float lag = sin(xz.y * 0.021 + xz.x * 0.013) * 0.35;
	return SWELL * share * away * (breath + lag * (1.0 - breath * breath) + pulse * 0.10);
}
