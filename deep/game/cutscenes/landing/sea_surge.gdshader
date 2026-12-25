shader_type spatial;
// What the great wave throws: shreds and drops off its lip, that fall down its face or are blown up and stay behind it, and the burst where it meets the
// jetty. Everything follows from the clock alone.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2D sheets : filter_linear_mipmap, repeat_disable;
uniform vec4 lamps[8];
uniform vec3 lamp_color[8];
varying vec3 lit;
varying float solid;
varying float worn;
varying vec2 uv;
varying vec2 square;
varying flat float shred;
void vertex() {
	float id = floor(VERTEX.x + 0.5); vec2 corner = vec2(VERTEX.y, VERTEX.z * 2.0 - 1.0);
	vec3 h = hash3(id * 1.7 + 5.0), g = hash3(id * 0.9 + 61.0);
	bool big = hash1(id * 2.3) < 0.30, pier = hash1(id * 3.1 + 8.0) < 0.24, blown = !pier && hash1(id * 4.7 + 3.0) < 0.55;
	float tau = clock - surge_at, life = big ? 1.15 : 1.4, born, up; vec2 from; vec3 v;
	if (pier) {
		// It runs along the jetty as the crest does
		from = vec2(-12.6 - 2.6 * h.x, mix(111.0, 96.0, h.y));
		born = 1.0 + dot(from - SURGE_BY, SURGE_WAY) / 10.0 + 0.45 * g.x * g.x;
		up = 3.2 + 1.5 * h.z; v = vec3(-3.5 + 5.0 * g.y, 4.0 + 8.5 * g.z * (0.5 + 0.5 * h.z), 2.0 * h.x - 1.0);
	} else {
		float u = mix(-27.0, 21.0, h.x); born = mix(-1.95, 1.4, pow(h.y, 1.25));
		float run = 10.0 * (born - 1.0) - 1.6 * sin(u * 0.11 + 0.7) - 0.7 * sin(u * 0.27 + 2.0) + 1.667 - 0.006 * u * u;
		vec2 along = vec2(-SURGE_WAY.y, SURGE_WAY.x) * -1.0;
		from = SURGE_BY + along * u + SURGE_WAY * (run + (blown ? 0.6 : 2.6 + 1.2 * h.z));
		up = surge(SURGE_BY + along * u + SURGE_WAY * run, born) + 0.1;
		v = vec3(SURGE_WAY.x, 0.0, SURGE_WAY.y) * (blown ? mix(3.5, 8.0, g.x) : mix(10.0, 13.0, g.x)) + vec3(0.0, (blown ? 3.0 + 4.5 * g.y : 1.5 + 2.5 * g.y) + 4.0 * smoothstep(-0.8, -1.6, born), 0.0) + vec3(along.x, 0.0, along.y) * (g.z - 0.5) * 2.0;
	}
	float age = tau - born, hard = clamp(pier ? 1.0 : (up - 0.8) / 2.5, 0.0, 1.0);
	vec3 p = vec3(from.x, up, from.y) + v * age + vec3(0.0, -4.9, 0.0) * age * age, now = v + vec3(0.0, -9.8, 0.0) * age;
	vec3 wp = p + origin, to = CAMERA_POSITION_WORLD - wp; float d = length(to); to /= d;
	float size = big ? mix(0.45, 1.5, g.y * g.y) * (0.6 + age * 1.1) : mix(0.010, 0.040, h.z * h.z), px = abs(2.2 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y)), wide = max(size, px);
	float gap = out_of_house((to_boat * vec4(wp, 1.0)).xyz);
	solid = step(0.0, age) * smoothstep(0.0, 0.06, age) * smoothstep(life, life * 0.45, age) * hard * min(size / wide * 1.3, 1.0) * (big ? 0.80 * smoothstep(size * 0.4, size + 0.1, gap) : 0.85 * step(0.15, gap));
	// A shred is drawn out the way it leaves the crest
	vec3 leaves = now - vec3(SURGE_WAY.x, 0.0, SURGE_WAY.y) * (pier ? 0.0 : 10.0), flat3 = leaves - to * dot(leaves, to);
	vec3 along3 = big ? normalize(flat3 + 1e-3) : normalize(now + 1e-4), over = normalize(cross(along3, to));
	vec3 placed = wp + over * corner.x * wide * (big ? 0.62 : 0.5) + along3 * corner.y * (big ? wide * 1.7 : max(length(now) * 0.014, wide * 0.6));
	lit = sky_glow(vec3(0.0, 1.0, 0.0)) * 2.4 + BOLT * flash * 0.20 + LANTERN * (in_search(wp) * 0.9 + in_beam(wp) * 0.3);
	for (int i = 0; i < 8; i++) if (lamps[i].w > 0.0) { float far = distance(lamps[i].xyz, p); lit += lamp_color[i] * 1.6 / (60.0 + far * far); }
	shred = big ? 1.0 : 0.0; worn = clamp(age / life, 0.0, 1.0); square = corner;
	uv = big ? corner * 0.25 + 0.25 + 0.5 * vec2(step(0.5, h.z), step(0.5, g.x)) : corner;
	if (solid < 0.01) placed = CAMERA_POSITION_WORLD + INV_VIEW_MATRIX[2].xyz * 50.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(placed, 1.0);
}
void fragment() {
	float a = (1.0 - uv.x * uv.x) * (1.0 - uv.y * uv.y);
	if (shred > 0.5) a = clamp((texture(sheets, uv).r - 0.06 - 0.34 * worn) * 1.9, 0.0, 1.0) * smoothstep(1.0, 0.4, length(square));
	if (a * solid < 0.006) discard;
	ALBEDO = lit * vec3(0.90, 0.97, 1.0);
	ALPHA = a * solid;
}
