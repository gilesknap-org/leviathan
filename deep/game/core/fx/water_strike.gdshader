shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

instance uniform float age;
varying float opacity;

void vertex() {
	float t = age + 0.012;
	float layer = UV.y;
	float tip = UV2.y;
	float phi = UV.x * TAU;
	float s = fract(sin(phi * 7.0 + 1.0) * 357.4);
	vec3 dir = vec3(VERTEX.x, 0.0, VERTEX.z);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (layer < 0.5) {
		// Long folds, torn lips and holes where spray has pulled away.
		float fold = sin(phi * 5.0 + sin(phi * 4.0)) * 0.44 + sin(phi * 9.0) * 0.31 + sin(phi * 17.0) * 0.15;
		float ridge = clamp(0.43 + fold * 0.63 + s * 0.12, 0.0, 1.0);
		float radius = 0.021 + t * (0.88 + fold * 0.13) + tip * (0.012 + (0.31 + 0.58 * ridge) * t);
		float height = max(0.0, t * (1.44 + 2.47 * ridge - 18.0 * t));
		VERTEX = dir * radius + up * (tip * height + 0.004);
		NORMAL = normalize(dir + up * (0.28 + tip + fold));
		opacity = (0.16 + 0.28 * ridge) * (1.0 - smoothstep(0.04, 0.19, t));
	} else if (layer < 2.5) {
		float radius = 0.011 + sqrt(t) * (layer < 1.5 ? 0.77 : 0.54);
		VERTEX = dir * (radius + 0.011 * tip) + up * (0.008 + 0.004 * tip);
		NORMAL = normalize(up + dir * (0.2 + s));
		opacity = 0.59 * (1.0 - smoothstep(0.08, 0.56, t));
	} else {
		float v = fract(sin(phi * 9.0) * 189.1);
		float flight = max(0.0, t - tip * (0.005 + 0.012 * s));
		float width = (0.003 + 0.005 * s) * (1.1 - tip);
		VERTEX = dir * flight * (0.28 + 1.63 * v);
		VERTEX += cross(up, dir) * width * (UV2.x - 0.5);
		VERTEX.y = flight * (1.3 + 2.77 * s - 7.6 * flight);
		NORMAL = normalize(up + dir * 0.8);
		opacity = (0.81 - tip * 0.5) * smoothstep(0.0, 0.04, VERTEX.y) * (1.0 - smoothstep(0.31, 0.55, t));
	}
}

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = mix(vec3(0.24, 0.45, 0.53), vec3(0.76, 0.9, 0.94), edge);
	ROUGHNESS = 0.14;
	SPECULAR = 0.84;
	float film = 1.0;
	if (UV.y < 0.5) {
		float gap = sin(UV.x * 79.0 + UV2.y * 0.86) + sin(UV.x * 142.0 - UV2.y * 0.42);
		film = mix(1.0, smoothstep(-0.39, 1.3, gap), smoothstep(0.04, 0.9, UV2.y));
	}
	ALPHA = opacity * film;
}
