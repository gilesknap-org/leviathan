shader_type spatial;
// One of her own lamps in driving rain, seen from another boat: a small burning core and a wide soft glow that the rain
// scatters. One quad each, drawn a little in front of its lamp.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.36);
uniform float power = 1.0;
uniform float wide = 0.8;                   // metres, all of the glow
uniform float core = 0.045;                 // metres, what burns
varying float small;
varying float live;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz, to = CAMERA_POSITION_WORLD - at; float d = length(to); to /= d;
	float px = abs(2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y)) * VIEWPORT_SIZE.y / 1080.0;
	small = max(core, px * 1.1) / wide;
	live = power * (0.93 + 0.07 * sin(clock * 11.0 + at.x) * sin(clock * 6.1 + at.y));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to)), up = cross(to, side);
	vec3 p = at + to * min(0.12, d * 0.1) + (side * VERTEX.x + up * VERTEX.y) * wide * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0, q = r / small;
	float burn = exp(-q * q * 1.1) * 2.6;
	float near = 0.55 / (1.0 + q * q * 0.35);
	float air = 0.10 * pow(max(1.0 - r, 0.0), 3.0);
	float edge = smoothstep(1.0, 0.5, r);
	ALBEDO = (tint * (near + air) * edge + mix(tint, vec3(1.0), 0.6) * burn) * live;
	ALPHA = 1.0;
}
