// The swell. sea.gd holds the same numbers and the same sums: change both or neither.
const int WAVES = 9;
const int LONG = 7;                         // the rest come and go, see fight()
// metres trough to crest, wave number, direction x and z (they run towards +Z), and a phase
uniform vec4 swell[9];
uniform float phase[9];
uniform vec2 lee = vec2(125.0, 330.0);      // full calm and full storm, metres from the middle of the island
uniform float calm = 0.24;
const float PEAK = 1.5;                     // how sharp the crests are
const float MEAN = 0.3674;                  // so that the water stays level on the whole

float shelter(vec2 p) { return mix(calm, 1.0, smoothstep(lee.x, lee.y, length(p))); }

float fight(float t) { return max(1.0 - smoothstep(0.3, 4.0, t), smoothstep(18.5, 22.5, t) * (1.0 - smoothstep(27.4, 31.5, t))); }

// The one great wave that nobody expected, see SURGE in sea.gd. tau: seconds from the moment its foot reaches her
uniform float surge_at = 1e6;
const vec2 SURGE_BY = vec2(-9.3, 118.3);    // where she lies when it comes
const vec2 SURGE_WAY = vec2(-0.9397, 0.3420);
bool surging(float tau) { return tau > -2.1 && tau < 9.0; }
// Metres ahead of the crest, and metres along it
vec2 surge_place(vec2 p, float tau) {
	vec2 r = p - SURGE_BY; float u = dot(r, vec2(-SURGE_WAY.y, SURGE_WAY.x)) * -1.0;
	return vec2(dot(r, SURGE_WAY) - 10.0 * (tau - 1.0) + 1.6 * sin(u * 0.11 + 0.7) + 0.7 * sin(u * 0.27 + 2.0) - 1.667 + 0.006 * u * u, u);
}
// How high it stands at a place along it
float surge_crest(vec2 p, float u, float tau) {
	return 7.4 * (1.0 + 0.12 * sin(u * 0.21 + 0.4) + 0.07 * sin(u * 0.47)) * smoothstep(-1.7, -0.7, tau) * smoothstep(88.0, 104.0, length(p)) * smoothstep(75.0, 35.0, abs(u)) * smoothstep(9.0, 4.0, tau);
}
float surge(vec2 p, float tau) {
	vec2 q = surge_place(p, tau); float e = q.x / (q.x > 0.0 ? 4.4 : 9.0), d = (q.x - 19.0) / 10.0;
	return surge_crest(p, q.y, tau) * exp(-e * e) - 1.3 * exp(-d * d) * smoothstep(-2.1, -1.0, tau) * smoothstep(88.0, 104.0, length(p)) * smoothstep(75.0, 35.0, abs(q.y)) * smoothstep(9.0, 4.0, tau);
}
// Height, then slope along x and z, in the scene's own space
vec3 surge_slope(vec2 p, float t) {
	float tau = t - surge_at;
	if (!surging(tau)) return vec3(0.0);
	float h = surge(p, tau);
	return vec3(h, surge(p + vec2(0.05, 0.0), tau) - h, surge(p + vec2(0.0, 0.05), tau) - h) * vec3(1.0, 20.0, 20.0);
}

vec3 still_at(vec2 p, float t) {
	vec3 sum = vec3(0.0); float shorter = fight(t);
	for (int i = 0; i < (shorter > 0.0 ? WAVES : LONG); i++) {
		float k = swell[i].y;
		float a = dot(swell[i].zw, p) * k - sqrt(9.81 * k) * t + phase[i];
		float e = exp(PEAK * (sin(a) - 1.0));
		sum += vec3(e - MEAN, swell[i].zw * (k * PEAK * cos(a) * e)) * swell[i].x * (i < LONG ? 1.0 : shorter);
	}
	return sum * shelter(p);
}
vec3 swell_at(vec2 p, float t) { return still_at(p, t) + surge_slope(p, t); }
