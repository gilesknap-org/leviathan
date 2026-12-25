// The swell. sea.gd holds the same numbers and the same sums: change both or neither.
const int WAVES = 7;
// metres trough to crest, wave number, direction x and z (they run towards +Z), and a phase
uniform vec4 swell[7];
uniform float phase[7];
uniform vec2 lee = vec2(125.0, 330.0);      // full calm and full storm, metres from the middle of the island
uniform float calm = 0.24;
const float PEAK = 1.5;                     // how sharp the crests are
const float MEAN = 0.3674;                  // so that the water stays level on the whole

float shelter(vec2 p) { return mix(calm, 1.0, smoothstep(lee.x, lee.y, length(p))); }

// Height, then slope along x and z, in the scene's own space
vec3 swell_at(vec2 p, float t) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < WAVES; i++) {
		float k = swell[i].y;
		float a = dot(swell[i].zw, p) * k - sqrt(9.81 * k) * t + phase[i];
		float e = exp(PEAK * (sin(a) - 1.0));
		sum.x += swell[i].x * (e - MEAN);
		sum.yz += swell[i].zw * (swell[i].x * k * PEAK * cos(a) * e);
	}
	return sum * shelter(p);
}
