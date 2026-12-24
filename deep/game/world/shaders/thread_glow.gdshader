shader_type spatial;
// Threads that carry light along their length (V). Ignores vertex colour.
global uniform float pulse;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 2.2;
uniform float travel = 0.35;

void fragment() {
	vec3 c = texture(albedo_map, UV).rgb * tint;
	float wave = 0.5 + 0.5 * sin((UV.y * 1.5 - TIME * travel) * TAU);
	ALBEDO = c * 0.4; ROUGHNESS = texture(orm_map, UV).g;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	EMISSION = c * energy * (0.55 + 0.45 * wave * wave + 0.4 * pulse);
}
