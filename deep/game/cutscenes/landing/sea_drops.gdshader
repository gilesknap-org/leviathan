shader_type spatial;
// What flies off the lip of the bow wave all the time: drops and shreds that jump out and forward, hang and fall back into the sea.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
#include "sea_bow.gdshaderinc"
uniform sampler2D sheets : filter_linear_mipmap, repeat_disable;
uniform vec4 own[8];
uniform vec3 own_color[8];
varying vec3 lit;
varying float solid;
varying vec2 uv;
varying flat float shred;
void vertex() {
	float id = floor(VERTEX.x + 0.5); vec2 corner = vec2(VERTEX.y, VERTEX.z * 2.0 - 1.0);
	float life = 0.55 + 0.55 * hash1(id + 3.0), turn = clock / life + hash1(id), birth = floor(turn), age = (turn - birth) * life;
	vec3 h = hash3(id * 1.7 + birth * 3.3), g = hash3(id * 0.9 + birth * 11.0 + 50.0);
	bool big = hash1(id * 2.3) < 0.10;
	// Born on the lip, and from then on the water's and no more the boat's
	float s = 0.2 + 8.5 * pow(h.x, 1.5), side = h.y < 0.5 ? -1.0 : 1.0; vec2 across = vec2(-track.y, track.x) * side;
	vec2 from = boat_at - track * way * age + track * (7.2 - s) + across * (ridge(s) + (g.x - 0.5) * 0.7);
	float up = swell_at(from, clock - age).x + wake_height(from + track * way * age);
	float hard = smoothstep(0.4, 4.5, way) * (0.25 + 0.95 * plunge) * exp(-s * 0.13), leap = (1.2 + 3.6 * g.y * g.y) * (0.5 + 0.8 * hard);
	vec3 v = vec3(across.x, 0.0, across.y) * (0.7 + 2.0 * g.z) * hard + vec3(track.x, 0.0, track.y) * way * 0.45 * h.z + vec3(0.0, leap, 0.0);
	vec3 air = vec3(0.4, 0.0, 2.6);
	vec3 at = vec3(from.x, up - 0.04, from.y) + v * age + air * age * age - vec3(0.0, 4.9, 0.0) * age * age;
	vec3 wp = at + origin, now = v + air * 2.0 * age - vec3(0.0, 9.81, 0.0) * age, to = CAMERA_POSITION_WORLD - wp; float d = length(to); to /= d;
	float size = big ? mix(0.03, 0.08, g.x) * (0.7 + age * 1.2) : mix(0.004, 0.015, g.x * g.x), px = abs(2.2 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y));
	float wide = big ? size : max(size, px);
	solid = smoothstep(0.0, 0.05, age) * smoothstep(life, life * 0.5, age) * step(h.z * 0.7, hard) * min(size / wide * 1.4, 1.0) * (big ? 0.55 : 0.9) * smoothstep(60.0, 30.0, d) * smoothstep(1.0, 5.0, d);
	vec3 along = big ? normalize(cross(to, vec3(0.0, 1.0, 0.0))) : normalize(now + 1e-4), over = normalize(cross(along, to));
	vec3 placed = wp + over * corner.x * wide * (big ? 1.0 : 0.5) + along * corner.y * (big ? wide : max(length(now) * 0.022, wide * 0.6));
	lit = sky_glow(vec3(0.0, 1.0, 0.0)) * 2.3 + BOLT * flash * 0.13 + LANTERN * (in_search(wp) * 0.9 + in_beam(wp) * 0.3);
	for (int i = 0; i < 8; i++) if (own[i].w > 0.0) { float far = distance(own[i].xyz, wp); lit += own_color[i] * 0.050 / (1.0 + far * far / (own[i].w * own[i].w)); }
	shred = big ? 1.0 : 0.0;
	uv = big ? corner * 0.25 + 0.25 + 0.5 * vec2(step(0.5, h.z), step(0.5, g.y)) : corner;
	if (solid < 0.01) placed = CAMERA_POSITION_WORLD + INV_VIEW_MATRIX[2].xyz * 50.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(placed, 1.0);
}
void fragment() {
	float a = shred > 0.5 ? clamp(texture(sheets, uv).r * 1.6 - 0.12, 0.0, 1.0) : (1.0 - uv.x * uv.x) * (1.0 - uv.y * uv.y);
	ALBEDO = lit * vec3(0.90, 0.97, 1.0);
	ALPHA = a * solid;
}
