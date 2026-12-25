shader_type spatial;
// Scanned pieces with their own unwrapped pictures: boulders, planks, posts, furniture.
// On top of the scan lies what the place did to them: rain, the tide's line, dust, handling.
// Vertex colour (only from our own tools): G soot and grease.
render_mode diffuse_burley, specular_schlick_ggx;
#include "shore.gdshaderinc"
global uniform vec3 gloom;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// Close to: a finer surface laid over the scan, whose own picture is too coarse for the length of an arm
uniform sampler2D grain_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float brightness = 1.0;
// 1 is the scan's own colour, 0 grey
uniform float colour : hint_range(0.0, 1.5) = 1.0;
uniform float depth = 1.0;
uniform float grain = 0.0;
uniform float grain_scale = 1.6;
uniform float grime : hint_range(0.0, 1.0) = 0.4;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float shine = 1.0;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnormal), m = abs(n);
	vec2 p = m.y > max(m.x, m.z) ? wpos.xz : (m.x > m.z ? wpos.zy : wpos.xy);
	vec4 macro = texture(noise, p * 0.11);
	vec4 fine = texture(noise, p * 0.74);
	vec3 arm = texture(arm_map, UV).rgb;
	vec3 base = texture(albedo_map, UV).rgb;
	base = mix(vec3(dot(base, vec3(0.30, 0.55, 0.15))), base, colour) * tint * brightness;
	base *= mix(0.78, 1.20, macro.x);
	float rough = clamp(arm.g * mix(0.88, 1.12, macro.y), 0.05, 1.0), grit = 0.5;
	vec3 t = texture(normal_map, UV).xyz;
	if (grain > 0.0) {
		float close = smoothstep(11.0, 3.0, length(VERTEX)) * grain;
		if (close > 0.0) {
			vec4 g = texture(grain_nrh, p * grain_scale);
			t.xy += (g.xy - 0.5) * 0.7 * close;
			base *= mix(1.0, 0.68 + 0.64 * g.a, close);
			grit = mix(0.5, g.a, close);
		}
	}
	float dirt = clamp((COLOR.g + smoothstep(0.52, 0.80, macro.y * 0.6 + fine.x * 0.4) + (1.0 - arm.r) * 0.8) * grime, 0.0, 0.95);
	base *= mix(vec3(1.0), vec3(0.30, 0.255, 0.20), dirt);
	rough = mix(rough, 0.9, dirt * 0.5);

	float wet = rain * (0.45 + 0.55 * smoothstep(-0.2, 0.7, n.y));
	float shore = shore_near(wpos);
	if (shore > 0.0) wet = max(wet, max(tide_line(wpos, shore, macro.x, mix(grit, fine.y, 0.5), 1.0, base), shore * 0.6 * smoothstep(-0.3, 0.6, n.y)));
	float film = wet * (0.45 + 0.55 * smoothstep(0.35, 0.65, fine.z));
	base *= mix(1.0, 0.45, film);
	rough = mix(rough, 0.16 + 0.30 * rough, film * 0.9);

	ALBEDO = base; METALLIC = arm.b * (1.0 - dirt * 0.6); ROUGHNESS = clamp(rough * shine, 0.05, 1.0);
	NORMAL_MAP = t; NORMAL_MAP_DEPTH = depth;
	EMISSION = gloom * 0.75 * base * (0.70 + 0.45 * n.y) * arm.r;
	AO = arm.r; AO_LIGHT_AFFECT = 0.35;
}
