// What the Eye looks like at a point of its surface. Shared by the Eye itself and by its image in the lake.
// d: direction from the centre in the eye's own turning frame, looking along -Z. ray: view ray in the same frame.
uniform sampler2D fibres : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float pupil = 0.5;	// 0 pinhole .. 1 wide
uniform float wake = 0.0;	// light behind the iris
const float IRIS = 0.60;	// sine of the iris' half angle

vec3 eye_light(vec3 d, vec3 ray, out float gloss) {
	// The iris lies a little behind the clear front, so it slides as you move
	float t = 0.13 * smoothstep(1.0, 0.75, -d.z) + 0.10;
	vec3 q = d + ray * t / max(abs(ray.z), 0.35);
	float r = length(q.xy) / IRIS;
	float a = atan(q.y, q.x) / 6.28318;
	// Pupil: broad and level, like a goat's or a whale's, with soft corners
	vec2 p = q.xy / IRIS;
	float w = mix(0.34, 0.62, pupil), h = mix(0.09, 0.46, pupil);
	float hole = pow(pow(abs(p.x) / w, 2.6) + pow(abs(p.y) / h, 2.0), 0.45);
	float black = smoothstep(0.90, 1.07, hole);
	vec4 f1 = texture(fibres, vec2(a * 7.0, r * 0.22 + 0.1)), f2 = texture(fibres, vec2(a * 17.0 + 0.3, r * 0.4 - TIME * 0.002)), f3 = texture(fibres, vec2(a * 3.0, r * 0.9 + 0.5));
	float strand = pow(f1.x * 1.1, 2.0) * 0.9 + pow(f2.y * 1.1, 3.0) * 1.1;
	float ring = 0.55 + 0.45 * sin(r * 26.0 + f3.x * 9.0);
	float inner = smoothstep(2.3, 1.0, hole) * black, limb = smoothstep(0.72, 1.0, r);
	vec3 gold = mix(vec3(0.80, 0.22, 0.02), vec3(1.0, 0.62, 0.16), strand);
	vec3 sea = mix(vec3(0.02, 0.25, 0.30), vec3(0.10, 0.85, 0.72), strand);
	vec3 iris = mix(sea, gold, clamp(inner * 1.2 + (0.74 - r) * 1.6 + (f3.y - 0.5) * 0.9, 0.0, 1.0)) * (0.05 + strand * 2.1 * (0.6 + 0.4 * ring) + inner * 0.8);
	// Motes of the same light as the threads drift in the depths
	iris += vec3(0.2, 0.8, 1.0) * pow(texture(fibres, q.xy * 1.7 + vec2(TIME * 0.004, 0.0)).z, 9.0) * 3.0 * smoothstep(0.35, 0.7, r);
	iris *= black * (1.0 - 0.94 * limb);
	iris += vec3(0.02, 0.09, 0.12) * (1.0 - black) * pow(f3.z, 4.0) * smoothstep(0.1, 0.3, r);
	// Round it: dark blue white, threaded with fine vessels of light
	float outside = smoothstep(0.98, 1.10, r);
	float vessel = pow(1.0 - abs(texture(fibres, vec2(a * 5.0, r * 0.16)).x * 2.0 - 1.0), 18.0) * smoothstep(1.05, 1.5, r);
	vec3 white = vec3(0.020, 0.075, 0.090) * (0.6 + f3.x * 0.8) + vec3(0.04, 0.40, 0.55) * vessel;
	gloss = mix(0.02, 0.10, outside);
	return mix(iris * (0.25 + 1.9 * wake), white * (0.6 + wake), outside);
}
