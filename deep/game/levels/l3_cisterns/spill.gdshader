shader_type spatial;
// Water going over a lip in a thin sheet, lit through by the threads. UV.y 0 at the lip, 1 at the foot.
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, fog_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.22, 0.62, 0.85);
uniform float energy = 0.35;
uniform float amount = 1.0;
uniform float height = 14.0;

void fragment() {
	float v = UV.y * height;
	// Falling water speeds up, so the pattern stretches as it goes
	float t = sqrt(max(v, 0.0) + 0.3) * 1.6 - TIME * 1.9;
	float a = texture(noise, vec2(UV.x * 0.55, t * 0.16)).x, b = texture(noise, vec2(UV.x * 1.7 + 0.3, t * 0.34)).y;
	float strands = smoothstep(0.62 - 0.35 * amount, 0.95, a * 0.75 + b * 0.55);
	float edge = smoothstep(0.0, 0.22, UV.x + (b - 0.5) * 0.12) * smoothstep(1.0, 0.78, UV.x + (a - 0.5) * 0.12);
	float raw = texture(depth_map, SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float soft = clamp((VERTEX.z - p.z / p.w) * 1.5, 0.0, 1.0);
	ALBEDO = tint * energy * strands * edge * amount * soft * mix(1.0, 0.45, UV.y) * smoothstep(0.0, 0.02, UV.y);
}
