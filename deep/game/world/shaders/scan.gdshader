shader_type spatial;
// Scanned pieces with their own unwrapped pictures: boulders, planks, posts, furniture.
// On top of the scan lies what the place did to them: rain, the tide's line, dust, handling.
// Vertex colour (only from our own tools): G soot and grease.
render_mode diffuse_burley, specular_schlick_ggx;
#include "shore.gdshaderinc"
global uniform vec3 gloom;
// 0 in a cave: WorldFx says
global uniform float open_sky;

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
// Not zero: the finer surface runs along the scan's own picture (timber along its boards), this many times over it
uniform vec2 grain_along = vec2(0.0);
uniform float grime : hint_range(0.0, 1.0) = 0.4;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float shine = 1.0;
// 1: wood that has drunk its fill. It darkens and keeps its grain; only the puddles are smooth, and they are dark
uniform float soaked : hint_range(0.0, 1.0) = 0.0;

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
			vec4 g = texture(grain_nrh, grain_along.x > 0.0 ? UV * grain_along : p * grain_scale);
			t.xy += (g.xy - 0.5) * mix(0.7, 1.6, soaked) * close;
			base *= mix(1.0, 0.68 + 0.64 * g.a, close);
			grit = mix(0.5, g.a, close);
		}
	}
	float dirt = clamp((COLOR.g + smoothstep(0.52, 0.80, macro.y * 0.6 + fine.x * 0.4) + (1.0 - arm.r) * 0.8) * grime, 0.0, 0.95);
	base *= mix(vec3(1.0), vec3(0.30, 0.255, 0.20), dirt);
	rough = mix(rough, 0.9, dirt * 0.5);

	float falls = rain * mix(0.35, 1.0, open_sky);
	float wet = falls * (0.45 + 0.55 * smoothstep(-0.2, 0.7, n.y));
	float shore = shore_near(wpos);
	if (shore > 0.0) wet = max(wet, max(tide_line(wpos, shore, macro.x, mix(grit, fine.y, 0.5), 1.0, base), shore * 0.85 * smoothstep(-0.5, 0.5, n.y)));
	float film = wet * (0.45 + 0.55 * smoothstep(0.35, 0.65, fine.z));
	float low = dot(base, vec3(0.333));
	base *= mix(1.0, 0.42, film);
	rough = mix(rough, mix(0.07 + 0.26 * rough, 0.26 + 0.30 * rough, soaked), film * 0.95);
	float gloss = film * mix(0.30, 0.03, soaked), pool = 0.0;
	if (falls > 0.0 && n.y > 0.8) {
		// Rain stands in the hollows of the grain and wherever the boards have sunk
		pool = smoothstep(0.47, 0.60, macro.z * 0.70 + fine.y * 0.30 - low * 0.18 + (falls - 0.5) * 0.10 - soaked * 0.02) * smoothstep(0.8, 0.95, n.y);
		base *= mix(1.0, mix(0.40, 0.22, soaked), pool); rough = mix(rough, mix(0.035, 0.27, soaked), pool); t = mix(t, vec3(0.5, 0.5, 1.0), pool * mix(0.94, 0.88, soaked)); gloss = mix(gloss, mix(1.0, 0.11, soaked), pool);
	}

	// Under water nothing shines, and little light gets down
	float dry = shore > 0.0 ? smoothstep(-0.25, 0.10, wpos.y - shore_height) : 1.0;
	gloss *= dry; base *= mix(0.30, 1.0, dry);

	ALBEDO = base; METALLIC = arm.b * (1.0 - dirt * 0.6); ROUGHNESS = clamp(rough * shine, 0.05, 1.0);
	// A welder's arc or a lamp must not stand in a puddle as a hard white dot
	SPECULAR = mix(0.5, mix(0.2, 0.06, pool), soaked);
	NORMAL_MAP = t; NORMAL_MAP_DEPTH = depth;
	// Out of doors the sky lights what faces it, as in rock.gdshader
	float top = clamp(dot(n, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0);
	EMISSION = gloom * base * mix(0.52 + 0.34 * n.y, 0.45 + 1.60 * top * top, max(shore, min(rain * 2.0, 1.0) * open_sky)) * arm.r;
	// Standing water holds a little of the sky, the more the flatter you look along it
	gloss *= max(open_sky, shore);
	if (gloss > 0.0) EMISSION += gloom * vec3(0.42, 0.55, 0.70) * gloss * pow(1.0 - clamp(dot(n, normalize(CAMERA_POSITION_WORLD - wpos)), 0.0, 1.0), 3.0) * smoothstep(0.0, 0.6, n.y);
	AO = arm.r; AO_LIGHT_AFFECT = 0.35;
}
