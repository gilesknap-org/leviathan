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
	float cloud = smoothstep(0.30, 0.78, a * 0.55 + b * 0.22 + c * 0.42);
	float m = max(dot(d, normalize(moon_dir)), 0.0);
	vec3 col = mix(high, low, cloud * 0.8);
	col += moon_color * (pow(m, 14.0) * 0.16 + pow(m, 90.0) * 0.4) * (1.0 - cloud * 0.75);
	col += moon_color * smoothstep(0.9989, 0.9999, m) * 0.9 * (1.0 - cloud);
	col += vec3(0.6, 0.7, 0.9) * flash * (0.25 + cloud * 0.9) * (0.4 + 0.6 * pow(max(dot(d, vec3(-0.5, 0.3, -0.8)), 0.0), 2.0));
	col = mix(vec3(0.02, 0.03, 0.04) + flash * 0.05, col, smoothstep(-0.02, 0.22, d.y));
	COLOR = col;
}
