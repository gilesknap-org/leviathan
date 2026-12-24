shader_type spatial;
// Heat haze card. Vertex alpha or distance fades it.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.012;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 n = vec2(texture(noise, UV * vec2(0.9, 0.35) + vec2(0.0, TIME * 0.12)).x, texture(noise, UV * vec2(1.3, 0.5) + vec2(0.3, TIME * 0.17)).y) - 0.5;
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = textureLod(screen, SCREEN_UV + n * strength * edge, 0.0).rgb;
	ALPHA = edge;
}
