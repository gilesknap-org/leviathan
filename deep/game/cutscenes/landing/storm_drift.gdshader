shader_type spatial;
// Spindrift: where a crest stands high and sharp the wind takes the top off it and carries it on ahead of the wave, low over
// the water. Each wisp keeps to one place in the sea for one short life, and shows only if there is a crest there to feed it.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 wind = vec3(1.6, 0.0, 9.0);
uniform vec2 box = vec2(150.0, 150.0);
varying vec3 lit;
varying float solid;
varying vec2 uv;
varying flat float own;
void vertex() {
	float id = floor(VERTEX.x + 0.5); vec2 corner = vec2(VERTEX.y, VERTEX.z * 2.0 - 1.0);
	float life = 1.5 + 0.9 * hash1(id + 5.0), turn = clock / life + hash1(id), birth = floor(turn), age = (turn - birth) * life;
	vec3 h = hash3(id * 1.31 + birth * 17.0), g = hash3(id * 0.47 + birth * 5.0 + 40.0);
	// More of them near than far
	vec3 eye = CAMERA_POSITION_WORLD - origin; vec2 middle = eye.xz - INV_VIEW_MATRIX[2].xz * box * 0.40;
	vec2 from = middle + mod((h.xy - 0.5) * box - middle + box * 0.5, box) - box * 0.5;
	vec3 s = swell_at(from, clock - age);
	float feeds = smoothstep(1.5, 2.9, s.x) * smoothstep(1.35, 0.6, abs(s.z + 0.05) * 4.0 + 0.4 * h.z);
	vec2 far2 = from - eye.xz; float size = mix(0.5, 1.5, g.x) * (0.5 + age * 0.9);
	vec2 at2 = from + wind.xz * age * (0.75 + 0.4 * g.y);
	float water = swell_at(at2, clock).x;
	vec3 at = vec3(at2.x, max(s.x + 0.25 + age * (0.5 + 0.9 * g.z) - age * age * 0.5, water + size * 0.35), at2.y);
	vec3 wp = at + origin, to = CAMERA_POSITION_WORLD - wp; float d = length(to); to /= d;
	vec3 along = normalize(wind + vec3(0.0, 0.5 - age * 0.5, 0.0)), up = normalize(cross(to, along) + vec3(0.0, 1e-4, 0.0));
	along = normalize(cross(up, to));
	// Seen along the wind it is short, and thin besides
	float reach = mix(0.35, 1.0, length(cross(to, normalize(wind))));
	vec3 placed = wp + along * corner.x * size * 1.9 * reach + up * corner.y * size * 0.62;
	vec3 b = (to_boat * vec4(wp, 1.0)).xyz;
	solid = feeds * smoothstep(0.0, 0.25, age) * smoothstep(life, life * 0.35, age) * smoothstep(1.5, 5.0, d) * smoothstep(box.y * 0.5, box.y * 0.36, length(from - middle)) * smoothstep(size * 1.2, size * 2.4, out_of_house(b)) * 0.36 * (1.0 - smoothstep(0.10, 0.45, abs(to.y)));
	solid *= exp(-d * rain_far) * smoothstep(0.10, 0.70, length(cross(to, normalize(wind))));
	lit = sky_glow(vec3(0.0, 1.0, 0.0)) * 2.2 + sky_glow(vec3(-to.x, 0.12, -to.z)) * 1.1 + BOLT * flash * 0.09 + LANTERN * (in_search(wp) * 0.22 + in_beam(wp) * 0.25);
	lit *= vec3(0.88, 0.96, 1.0);
	uv = corner; own = h.z + birth;
	if (solid < 0.004) placed = CAMERA_POSITION_WORLD + INV_VIEW_MATRIX[2].xyz * 50.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(placed, 1.0);
}
void fragment() {
	vec2 q = vec2(uv.x * 0.20 - clock * 0.22, uv.y * 0.24) + own * vec2(3.7, 1.9);
	float a = texture(noise, q).x * 0.6 + texture(noise, q * vec2(2.3, 4.1) + 0.3).y * 0.5;
	float shape = (1.0 - uv.x * uv.x) * (1.0 - uv.y * uv.y);
	ALBEDO = lit;
	ALPHA = clamp(smoothstep(0.42, 0.85, a * (0.45 + 0.75 * shape)) * smoothstep(0.0, 0.4, shape) * solid, 0.0, 1.0);
}
