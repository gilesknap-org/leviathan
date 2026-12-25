shader_type spatial;
// Rain on a hard wind. One mesh of streaks; where each one is follows from the clock, so it has no state. A streak is never
// thinner than a pixel, fades instead, and never crosses the wheelhouse.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec3 box = vec3(22.0, 15.0, 22.0);
uniform vec3 wind = vec3(1.8, -10.5, 8.0);
uniform vec3 lens_way = vec3(0.0, 0.0, -4.0);     // how the camera goes
uniform float shutter = 0.030;
uniform float thin = 0.0032;
uniform float bright = 1.0;
varying vec3 lit;
varying vec2 uv;

void vertex() {
	float id = floor(VERTEX.x + 0.5); vec2 corner = VERTEX.yz;      // x -1..1 across, y 0..1 along
	vec3 h = hash3(id * 1.37 + 3.1);
	vec3 v = wind * (0.82 + 0.36 * h.z) + vec3(sin(id) * 0.7, 0.0, cos(id * 1.7) * 0.7);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 middle = eye - INV_VIEW_MATRIX[2].xyz * vec3(box.x, 0.0, box.z) * 0.38;
	vec3 at = middle + mod(h * box + v * clock - middle + box * 0.5, box) - box * 0.5;
	vec3 run = (v - lens_way) * shutter; float longer = length(run) / (14.0 * shutter);
	vec3 a = (to_boat * vec4(at, 1.0)).xyz, b = (to_boat * vec4(at + run, 1.0)).xyz;
	float keep = step(0.02, min(out_of_house(a), min(out_of_house(b), out_of_house((a + b) * 0.5))));
	vec3 to = eye - at; float d = length(to);
	float pixel = 1.15 * d * 2.0 / (PROJECTION_MATRIX[1][1] * -1.0 * VIEWPORT_SIZE.y); pixel = abs(pixel);
	float w = max(thin, pixel);
	vec3 side = normalize(cross(run, to)) * w * 0.5;
	vec3 p = at + run * corner.y + side * corner.x;
	p = mix(eye - INV_VIEW_MATRIX[2].xyz * -50.0, p, keep);
	vec3 edge = abs(at - middle) / (box * 0.5);
	// A layer of coarse streaks keeps its distance: the finer one before it is for what is near
	float near = smoothstep(max(0.5, box.x * 0.05), max(1.8, box.x * 0.16), d) * (1.0 - smoothstep(0.75, 1.0, max(edge.x, max(edge.y, edge.z))));
	// What light it has: the sky's little, and whichever lamp it falls through
	vec3 c = mix(sky_glow(vec3(0.0, 0.4, -1.0)), vec3(0.020, 0.030, 0.040), 0.75 * flash) * 1.1 + BOLT * flash * 0.028;
	c += LANTERN * (in_search(at) * 1.5 + in_beam(at) * 0.20);
	vec3 lamp = a - vec3(0.0, 3.75, -3.95);
	c += vec3(1.0, 0.82, 0.58) * 0.24 / (0.4 + dot(lamp, lamp) * 0.55) * step(a.z, -3.5);
	lit = c * near * bright * min(thin / w, 1.0) * (0.5 + h.y) / max(longer, 1.0);
	uv = vec2(corner.x, corner.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	ALBEDO = lit * (1.0 - uv.x * uv.x * 0.6) * smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.75, uv.y);
	ALPHA = 1.0;
}
