shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "tissue.gdshaderinc"

void fragment() {
	vec3 base; vec3 orm; float thin;
	tissue(UV, COLOR, base, orm, thin);
	ALBEDO = base; ROUGHNESS = clamp(orm.g, 0.08, 1.0); SPECULAR = 0.6;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	SSS_STRENGTH = 0.3 + 0.5 * thin; BACKLIGHT = mix(base, blood, 0.5) * thin;
	EMISSION = gloom * base * orm.r;
	AO = orm.r * (1.0 - 0.5 * clamp(COLOR.g, 0.0, 1.0)); AO_LIGHT_AFFECT = 0.25;
}
