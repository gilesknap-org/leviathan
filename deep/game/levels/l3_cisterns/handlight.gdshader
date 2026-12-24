shader_type spatial;
// Light that has gathered in the wall round a hand.
render_mode unshaded, blend_add, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
global uniform float pulse;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p), a = atan(p.y, p.x) / 6.28318;
	// Threads that wander outward; each is where a slow noise crosses its middle
	vec2 q = p + (textureLod(noise, p * 0.35 + 0.2, 3.0).xy - 0.5) * 0.30 * r;
	float b = atan(q.y, q.x) / 6.28318, s = 0.0;
	for (int k = 0; k < 3; k++) {
		float n = 11.0 + float(k) * 8.0, id = floor(b * n + float(k) * 0.37), d = abs(fract(b * n + float(k) * 0.37) - 0.5) / n * 6.283 * r;
		float reach = 0.45 + 0.5 * fract(sin(id * 12.9 + float(k) * 4.1) * 437.5);
		s += (smoothstep(0.016, 0.0, d) + 0.25 * smoothstep(0.06, 0.0, d)) * smoothstep(reach, reach * 0.4, r) * (1.0 - 0.25 * float(k));
	}
	float run = 0.55 + 0.45 * sin(r * 16.0 + TIME * 1.4);
	float mask = smoothstep(1.0, 0.25, r) * smoothstep(0.07, 0.2, r);
	ALBEDO = mix(vec3(0.05, 0.5, 1.0), vec3(0.2, 1.0, 0.75), r) * (s * run * 1.1 + 0.10 * smoothstep(0.55, 0.12, r)) * mask * energy * (0.75 + 0.9 * pulse);
}
