// Wet rock and buildings seen through a mile of rain, by lightning and by their own lamps. Shared by the island as it is in
// the game (island.gdshader) and the hill behind it (island_hill.gdshader, far_mass), which has no paint and goes up into the cloud.
#include "storm_air.gdshaderinc"
uniform bool painted = true;
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emit_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float windows = 0.0;
uniform float pale = 0.0;
uniform float house = 0.0;                  // 1: the station, which lies in the hill's shade so that its windows are what is bright there
uniform float known = 1.0;
uniform float dim = 0.0;                    // 1: only its outline, all of one tone
uniform float bulk = 0.0;                   // 1: seen from high up by night, all of it one dark mass that stands in the spray of its own surf
varying vec3 world;
varying vec3 up_normal;
#ifdef HILL
#include "storm_cloud.gdshaderinc"
#endif
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up_normal = normalize(mat3(MODEL_MATRIX) * (NORMAL / max(vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)), vec3(1e-6)))); }
void fragment() {
	vec3 p = world - origin, v = normalize(CAMERA_POSITION_WORLD - world);
	vec3 n; vec3 base;
	if (painted && !far_mass) {
		vec3 m = texture(normal_map, UV).xyz; m.xy = m.xy * 2.0 - 1.0; m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
		n = normalize((INV_VIEW_MATRIX * vec4(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z, 0.0)).xyz);
		base = texture(color_map, UV).rgb;
	} else { n = normalize(up_normal); base = vec3(0.20, 0.21, 0.22); }
	float rocky = far_mass ? 1.0 : (painted ? 0.0 : 1.0);
	// Beds of stone, at a size that says how large the whole is
	float s = far_mass ? 0.052 : 0.075;
	vec3 w = pow(abs(up_normal), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 a = texture(rock, vec2(p.z, -p.y * 1.4) * s).rgb * w.x + texture(rock, vec2(p.x, -p.y * 1.4) * s).rgb * w.z + texture(rock, p.xz * s).rgb * w.y;
	vec3 na = texture(rock_nrh, vec2(p.z, -p.y * 1.4) * s).xyz * w.x + texture(rock_nrh, vec2(p.x, -p.y * 1.4) * s).xyz * w.z + texture(rock_nrh, p.xz * s).xyz * w.y;
	if (far_mass) {
		vec3 a2 = texture(rock, vec2(p.x + p.z, -p.y * 1.7) * s * 0.23).rgb;
		base = vec3(0.105, 0.112, 0.120) * (0.10 + dot(a, vec3(1.45))) * (0.25 + dot(a2, vec3(1.2)));
		// Beds of harder stone stand out, with wet ledges on them, as they do on the cliff in front
		float bed = texture(noise, vec2((p.x + p.z) * 0.006, p.y * 0.085)).x * 0.7 + texture(noise, vec2((p.x - p.z) * 0.021, p.y * 0.21)).y * 0.3;
		base *= 0.55 + 0.9 * smoothstep(0.38, 0.62, bed);
	} else base *= 0.65 + dot(a, vec3(0.42));
	base = mix(base, vec3(0.17, 0.18, 0.185) * (0.7 + 0.6 * base.r), pale);
	n = normalize(n + vec3((na.x - 0.5) * abs(n.z) , (na.y - 0.5) * 0.9, (na.x - 0.5) * -abs(n.x)) * (far_mass ? 3.0 : 1.1));
	if (far_mass) n = normalize(n + vec3(0.0, (texture(noise, vec2((p.x + p.z) * 0.006, p.y * 0.085)).x - 0.5) * 2.2, 0.0));
	float run = texture(noise, vec2(p.x + p.z, p.y * 0.12) * 0.05).x;                    // water coming down it
	// The light is behind and above: faces turned to us stay black, edges and wet ledges take it
	vec3 l = normalize(flash_dir + vec3(0.0, 0.25, 0.0));
	float lit = max(dot(n, l), 0.0);
	float shine = pow(max(dot(n, normalize(l + v)), 0.0), 26.0) * (0.25 + 1.3 * smoothstep(0.45, 0.75, run));
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * (0.5 + 0.5 * n.y);
	float edge = pow(max(1.0 - abs(dot(normalize(up_normal), v)), 0.0), 5.0) * smoothstep(-0.2, 0.5, up_normal.y);
	// Not every edge: only where water stands on it
	float broken = smoothstep(0.50, 0.70, texture(noise, vec2(p.x + p.z * 0.6, p.y * 0.8) * 0.043).y * 0.6 + run * 0.4) * smoothstep(0.35, 0.75, n.y);
	vec3 col = base * (above * 0.9 + BOLT * flash * (lit * 0.55 + 0.010)) + BOLT * flash * (shine * mix(0.12, 0.55, broken) + edge * broken * 0.30);
	// Light raked across the face of it: ledges, gullies and the deck of the jetty stand out of the dark
	float across = max(dot(n, normalize(rake_dir)), 0.0);
	// The light stands beyond the right shoulder: what lies behind the island's own back has none of it
	float turned = mix(0.03, 1.25, smoothstep(-75.0, 115.0, p.x + p.z * 0.25));
	turned *= mix(1.0, mix(0.16, 1.0, smoothstep(50.0, 85.0, p.x)), house);
	col += turned * (mix(vec3(dot(base, vec3(0.33))), base, 0.35) + 0.015) * BOLT * rake * (pow(across, 3.2) * 5.6 + across * 0.05) * (far_mass ? 0.95 : 1.2) + pale * vec3(0.03) * BOLT * rake;
	if (painted && !far_mass) col += texture(emit_map, UV).rgb * windows * vec3(2.6, 2.2, 1.7);
	col = far_rain(col, CAMERA_POSITION_WORLD, world);
	col *= mix(1.0, mix(0.80, 0.66, smoothstep(0.0, 50.0, p.y)), bulk);
	col = mix(sky_glow(normalize(world - CAMERA_POSITION_WORLD)), col, known);
	// The hill has no top that can be seen, but by night it stays a darker bulk against the cloud
	if (far_mass) {
		col *= mix(1.0, mix(0.66, 1.0, smoothstep(0.0, 0.35, max(flash, rake * 0.3))), known * (1.0 - bulk) * (1.0 - dim));
		float lid = smoothstep(120.0, 220.0, p.y + (texture(noise, p.xz * 0.0041 + clock * 0.0015).y - 0.5) * 90.0) * 0.8;
		vec3 d = normalize(world - CAMERA_POSITION_WORLD);
#ifdef HILL
		if (lid > 0.0) col = mix(col, sky_seen(d), smoothstep(0.0, 0.9, lid));
#endif
	}
	EMISSION = col;
	ALBEDO = base * exp(-distance(world, CAMERA_POSITION_WORLD) * rain_far) * 0.8;
	ROUGHNESS = 0.55; SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
