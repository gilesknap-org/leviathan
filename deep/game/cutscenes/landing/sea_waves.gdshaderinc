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

// Height, then slope along x and z, in the scene's own space
vec3 swell_at(vec2 p, float t) {
	vec3 sum = vec3(0.0); float shorter = fight(t);
	for (int i = 0; i < (shorter > 0.0 ? WAVES : LONG); i++) {
		float k = swell[i].y;
		float a = dot(swell[i].zw, p) * k - sqrt(9.81 * k) * t + phase[i];
		float e = exp(PEAK * (sin(a) - 1.0));
		sum += vec3(e - MEAN, swell[i].zw * (k * PEAK * cos(a) * e)) * swell[i].x * (i < LONG ? 1.0 : shorter);
	}
	return sum * shelter(p);
}
