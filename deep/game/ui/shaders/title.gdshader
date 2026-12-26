shader_type canvas_item;
// The title view: a mine's lights under a long dark island, at night, in rain.
// The island breathes. Once `awake`, it also looks back.
uniform float awake = 0.0;
uniform float aspect = 1.7778;
uniform float still = 0.0;

const float HORIZON = 0.63;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 32768) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float((n * 2246822519u) >> 8u) / 16777216.0;
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		a *= 0.5;
	}
	return s;
}

float breath() {
	return 0.5 + 0.5 * sin(TIME * 0.698);
}

// Height of the island above the horizon at x (screen heights).
float ridge(float x) {
	float back = 0.235 * pow(max(1.0 - pow(abs((x - 1.22) / 0.74), 2.3), 0.0), 0.72);
	float head = 0.095 * pow(max(1.0 - pow(abs((x - 0.61) / 0.23), 2.0), 0.0), 0.8);
	float h = max(back, head);
	h += (fbm(vec2(x * 7.0, 3.0)) - 0.5) * 0.075 * smoothstep(0.0, 0.06, h);
	h += (noise(vec2(x * 46.0, 8.0)) - 0.5) * 0.012 * smoothstep(0.0, 0.05, h);
	return h * (1.0 + breath() * mix(0.012, 0.035, awake));
}

const vec2 LAMPS[7] = vec2[](vec2(0.735, 0.022), vec2(0.755, 0.034), vec2(0.79, 0.02), vec2(0.80, 0.046),
	vec2(0.842, 0.03), vec2(0.872, 0.055), vec2(0.70, 0.012));

vec3 sky(vec2 p) {
	float up = HORIZON - p.y;
	vec3 c = mix(vec3(0.030, 0.043, 0.053), vec3(0.006, 0.009, 0.014), smoothstep(0.0, 0.6, up));
	float drift = TIME * 0.012;
	float cloud = fbm(vec2(p.x * 1.7 + drift, p.y * 4.2 - drift * 0.4));
	cloud += 0.5 * fbm(vec2(p.x * 4.0 - drift * 2.0, p.y * 9.0));
	float moon = exp(-distance(p, vec2(1.12, 0.2)) * 3.1);
	c += vec3(0.24, 0.31, 0.36) * moon * smoothstep(0.35, 1.05, cloud);
	c += vec3(0.035, 0.045, 0.05) * smoothstep(0.5, 1.1, cloud) * smoothstep(0.7, 0.1, up);
	return c;
}

vec3 lights(vec2 p, float soften) {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		vec2 at = vec2(LAMPS[i].x, HORIZON - LAMPS[i].y);
		float d = length((p - at) * vec2(1.0, soften));
		float flick = i == 3 ? 1.0 - 0.7 * smoothstep(0.6, 0.8, noise(vec2(TIME * 0.4, 4.0))) : 1.0;
		c += vec3(1.0, 0.55, 0.2) * flick * (0.000012 / (d * d + 0.0000035) + 0.0011 / (d + 0.02));
	}
	// A red mast light, slow.
	vec2 mast = vec2(0.815, HORIZON - 0.125);
	float d2 = length((p - mast) * vec2(1.0, soften));
	c += vec3(1.0, 0.1, 0.05) * smoothstep(0.75, 1.0, sin(TIME * 1.4)) * (0.00001 / (d2 * d2 + 0.000004) + 0.0010 / (d2 + 0.02));
	return c;
}

// The eye, low on the head: a lid opening on wet amber.
vec3 eye(vec2 p, float soften) {
	vec2 q = (p - vec2(0.585, HORIZON - 0.036)) * vec2(1.0, mix(1.0, soften, 0.35));
	float open = awake * (0.72 + 0.1 * breath()) * (1.0 - smoothstep(0.985, 1.0, sin(TIME * 0.41)));
	float x = q.x / 0.043;
	float lid = 0.0165 * open * pow(max(1.0 - x * x, 0.0), 0.75);
	float inside = smoothstep(0.0022, -0.0005, abs(q.y) - lid) * step(abs(x), 1.0);
	float r = length(q * vec2(1.0, 1.15));
	vec3 iris = mix(vec3(1.0, 0.62, 0.18), vec3(0.42, 0.1, 0.02), smoothstep(0.004, 0.026, r));
	iris *= 0.75 + 0.5 * noise(vec2(atan(q.y, q.x) * 9.0, r * 260.0));
	iris *= smoothstep(0.0012, 0.0035, length(q * vec2(1.0, 0.28)));
	vec3 c = iris * inside * 1.15 * step(0.01, awake);
	c += vec3(1.0, 0.42, 0.1) * awake * 0.0016 / (length(q) + 0.035);
	return c;
}

vec3 land(vec2 p, vec3 behind) {
	float h = ridge(p.x);
	float up = HORIZON - p.y;
	float inside = smoothstep(0.0015, -0.0015, up - h) * step(0.0, up) * step(0.003, h);
	float grain = fbm(vec2(p.x * 26.0, up * 52.0));
	vec3 rock = vec3(0.007, 0.0095, 0.0115) * (0.5 + grain);
	// Wet edge against the moon, and mist at the foot.
	rock += vec3(0.05, 0.065, 0.075) * smoothstep(0.02, 0.0, h - up) * smoothstep(0.5, 1.2, p.x) * grain;
	rock = mix(rock, vec3(0.03, 0.04, 0.048), 0.55 * smoothstep(0.05, 0.0, up) * fbm(vec2(p.x * 3.0 + TIME * 0.03, up * 12.0)));
	return mix(behind, rock, inside);
}

vec3 view(vec2 p, float soften) {
	return land(p, sky(p)) + lights(p, soften) + eye(p, soften);
}

float rain(vec2 p, float size, float speed) {
	p *= size;
	p.x += p.y * 0.09;
	float col = floor(p.x);
	float y = p.y * 0.07 - TIME * speed * (0.8 + 0.4 * hash(vec2(col, 1.0)));
	float drop = step(0.93, hash(vec2(col, floor(y)))) * smoothstep(0.0, 0.9, fract(y)) * smoothstep(1.0, 0.95, fract(y));
	return drop * smoothstep(0.5, 0.15, abs(fract(p.x) - 0.5));
}

void fragment() {
	vec2 p = vec2(UV.x * aspect, UV.y);
	vec3 c;
	if (p.y < HORIZON) {
		c = view(p, 1.0);
	} else {
		float depth = 0.055 / (p.y - HORIZON + 0.006);
		vec2 sea = vec2((p.x - 0.9) * depth * 5.0, depth * 7.0);
		float swell = fbm(sea * vec2(0.55, 1.4) + vec2(TIME * 0.09, TIME * 0.34));
		float chop = fbm(sea * vec2(2.3, 5.0) + vec2(-TIME * 0.2, TIME * 0.6));
		// Every nine seconds something under the water moves it.
		float beat = fract(TIME / 9.0) * 9.0;
		float ring = sin(clamp((beat * 1.7 - abs(depth * 3.0 - 6.0)), 0.0, 3.14159)) * exp(-beat * 0.8) * (1.0 - still);
		float tilt = (swell - 0.48) * 0.16 + (chop - 0.48) * 0.11 + ring * 0.02;
		float near = p.y - HORIZON;
		vec2 back = vec2(p.x + tilt * near * 0.55, HORIZON - near * 0.62 - abs(tilt) * (0.09 + near));
		float fresnel = mix(0.85, 0.2, smoothstep(0.0, 0.34, near));
		c = view(back, 0.23) * fresnel;
		c += vec3(0.16, 0.2, 0.23) * smoothstep(0.60, 0.8, chop + swell * 0.35) * exp(-abs(p.x - 1.12) * 2.6) * 0.42 * (1.0 - near);
		c += vec3(0.004, 0.0065, 0.0075) * (swell + ring * 2.0);
	}
	float wet = rain(p, 74.0, 1.5) * 0.045 + rain(p + 3.7, 120.0, 1.15) * 0.028;
	c += vec3(0.6, 0.72, 0.8) * wet * (1.0 - still);
	// Quiet the left, where the words are, and the corners.
	c *= mix(0.42, 1.0, smoothstep(0.0, 0.62, UV.x));
	c *= 1.0 - 0.45 * pow(length(UV - vec2(0.55, 0.55)) * 1.1, 2.0);
	c += (hash(FRAGCOORD.xy + floor(TIME * 24.0) * 17.0) - 0.5) * 0.012;
	COLOR = vec4(pow(max(c, 0.0), vec3(0.4545)) * 0.86 + 0.0, 1.0);
}
