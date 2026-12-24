shader_type spatial;
// Lamps and screens. `lit` is driven per instance by LightFixture.
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 off_color : source_color = vec3(0.10, 0.10, 0.09);
uniform float energy = 4.0;
uniform float flicker = 0.0;
instance uniform float lit = 1.0;
instance uniform vec3 lamp : source_color = vec3(1.0);
void fragment() {
	vec3 c = texture(picture, UV).rgb * tint * lamp;
	float f = 1.0 - flicker * step(0.92, fract(sin(floor(TIME * 13.0)) * 43758.5));
	ALBEDO = off_color; ROUGHNESS = 0.25;
	EMISSION = c * energy * lit * f;
}
