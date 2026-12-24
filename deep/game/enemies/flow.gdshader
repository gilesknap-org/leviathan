shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
// Light that runs along a creature. UV2.x is how far each point is from where it starts.

uniform sampler2D light : source_color, filter_linear_mipmap_anisotropic;
uniform float power = 3.0;
uniform float pace = 0.55;

void fragment() {
	float since = fract(TIME * pace - UV2.x);
	ALBEDO = texture(light, UV).rgb * power * smoothstep(0.0, 0.08, since) * exp(-5.0 * since);
}
