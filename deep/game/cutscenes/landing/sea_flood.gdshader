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
	float rag = 0.30 * sin(pane.x * 2.1 + clock * 5.0) + 0.16 * sin(pane.x * 5.3 - clock * 8.0) + 0.07 * sin(pane.x * 13.0 + clock * 13.0), up = swell_at(p.xz, clock).x + rag * 0.7 - p.y - 3.5 * smoothstep(1.05, 1.45, tau);   // it falls off the panes sooner than off the sea
	if (up < 0.0) discard;
	// It races aft and down past the glass: threads of small bubbles in dark green water, thick at the top and few below
	vec2 way = vec2(0.80, -0.60); float along = dot(pane, way), across = dot(pane, vec2(0.60, 0.80));
	across += (texture(foam_map, pane / 3.3 + vec2(0.0, clock * 0.2)).b - 0.45) * 0.30;
	float threads = texture(foam_map, vec2(across / 0.62, along / 3.4 - clock * 1.5)).r * 0.6 + texture(foam_map, vec2(across / 0.23 + 0.3, along / 1.5 - clock * 2.6)).r * 0.5;
	float beads = texture(foam_map, vec2(across / 0.42, along / 0.60 - clock * 5.0)).r;
	float thick = texture(foam_map, vec2(across / 2.6, along / 9.0 - clock * 0.4)).b, air = clamp(exp(-up * 1.3) + (thick - 0.45) * 1.1, 0.0, 1.0);
	float white = smoothstep(0.90 - air * 0.50, 1.22 - air * 0.50, threads) * (0.45 + 0.55 * beads) * 0.45;     // more, and it looks like leaves
	// Its top is as dark as the sea it belongs to, and torn: a plain pale band there looks like a cut edge
	float torn = smoothstep(0.42, 0.72, threads + (beads - 0.5) * 0.35);
	white = max(white * smoothstep(0.0, 0.8, up), smoothstep(0.55, 0.0, up - 0.45 * threads) * torn * 0.4);
	float above = dot(sky_glow(vec3(0.0, 1.0, 0.0)), vec3(0.6)) * 2.0 + flash * 0.10;
	vec3 deep = above * vec3(0.045, 0.200, 0.155) * (0.40 + 0.30 * air + 0.5 * thick);
	// Our own lamps reach a hand's breadth into it, along the sill most of all
	float ours = exp(-max(pane.y - 0.30, 0.0) * 5.0) + 0.45 * exp(-max(1.30 - pane.y, 0.0) * 6.0);
	vec3 warm = vec3(0.060, 0.034, 0.014) * ours;
	ALBEDO = mix(deep + warm * 0.22, above * vec3(0.42, 0.72, 0.64) + warm, white * 0.75);
}
