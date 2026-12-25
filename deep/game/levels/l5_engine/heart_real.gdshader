shader_type spatial;
// The sculptor's heart, opened where people walk: along the vessels to her shoulder, up the first draught, over the crown deck.
render_mode cull_disabled;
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
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	// Inside she is dark raw flesh, not the lit skin seen from behind
	float grain = 0.5 + 0.5 * sin(wpos.y * 5.0 + 2.0 * sin(wpos.x * 1.7) + 2.0 * sin(wpos.z * 1.3));
	if (!FRONT_FACING) { ALBEDO = mix(vec3(0.10, 0.02, 0.02), vec3(0.24, 0.05, 0.04), grain); }
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 0.6, lip);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	EMISSION = (emission_adds ? emission + glow : emission * glow) * energy * (1.0 - lip * 0.8) * (FRONT_FACING ? 1.0 : 0.04);
}
