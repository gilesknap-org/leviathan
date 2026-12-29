shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

instance uniform float age;
varying float opacity;

void vertex() {
	float t = age + 0.012;
	float layer = UV.y;
	float tip = UV2.y;
	float s = fract(UV.x * 71.0);
	vec3 dir = vec3(VERTEX.x, 0.0, VERTEX.z);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (layer < 0.5) {
		float radius = 0.026 + t * 0.81 + tip * (0.012 + 0.67 * t);
		float height = max(0.0, t * (2.09 + 1.42 * s - 13.0 * t));
		VERTEX = dir * radius + up * (tip * height + 0.004);
		NORMAL = normalize(dir + up * (0.4 + tip));
		opacity = (0.4 + 0.27 * s) * (1.0 - smoothstep(0.068, 0.205, t));
	} else if (layer < 2.5) {
		float radius = 0.011 + sqrt(t) * (layer < 1.5 ? 0.77 : 0.54);
		VERTEX = dir * (radius + 0.011 * tip) + up * (0.008 + 0.004 * tip);
		NORMAL = normalize(up + dir * (0.2 + s));
		opacity = 0.59 * (1.0 - smoothstep(0.08, 0.56, t));
	} else {
		float v = fract(UV.x * 19.0);
		float flight = max(0.0, t - tip * (0.005 + 0.012 * s));
		float width = (0.003 + 0.009 * s) * (1.1 - tip);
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
	ALPHA = opacity;
}
