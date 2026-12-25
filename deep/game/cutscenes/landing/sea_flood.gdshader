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
	float fine = texture(foam_map, vec2(pane.x / 1.1, pane.y / 1.9 - clock * 0.8)).r, broad = texture(foam_map, vec2(pane.x / 3.1 + 0.4, pane.y / 4.1 - clock * 0.5)).r;
	float torn = fine * 0.55 + broad * 0.55, white = exp(-up * 1.5) + 0.35 * smoothstep(0.3, 1.0, tau);
	white = smoothstep(1.02 - white * 0.75, 1.22 - white * 0.55, torn);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 1.8 + BOLT * flash * 0.13;
	ALBEDO = mix(above * vec3(0.07, 0.17, 0.17) * exp(-up * 0.5), vec3(0.70, 0.78, 0.80) * above * 1.3, white);
}
