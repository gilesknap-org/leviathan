shader_type spatial;
// Laid over a piece while the hand could take it: a warm edge, and a breath of light on the whole.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
instance uniform float amount = 0.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(1.0, 0.66, 0.24) * (0.045 + 0.6 * edge) * amount;
	ALPHA = amount;
}
