shader_type sky;
// The end of the day: a low sun, long lit clouds, the first cold blue overhead.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-0.97, 0.11, -0.12);
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 s = normalize(sun_dir); float m = max(dot(d, s), 0.0);
	float side = pow(max(dot(normalize(vec3(d.x, 0.001, d.z)), normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5, 0.0), 2.2);
	vec3 low = mix(vec3(0.26, 0.17, 0.24), vec3(1.25, 0.42, 0.10), side), mid = mix(vec3(0.13, 0.15, 0.26), vec3(0.70, 0.26, 0.22), side), high = vec3(0.035, 0.075, 0.17);
	vec3 col = mix(low, mid, smoothstep(0.0, 0.20, h)); col = mix(col, high, smoothstep(0.12, 0.62, h));
	col += vec3(1.0, 0.45, 0.12) * (pow(m, 10.0) * 0.35 + pow(m, 80.0) * 1.1);
	vec2 uv = d.xz / (h + 0.13);
	float a = texture(noise, uv * vec2(0.050, 0.016) + TIME * 0.0006).x, b = texture(noise, uv * vec2(0.15, 0.05) - TIME * 0.001).y;
	float cloud = smoothstep(0.50, 0.74, a * 0.75 + b * 0.35) * smoothstep(0.015, 0.09, h) * (1.0 - smoothstep(0.55, 0.95, h));
	vec3 lit = mix(vec3(0.17, 0.13, 0.20), vec3(1.5, 0.50, 0.20), side * smoothstep(0.62, 0.2, h));
	col = mix(col, mix(lit, lit * 0.35, smoothstep(0.62, 0.95, a * 0.75 + b * 0.35)), cloud * 0.85);
	col += vec3(9.0, 4.6, 1.8) * smoothstep(0.99955, 0.99985, dot(d, s)) * (1.0 - cloud * 0.7);
	// The first few stars, away from the sun: one to a cell of the sky and most cells empty. (Out of the noise picture they came in the same clump over and over.)
	if (!AT_CUBEMAP_PASS && h > 0.35) {
		vec2 g = d.xz / (d.y + 0.4) * 24.0, c = floor(g);
		vec3 r = fract(c.xyx * vec3(0.1031, 0.1030, 0.0973)); r += dot(r, r.yxz + 33.33); r = fract((r.xxy + r.yzz) * r.zyx);
		float bright = max(r.z - 0.86, 0.0) / 0.14;
		col += vec3(0.8, 0.9, 1.0) * smoothstep(0.050, 0.012, distance(g - c, 0.15 + 0.7 * r.xy)) * (0.15 + 0.85 * bright * bright) * step(0.86, r.z)
			* smoothstep(0.35, 0.8, h) * (1.0 - side) * (1.0 - cloud) * 0.7;
	}
	COLOR = mix(col, vec3(0.02, 0.05, 0.08), smoothstep(-0.02, -0.25, d.y));
}
