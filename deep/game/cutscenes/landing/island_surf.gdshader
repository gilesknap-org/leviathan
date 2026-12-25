shader_type spatial;
// The sea against the foot of the cliff: every few seconds, first here and then there, it goes up white and falls back.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D sheets : filter_linear_mipmap, repeat_disable;
uniform sampler2D shore : filter_linear, repeat_enable;
const float EACH = 12.0;                    // sheets in one burst
uniform float spots = 64.0;
uniform float known = 1.0;
uniform float bulk = 0.0;
uniform float shore_turn = 0.0;
uniform vec2 shore_from = vec2(0.0);
varying vec3 lit;
varying float solid;
varying float worn;
varying vec2 uv;
void vertex() {
	float id = floor(VERTEX.x + 0.5), spot = floor(id / EACH); vec2 corner = vec2(VERTEX.y, VERTEX.z * 2.0 - 1.0);
	float own = hash1(spot * 3.1 + 1.0), every = mix(4.2, 7.5, hash1(spot + 7.0));
	// They run along the shore, one after the other
	float turn = clock / every + spot * 0.31 + own * 0.4, burst = floor(turn);
	vec3 h = hash3(id * 1.7 + burst * 3.3), g = hash3(id * 0.9 + burst * 11.0 + 50.0);
	float hard = mix(0.35, 1.0, pow(hash1(spot * 5.0 + burst * 2.7), 1.6));
	float age = (turn - burst) * every - h.x * 0.45, life = 1.5 + 0.9 * hard;
	float a = (spot + 0.5 + (h.y - 0.5) * 1.5) / spots * 4.4 - 2.2;      // radians from +Z
	vec2 dir = vec2(sin(a), cos(a));
	float r = texture(shore, vec2(a / TAU, 0.5)).r * 200.0 + 3.5 + g.x * 3.5;
	// Not under the jetty
	hard *= mix(0.30, 1.0, smoothstep(5.0, 13.0, abs(dir.x * r + 13.0) + step(0.0, -dir.y) * 50.0));
	float v = mix(5.0, 13.0, hard) * (0.55 + 0.6 * g.y), t = max(age, 0.0);
	vec3 p = vec3(dir.x * r, -0.8 + v * t - 4.9 * t * t, dir.y * r) + vec3(dir.x, 0.0, dir.y) * t * (0.6 + 1.6 * g.z) + vec3(1.2, 0.0, 0.0) * t * t;
	float size = mix(2.6, 6.2, g.y) * (0.55 + t * 0.70) * mix(0.6, 1.15, hard);
	p.xz = mat2(vec2(cos(shore_turn), -sin(shore_turn)), vec2(sin(shore_turn), cos(shore_turn))) * p.xz + shore_from;
	vec3 wp = p + origin, to = normalize(CAMERA_POSITION_WORLD - wp), side = normalize(cross(vec3(0.0, 1.0, 0.0), to)), up = cross(to, side);
	float lean = (h.z - 0.5) * 0.9;
	vec3 placed = wp + to * 7.0 + ((side * cos(lean) + up * sin(lean)) * corner.x + (up * cos(lean) - side * sin(lean)) * corner.y * 1.35) * size;
	float d = distance(CAMERA_POSITION_WORLD, wp);
	solid = known * step(0.0, age) * smoothstep(0.0, 0.12, t) * smoothstep(life, life * 0.4, t) * exp(-d * rain_far) * 0.85 * smoothstep(14.0, 45.0, d);
	worn = clamp(t / life, 0.0, 1.0);
	lit = (sky_glow(vec3(0.0, 1.0, 0.0)) * 2.2 + sky_glow(vec3(0.0, 0.2, -1.0)) * 0.8 + BOLT * (flash * 0.14 + rake * 0.36) + LANTERN * in_beam(wp) * 0.3) * vec3(0.90, 0.97, 1.0) * (1.0 + bulk);
	uv = vec2(corner.x, -corner.y) * 0.25 + 0.25 + 0.5 * vec2(step(0.5, h.z), step(0.5, g.y));
	if (solid < 0.004) placed = CAMERA_POSITION_WORLD + INV_VIEW_MATRIX[2].xyz * 50.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(placed, 1.0);
}
void fragment() {
	float a = texture(sheets, uv).r;
	a = clamp((min(a, 0.75) - 0.03 - 0.36 * worn) * 2.2, 0.0, 1.0);
	ALBEDO = lit * (0.45 + 0.6 * a);
	ALPHA = a * solid;
}
