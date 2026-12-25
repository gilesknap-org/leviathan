shader_type sky;
// The first hour of a clear day after a storm. Gold low in the east, rose opposite, deep clean blue overhead, and the last
// of the weather breaking up in long lit rags. `clock` drives the clouds, not TIME, so the light it casts is redrawn rarely.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 sun = vec3(0.92, 0.19, 0.33);
uniform float clock = 0.0;
uniform vec3 zenith : source_color = vec3(0.10, 0.27, 0.55);
uniform vec3 middle : source_color = vec3(0.38, 0.62, 0.82);
uniform vec3 gold : source_color = vec3(1.0, 0.66, 0.30);
uniform vec3 rose : source_color = vec3(0.86, 0.56, 0.62);
uniform vec3 haze : source_color = vec3(0.98, 0.83, 0.66);
uniform vec3 sea : source_color = vec3(0.10, 0.28, 0.34);
uniform float cover = 0.50;

float layer(vec2 uv, float t) {
	float a = texture(noise, uv * 0.043 + vec2(t, t * 0.3)).x;
	float b = texture(noise, uv * 0.117 - vec2(t * 1.6, 0.0)).y;
	float c = texture(noise, uv * 0.31 + vec2(0.0, t * 2.4)).z;
	float e = texture(noise, uv * 0.83 - vec2(t * 3.0, t)).x;
	return a * 0.50 + b * 0.27 + c * 0.15 + e * 0.08;
}

void sky() {
	vec3 d = EYEDIR; vec3 s = normalize(sun);
	float up = max(d.y, 0.0);
	float face = dot(normalize(vec3(d.x, 0.0, d.z) + 1e-5), normalize(vec3(s.x, 0.0, s.z)));   // 1 towards the sun, -1 away
	float m = max(dot(d, s), 0.0);
	float low = exp(-up * 7.0), mid = exp(-up * 2.6);
	vec3 col = mix(zenith, middle, mid);
	vec3 glow = mix(rose, gold, smoothstep(-0.3, 0.75, face));
	col = mix(col, glow * mix(0.78, 1.22, smoothstep(-0.2, 1.0, face)), low * mix(0.62, 0.95, smoothstep(-0.5, 0.9, face)));
	// The shadow of the earth, going down in the west
	col = mix(col, vec3(0.30, 0.40, 0.58), smoothstep(-0.25, -0.95, face) * exp(-pow((d.y - 0.015) / 0.055, 2.0)) * 0.55);
	col = mix(col, haze, exp(-up * 26.0) * (0.35 + 0.5 * smoothstep(-0.2, 1.0, face)));
	col += vec3(1.0, 0.62, 0.28) * (pow(m, 7.0) * 0.30 + pow(m, 48.0) * 0.55) + vec3(1.0, 0.80, 0.52) * pow(m, 420.0) * 1.6;

	float alpha = 0.0; vec3 lit = vec3(0.0);
	if (d.y > 0.005 && !AT_CUBEMAP_PASS || d.y > 0.05) {
		// High streaks, combed by the wind
		vec2 hi = d.xz / (d.y + 0.22);
		hi = vec2(dot(hi, vec2(0.86, 0.50)), dot(hi, vec2(-0.50, 0.86)));
		float comb = layer(vec2(hi.x * 0.55, hi.y * 2.6) + 4.0, clock * 0.5);
		float high_a = smoothstep(0.50, 0.74, comb) * 0.62 * smoothstep(0.02, 0.18, d.y);
		vec3 high_c = mix(vec3(1.0, 0.82, 0.76), vec3(1.05, 0.88, 0.66), smoothstep(-0.2, 0.8, face)) * 1.12;
		col = mix(col, high_c, high_a);
		// Low rags of the storm: lit from below and from the side towards the sun
		vec2 uv = d.xz / (d.y + 0.10) * 1.25;
		float a = layer(uv, clock);
		float edge = cover + 0.05 * smoothstep(0.35, 0.0, d.y) - 0.10 * smoothstep(0.55, -0.6, face) * smoothstep(0.5, 0.1, d.y);
		alpha = smoothstep(edge, edge + 0.13, a);
		float thick = smoothstep(edge + 0.02, edge + 0.27, a);
		vec2 to_sun = normalize(s.xz - d.xz * dot(s.xz, d.xz) + 1e-4) * 0.55;
		float shade = clamp((a - layer(uv + to_sun, clock)) * 5.0 + 0.45, 0.0, 1.0);
		vec3 warm = mix(vec3(1.0, 0.68, 0.56), vec3(1.25, 0.86, 0.50), smoothstep(-0.4, 0.9, face));
		vec3 cool = mix(vec3(0.40, 0.42, 0.56), vec3(0.50, 0.42, 0.46), smoothstep(-0.4, 0.9, face));
		lit = mix(warm, cool, clamp(thick * 0.95 - shade * 0.55 + 0.10, 0.0, 1.0));
		lit += vec3(1.0, 0.72, 0.40) * pow(m, 9.0) * (1.0 - thick) * 1.3;
		lit = mix(lit, col, exp(-up * 15.0) * 0.72);
		col = mix(col, lit, alpha * 0.94);
	}
	float disc = smoothstep(0.99945, 0.99975, dot(d, s));
	if (!AT_CUBEMAP_PASS) col += vec3(1.0, 0.86, 0.62) * disc * 14.0 * (1.0 - alpha * 0.8);
	// Under the horizon only the far sea is ever seen
	vec3 below = mix(sea, haze * 0.9, exp(d.y * 60.0) * 0.8);
	// The cube of the sky lights the haze over the far sea: no dark line where they meet
	if (AT_CUBEMAP_PASS) below = mix(col, sea * 1.6, smoothstep(0.0, -0.8, d.y) * 0.7);
	COLOR = mix(col, below, smoothstep(0.0, -0.006, d.y));
}
