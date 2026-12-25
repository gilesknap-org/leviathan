shader_type spatial;
// Laid over the baked animals (strider, wardens, Biscuit): the soft light that everything here gives back, in the colour of the place.
// Without it they stand black among plants that glow.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled;
#include "garden.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lift = 0.42;
uniform float rim = 0.22;
varying vec3 tint;
varying float up;
varying float note;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = mix(vec3(1.0, 0.95, 0.92), hue(w), 0.35);
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
	note = ringing(w);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = texture(skin, UV).rgb;
	ALBEDO = c * tint * lift * (0.70 + 0.30 * up) + tint * c * pow(1.0 - facing, 3.0) * rim + c * note * 0.6;
	ALPHA = 1.0;
}
