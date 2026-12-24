shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, blend_mix, cull_disabled, depth_prepass_alpha;
#include "tissue.gdshaderinc"
uniform float opacity : hint_range(0.0, 1.0) = 0.72;

void fragment() {
	vec3 base; vec3 orm; float thin;
	tissue(UV, COLOR, base, orm, thin);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	ALBEDO = base; ROUGHNESS = clamp(orm.g, 0.08, 1.0); SPECULAR = 0.6;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	BACKLIGHT = mix(base, blood, 0.5) * thin;
	ALPHA = clamp(opacity * mix(1.1, 0.85, thin) + rim * 0.25, 0.0, 1.0);
	EMISSION = gloom * base * orm.r;
}
