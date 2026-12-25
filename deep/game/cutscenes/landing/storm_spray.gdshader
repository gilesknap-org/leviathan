shader_type spatial;
// Water thrown up by the bow: up to four throws at a time, each a crowd of torn sheets and drops that fly, are blown aft and
// fall. Placed in the boat's own space. What reaches the wheelhouse is gone before it gets there.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform vec4 throws[4];                     // when, how hard, to which side (-1 to 1), a number of its own
uniform mat4 from_boat;
uniform sampler2D sheets : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 fore_light = vec3(1.0, 0.82, 0.58);
varying vec3 lit;
varying float solid;
varying float worn;
varying float far;
varying vec2 uv;
varying vec2 square;
varying flat float torn;

vec3 flight(vec3 from, vec3 v, float age, float drag, vec3 air) {
	float s = (1.0 - exp(-drag * age)) / drag;
	return from + air * age + (v - air) * s - vec3(0.0, 9.81, 0.0) * (age - s) / drag;
}
void vertex() {
	float id = floor(VERTEX.x + 0.5); vec2 corner = VERTEX.yz * 2.0 - 1.0;
	int which = int(mod(id, 4.0)); vec4 w = throws[which];
	vec3 h = hash3(id * 2.13 + w.w * 7.0), g = hash3(id * 0.71 + 90.0 + w.w * 3.0);
	bool drop = h.x > 0.14;
	float age = clock - w.x - h.y * 0.42, life = drop ? 1.5 : 1.25;
	float hard = w.y;
	float side = g.x < 0.5 + 0.35 * w.z ? 1.0 : -1.0;
	float along = pow(g.y, 1.4);                        // from the stem aft
	vec3 from = vec3(side * mix(0.15, 1.75, sqrt(along)), mix(2.7, 2.0, along) - 0.5, mix(-7.2, -4.9, along));
	vec3 v = vec3(side * mix(0.8, 4.2, g.z), mix(3.6, 8.6, h.z * h.z * 0.6 + g.y * 0.4), mix(-2.5, 2.0, h.z)) * mix(0.62, 1.12, hard);
	// Some of it hardly leaves the rail and some goes high: a torn wall, not a ball
	v *= drop ? 0.70 + 0.75 * g.x : mix(0.45, 1.20, fract(h.x * 53.0));
	vec3 air = vec3(1.0, 0.0, 10.5);
	float drag = drop ? 0.75 : 1.5;
	vec3 p = flight(from, v, max(age, 0.0), drag, air);
	vec3 p2 = flight(from, v, max(age, 0.0) + (drop ? 0.030 : 0.06), drag, air);
	float size = drop ? mix(0.006, 0.020, g.z * g.z) : mix(0.55, 1.6, g.z * g.z) * (0.55 + age * 1.3) * mix(0.7, 1.1, hard);
	float gap = out_of_house(p);
	float alpha = step(0.0, age) * smoothstep(life, life * 0.45, age) * smoothstep(0.0, 0.07, age) * step(0.01, hard);
	alpha *= drop ? step(0.12, gap) * step(0.05, out_of_house(p2)) : smoothstep(size * 0.35, size * 0.95 + 0.1, gap);
	alpha *= drop ? 0.8 : 0.76 * mix(0.6, 1.0, hard);
	vec3 wp = (from_boat * vec4(p, 1.0)).xyz, wq = (from_boat * vec4(p2, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp; float d = length(to); vec3 up = normalize(wq - wp + 1e-5);
	vec3 across = normalize(cross(up, to));
	vec3 placed;
	if (drop) {
		float px = abs(2.3 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y)), wide = max(size, px);
		alpha *= min(size / px, 1.0);
		placed = wp + across * corner.x * wide * 0.5 + (wq - wp) * (corner.y * 0.5 + 0.5);
	} else {
		float turn = (h.z - 0.5) * 0.7; vec3 up2 = normalize(cross(to, across));
		vec3 a2 = across * cos(turn) + up2 * sin(turn), u2 = up2 * cos(turn) - across * sin(turn);
		placed = wp + (a2 * corner.x + u2 * (corner.y * 1.9 + 0.7)) * size;
	}
	if (alpha < (drop ? 0.004 : 0.02)) placed = CAMERA_POSITION_WORLD + INV_VIEW_MATRIX[2].xyz * 50.0;
	vec3 c = sky_glow(vec3(0.0, 1.0, 0.0)) * 2.0 + sky_glow(vec3(0.0, 0.2, -1.0)) * 1.2 + BOLT * flash * 0.16;
	c += LANTERN * (in_search(wp) * 1.3 + in_beam(wp) * 0.35);
	vec3 lamp = p - vec3(0.0, 3.75, -3.95);
	c += fore_light * 0.14 / (0.7 + dot(lamp, lamp) * 0.30);
	lit = c * vec3(0.86, 0.95, 1.0) * (0.75 + 0.5 * g.z);
	worn = clamp(age / life, 0.0, 1.0); far = -(VIEW_MATRIX * vec4(placed, 1.0)).z;
	solid = alpha; torn = drop ? 0.0 : 1.0;
	square = corner;
	uv = drop ? corner : vec2(corner.x, -corner.y) * 0.25 + 0.25 + 0.5 * vec2(step(0.5, h.z), step(0.5, g.y));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(placed, 1.0);
}
void fragment() {
	float a = torn > 0.5 ? texture(sheets, uv).r : (1.0 - uv.x * uv.x) * (1.0 - uv.y * uv.y);
	if (torn > 0.5) {
		// The sheet wears through as it flies
		a = clamp((min(a, 0.62) * (1.0 - 0.45 * smoothstep(0.6, 1.0, a)) - 0.05 - 0.34 * worn) * 2.0, 0.0, 1.0);
		a *= smoothstep(1.0, 0.35, length(square)); a *= a * 0.6 + 0.4;
		// Most of a sheet is holes, and there are hundreds of them in front of each other
		if (a * solid < 0.006) discard;
		vec4 b = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
		a *= smoothstep(0.0, 0.45, -b.z / b.w - far);
	}
	ALBEDO = lit * (0.22 + 0.85 * a * a);
	ALPHA = clamp(a * solid, 0.0, 1.0);
}
