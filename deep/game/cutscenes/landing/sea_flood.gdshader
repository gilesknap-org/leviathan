shader_type spatial;
// The great wave where it stands against the wheelhouse from outside: dark water that climbs the panes, white along its top.
// A box round the house; above the water it is not there.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec2 pane;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; pane = vec2(VERTEX.x + VERTEX.z, VERTEX.y); }
void fragment() {
	vec3 p = world - origin; float tau = clock - surge_at;
	float rag = texture(foam_map, vec2(pane.x / 2.3, pane.y / 5.0 + clock * 0.35)).b - 0.45, up = swell_at(p.xz, clock).x + rag * 0.7 - p.y - 3.5 * smoothstep(1.15, 1.6, tau);   // it falls off the panes sooner than off the sea
	if (up < 0.0) discard;
	// It races past, aft and downwards, full of air at the top and black below
	vec2 q = pane + vec2(clock * 1.9, -clock * 0.9);
	float fine = texture(foam_map, vec2(q.x / 1.7, q.y / 0.9)).r, broad = texture(foam_map, vec2(q.x / 5.3 + 0.4, q.y / 2.3)).r, clouds = texture(foam_map, vec2(q.x / 9.0, q.y / 5.0 + 0.2)).b;
	float air = clamp(exp(-up * 0.9) + (clouds - 0.40) * 1.5, 0.0, 1.0), white = smoothstep(1.06 - air * 0.62, 1.42 - air * 0.52, fine * 0.55 + broad * 0.55);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 1.8 + BOLT * flash * 0.13;
	// and the lamps in the house light it a little from this side
	vec3 deep = above * vec3(0.10, 0.27, 0.26) * (0.5 + 1.6 * air) + vec3(0.0030, 0.0062, 0.0052);
	ALBEDO = mix(deep, vec3(0.62, 0.76, 0.76) * above * (0.7 + 0.6 * fine) + vec3(0.012, 0.010, 0.007), white * 0.85);
}
