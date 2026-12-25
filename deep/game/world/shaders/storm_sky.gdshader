shader_type sky;
// Night storm: racing cloud layers, a thin moon behind them, lightning driven by `flash`.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 low : source_color = vec3(0.018, 0.028, 0.038);
uniform vec3 high : source_color = vec3(0.05, 0.075, 0.10);
uniform vec3 moon_color : source_color = vec3(0.55, 0.68, 0.80);
uniform vec3 moon_dir = vec3(0.45, 0.42, -0.78);
uniform float flash = 0.0;
uniform float speed = 0.006;
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec2 uv = d.xz / (h + 0.18);
	float a = texture(noise, uv * 0.055 + TIME * speed).x, b = texture(noise, uv * 0.15 - TIME * speed * 1.7).y, c = texture(noise, uv * 0.021 + TIME * speed * 0.4).z;
	// Torn edges: the fine layer is dragged along by the broad one
	float e = texture(noise, uv * 0.42 + (a - 0.5) * 0.35 + TIME * speed * 1.2).w;
	float thick = a * 0.50 + b * 0.24 + c * 0.42 + (e - 0.5) * 0.20;
	float cloud = smoothstep(0.34, 0.78, thick), thin = 1.0 - smoothstep(0.30, 0.62, thick);
	vec3 md = normalize(moon_dir);
	float m = max(dot(d, md), 0.0);
	vec3 col = mix(high, low, cloud * 0.85);
	// Clouds near the moon glow at their torn edges; her light falls off quickly round her
	col += moon_color * (pow(m, 9.0) * 0.07 + pow(m, 60.0) * 0.16 * (1.2 - cloud) + pow(m, 900.0) * 0.30) * (0.45 + 1.6 * cloud * (1.0 - cloud) + 0.35 * thin);
	// Her disc: one degree and a half, crisp, with her seas, behind whatever passes
	vec3 side = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	vec2 face = vec2(dot(d, side), dot(d, cross(side, md))) / 0.026;
	float rim = 1.0 - dot(face, face);
	if (rim > 0.0 && m > 0.9) {
		float seas = texture(noise, face * 0.16 + 0.31).x * 0.6 + texture(noise, face * 0.42 + 0.7).y * 0.4;
		float disc = smoothstep(0.0, 0.10, rim) * mix(0.42, 1.0, smoothstep(0.38, 0.56, seas)) * (0.75 + 0.25 * sqrt(rim));
		col += moon_color * disc * 1.9 * mix(1.0, 0.10, smoothstep(0.25, 0.85, cloud));
	}
	col += vec3(0.6, 0.7, 0.9) * flash * (0.25 + cloud * 0.9) * (0.4 + 0.6 * pow(max(dot(d, vec3(-0.5, 0.3, -0.8)), 0.0), 2.0));
	col = mix(vec3(0.02, 0.03, 0.04) + flash * 0.05, col, smoothstep(-0.02, 0.22, d.y));
	COLOR = col;
}
