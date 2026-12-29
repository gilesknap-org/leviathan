shader_type spatial;
render_mode cull_disabled;
#include "lamp.gdshaderinc"
uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;

void fragment() {
	to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
	vec3 orm = texture(surface, UV).rgb;
	ALBEDO = texture(pigment, UV).rgb * tint.rgb;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	METALLIC = orm.b;
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = rough * orm.g;
	AO = orm.r;
}
