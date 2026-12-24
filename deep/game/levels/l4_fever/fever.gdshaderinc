// Shared by everything alive on this level: what is sick, what has healed, and which way the light through the tissue leans.
global uniform vec3 gloom;
global uniform float pulse;
global uniform float breath;
// Infected places: centre and reach. `healed` runs from 0 to 1 as the cure spreads from the centre outwards. l4_fever.gd sets both.
uniform vec4 patches[8];
uniform float healed[8];

// x: how sick this point still is, y: the bright front of the cure passing over it.
vec2 sickness(vec3 p, float mask, float ragged) {
	float s = mask, front = 0.0;
	for (int i = 0; i < 8; i++) {
		if (healed[i] > 0.0) {
			float d = distance(p, patches[i].xyz) / max(patches[i].w, 0.01) + (ragged - 0.5) * 0.35;
			float at = healed[i] * 1.5;
			s *= smoothstep(at - 0.10, at, d);
			front = max(front, smoothstep(0.16, 0.0, abs(d - at)) * step(healed[i], 0.995));
		}
	}
	return vec2(s, front * smoothstep(0.02, 0.3, mask + 0.15));
}

// Lights behind the tissue, the nearest of those placed by dress.py: middle and reach. l4_fever.gd keeps the list.
uniform vec4 lanterns[20];

float lantern(vec3 p) {
	float light = 0.0;
	for (int i = 0; i < 20; i++) {
		float d = distance(p, lanterns[i].xyz) / max(lanterns[i].w, 0.001);
		light = max(light, d < 1.0 ? pow(1.0 - d * d, 2.0) : 0.0);
	}
	return light;
}

// Healthy light is one hue everywhere, so that blue is left for the lamps that show the way.
vec3 inner_light(vec3 p, float cloud) {
	return vec3(1.0, 0.23, 0.17);
}
const vec3 HOT = vec3(1.0, 0.44, 0.05);
const vec3 CURE = vec3(0.45, 0.8, 1.0);
