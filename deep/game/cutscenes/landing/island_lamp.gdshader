shader_type spatial;
// A lamp far off in the rain: a hard small core, never less than a pixel or two, in a little glow. One quad each.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.36);
uniform float power = 1.0;
uniform float size = 0.22;                  // metres, the lamp itself
uniform float bulk = 0.0;
uniform float beacon = 0.0;                 // 1: brightest when the beam looks at us
varying float strength;
varying float core;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz, to = CAMERA_POSITION_WORLD - at; float d = length(to); to /= d;
	float px = abs(2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y)) * VIEWPORT_SIZE.y / 1080.0;
	// Its light dips to the sea; who hangs above that sees the lens blaze all the same as it comes round
	float faces = max(abs(dot(beam_dir, to)), bulk * abs(dot(normalize(beam_dir.xz), normalize(to.xz))));
	float look = beacon * pow(faces, 900.0) * beam_on;
	float half_size = max(size * 9.0, px * 9.0) * (1.0 + look * (5.0 + 5.0 * bulk));
	core = max(size, px * 1.05) / half_size;
	strength = power * exp(-d * rain_far * 0.62) * (1.0 + look * (5.0 + 4.0 * bulk)) * (0.86 + 0.14 * sin(clock * 9.0 + at.x) * sin(clock * 5.3 + at.z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to)), up = cross(to, side);
	vec3 p = at + to * min(1.0, d * 0.1) + (side * VERTEX.x + up * VERTEX.y) * half_size * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float c = smoothstep(core * 1.3, core * 0.7, r) * 3.2;
	float halo = 0.30 * exp(-r * 5.5) * smoothstep(1.0, 0.6, r);
	ALBEDO = (tint * (halo + c * 0.75) + vec3(c * 0.25 * (1.0 - bulk))) * strength;
	ALPHA = 1.0;
}
