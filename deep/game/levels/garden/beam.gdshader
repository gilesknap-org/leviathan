shader_type spatial;
// Light led from flower to flower: a soft rod, brightest where one looks through its middle.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.55);
uniform float strength = 0.0;
varying float along;
void vertex() { along = VERTEX.y; }
void fragment() {
	float f = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	ALBEDO = color * f * strength * (0.75 + 0.25 * sin(along * 24.0 - TIME * 5.0));
	ALPHA = 1.0;
}
