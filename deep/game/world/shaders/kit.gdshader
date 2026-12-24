shader_type spatial;
// The artist's station pieces: their own UVs (1 UV = 2 m) and maps, worn, soiled and wetted by vertex colour.
// Vertex colour: R edge wear, G grime and occlusion, B wetness.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec3 gloom;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Repaint: `paint` replaces the map's average colour `mean`
uniform vec3 paint : source_color = vec3(0.0);
uniform vec3 mean : source_color = vec3(0.5);
uniform bool repaint = false;
uniform float brightness = 1.0;
uniform float wear : hint_range(0.0, 2.0) = 1.0;
uniform float grime : hint_range(0.0, 2.0) = 1.0;
uniform float streaks : hint_range(0.0, 2.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec3 bare_color : source_color = vec3(0.44, 0.43, 0.41);

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 m = abs(n);
	vec2 p = m.y > max(m.x, m.z) ? wpos.xz : (m.x > m.z ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y));
	vec4 macro = texture(noise, p * 0.083);
	vec4 fine = texture(noise, p * 0.93);
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 base = texture(albedo_map, UV).rgb * brightness;
	if (repaint) base = paint * base / max(mean, vec3(0.01));
	float rough = orm.g, metal = orm.b;
	// The pieces repeat, their history does not
	base *= mix(0.80, 1.16, macro.x);
	rough = clamp(rough * mix(0.82, 1.22, macro.y), 0.05, 1.0);

	float bare = clamp((COLOR.r * wear + fine.x * 0.7 + macro.z * 0.3 - 1.0) * 3.5, 0.0, 1.0);
	float rusty = smoothstep(0.46, 0.62, macro.w * 0.55 + fine.z * 0.5);
	base = mix(base, mix(bare_color, vec3(0.20, 0.085, 0.035), rusty * 0.85), bare);
	metal = mix(metal, 0.9 * (1.0 - rusty * 0.85), bare); rough = mix(rough, mix(0.38, 0.85, rusty), bare);

	float wall = 1.0 - smoothstep(0.35, 0.7, m.y);
	float run = texture(noise, vec2(p.x * 0.85, wpos.y * 0.045 + macro.x * 0.05)).y * texture(noise, vec2(p.x * 2.3, wpos.y * 0.10)).x;
	float dirt = clamp(COLOR.g * 0.9 + (fine.x - 0.55) * 0.35 + (macro.x - 0.5) * 0.25, 0.0, 1.0) * step(0.02, COLOR.g + 0.02);
	dirt = clamp(dirt + smoothstep(0.24, 0.42, run) * wall * streaks * 0.22 + smoothstep(0.55, 0.85, macro.y) * 0.14, 0.0, 1.0) * grime;
	base *= mix(vec3(1.0), vec3(0.17, 0.145, 0.115), min(dirt, 0.95));
	rough = mix(rough, 0.88, dirt * 0.5); metal *= 1.0 - dirt * 0.5;

	float wet = clamp((COLOR.b + wetness + fine.y * 0.35 + macro.x * 0.65 - 0.62) * 2.2, 0.0, 1.0) * step(0.02, COLOR.b + wetness);
	rough *= 1.0 - 0.82 * wet; base *= mix(1.0, 0.52, wet);

	ALBEDO = base; METALLIC = metal; ROUGHNESS = max(rough, 0.05);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - 0.8 * wet * smoothstep(0.7, 0.9, n.y);
	float open = 1.0 - 0.55 * clamp(COLOR.g, 0.0, 1.0);
	EMISSION = gloom * 0.7 * base * (1.0 - metal * 0.6) * (0.75 + 0.35 * n.y) * open * orm.r;
	AO = orm.r * open; AO_LIGHT_AFFECT = 0.25;
}
