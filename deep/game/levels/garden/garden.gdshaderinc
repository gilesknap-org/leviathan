// Shared by everything that grows here: the colour of the place, notes running through the ground, and what the bore has cut.
#include "res://levels/garden/glades.gdshaderinc"
global uniform vec3 gloom;
global uniform float pulse;
global uniform float breath;
// Notes that have been played: where, and seconds since (negative: none). garden.gd keeps them.
uniform vec4 rings[6];
uniform vec4 walkers[4];
// Cuts: middle and reach, and how far each has closed (0 to 1).
uniform vec4 wounds[3];
uniform float mended[3];

// The hue of a place: the nearest glades mixed, with a slow drift so that no border is a line.
vec3 hue(vec3 p) {
	p += 3.2 * vec3(sin(p.z * 0.21 + p.y * 0.13), 0.0, sin(p.x * 0.19 + 1.7));
	vec3 c = vec3(0.0); float all = 1e-5;
	for (int i = 0; i < GLADES; i++) {
		vec3 d = (p - GLADE[i].xyz) / GLADE[i].w;
		float w = exp(-1.6 * dot(d, d)) + 0.0004 / (1.0 + dot(d, d));
		c += HUE[i] * w; all += w;
	}
	return c / all;
}

// Bright rings that run out from every note.
float ringing(vec3 p) {
	float g = 0.0;
	for (int i = 0; i < 6; i++) {
		float t = rings[i].w;
		if (t >= 0.0 && t < 3.2) {
			float d = distance(p, rings[i].xyz), at = t * 6.5;
			float q = (d - at) / (0.35 + 0.22 * t);          // squared by hand: pow() of a negative number is not a number
			g += exp(-q * q) * (1.0 - t / 3.2) / (1.0 + d * 0.10);
		}
	}
	return g;
}

// x: how whole she is here (1 away from every cut), y: the bright front of the mending.
vec2 whole(vec3 p, float ragged) {
	float k = 0.0, front = 0.0;
	for (int i = 0; i < 3; i++) {
		if (mended[i] > 0.0) {
			float d = distance(p, wounds[i].xyz) / max(wounds[i].w, 0.01) + (ragged - 0.5) * 0.35, at = mended[i] * 1.45;
			k = max(k, smoothstep(at, at - 0.12, d));
			front = max(front, smoothstep(0.15, 0.0, abs(d - at)) * step(mended[i], 0.995));
		}
	}
	return vec2(k, front);
}
