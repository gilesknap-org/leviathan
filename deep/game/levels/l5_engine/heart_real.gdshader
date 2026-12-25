shader_type spatial;
// The sculptor's heart, opened where people walk: along the vessels to her shoulder, up the first draught, over the crown deck.
render_mode cull_disabled;
#include "res://world/shaders/biplanar.gdshaderinc"
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emission_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 emission : source_color = vec3(0.0);
uniform bool emission_adds = false;
uniform float energy = 1.0;
// Capsules: one end and the radius, the other end
uniform vec4 cut_from[20];
uniform vec3 cut_to[20];
uniform int cuts = 0;
// The deck's box
uniform vec3 box_lo = vec3(0.0);
uniform vec3 box_hi = vec3(0.0);
// Near the ways the sculpture's own paint is stretched past use; there she wears the level's flesh
uniform sampler2D flesh_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flesh_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float d = 99.0;
	for (int i = 0; i < cuts; i++) {
		vec3 way = cut_to[i] - cut_from[i].xyz;
		float t = clamp(dot(wpos - cut_from[i].xyz, way) / dot(way, way), 0.0, 1.0);
		d = min(d, distance(wpos, cut_from[i].xyz + way * t) - cut_from[i].w);
	}
	vec3 past = max(box_lo - wpos, wpos - box_hi);
	d = min(d, max(past.x, max(past.y, past.z)));
	d += 0.12 * sin(wpos.x * 2.3 + wpos.y * 1.7) * sin(wpos.z * 2.9 + wpos.y);
	if (d < 0.0) { discard; }
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 glow = texture(emission_map, UV).rgb;
	// An old edge, drawn in and scarred
	float lip = smoothstep(0.35, 0.0, d);
	ALBEDO = mix(texture(albedo_map, UV).rgb, vec3(0.16, 0.05, 0.05), lip * 0.8);
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 0.6, lip);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	EMISSION = (emission_adds ? emission + glow : emission * glow) * energy * (1.0 - lip * 0.8) * (FRONT_FACING ? 1.0 : 0.04);
	float raw = FRONT_FACING ? smoothstep(7.5, 4.0, d + 0.5 * sin(wpos.x * 1.3 + wpos.z) * sin(wpos.y * 1.1)) : 1.0;
	if (raw > 0.0) {
		vec3 n = normalize(wnormal) * (FRONT_FACING ? 1.0 : -1.0);
		Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos));
		vec2 rh, bh;
		vec3 wn = sample_nrh(flesh_nrh, pl, 0.34, n, 1.35, rh);
		wn = normalize(wn + (sample_nrh(flesh_nrh, pl, 0.085, n, 1.5, bh) - n) * 0.9);
		float grain = dot(sample_color(flesh_map, pl, 0.34).rgb, vec3(0.4, 0.4, 0.2));
		vec3 muscle = mix(vec3(0.050, 0.006, 0.010), vec3(0.34, 0.050, 0.050), smoothstep(0.15, 0.75, grain * 1.3 + bh.y * 0.35 - 0.1));
		ALBEDO = mix(ALBEDO, muscle, raw);
		ROUGHNESS = mix(ROUGHNESS, mix(0.42, 0.22, bh.y), raw);
		AO = mix(AO, 1.0, raw);
		EMISSION = mix(EMISSION, vec3(0.42, 0.030, 0.012) * smoothstep(0.45, 0.9, bh.y) * 0.03 * energy, raw);
		NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), raw);
		NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz), raw));
	}
}
