// The air of the opening, shared by everything out of doors: what the sky gives, how rain hides what is far, and the
// three lights that come and go (lightning, the lighthouse, the Nellie's lamps). All in world space, on the scene's clock.
uniform float clock = 0.0;
uniform vec3 origin = vec3(0.0);            // the scene's own middle
uniform float flash = 0.0;                  // lightning, 0 to 1
uniform vec3 flash_dir = vec3(0.0, 0.3, -1.0);
uniform float rake = 0.0;                   // a second light in the cloud, which goes across the face of the island
uniform vec3 rake_dir = vec3(0.86, 0.36, 0.30);
uniform vec3 beam_from = vec3(0.0, -1000.0, 0.0);
uniform vec3 beam_dir = vec3(1.0, 0.0, 0.0);
uniform float beam_on = 0.0;
uniform vec3 search_from = vec3(0.0, -1000.0, 0.0);
uniform vec3 search_dir = vec3(0.0, 0.0, -1.0);
uniform float search_on = 0.0;
uniform mat4 to_boat;                       // world to the boat
uniform float rain_far = 0.0042;            // how thick the rain hangs, per metre

const vec3 BOLT = vec3(0.62, 0.76, 1.0);
const vec3 LANTERN = vec3(1.0, 0.90, 0.66);

// The sky without its clouds: what water reflects and what far things fade into
vec3 sky_glow(vec3 d) {
	float h = max(d.y, 0.0);
	vec3 night = mix(vec3(0.026, 0.040, 0.053), vec3(0.0065, 0.0105, 0.0155), 1.0 - exp(-h * 3.4));
	float near = max(dot(d, normalize(flash_dir)), 0.0);
	// Lightning by night: one patch of the cloud is alight, and away from it the sky is hardly less black than before
	vec3 lit = BOLT * flash * (0.004 + 0.022 * pow(near, 7.0) + 0.40 * pow(near, 48.0));
	return night + lit;
}

// Light thrown by the lighthouse on a point in the air, before haze
float in_beam(vec3 p) {
	vec3 q = p - beam_from; float along = dot(q, beam_dir);
	float off = length(q - beam_dir * along), wide = 1.2 + max(along, 0.0) * 0.045;
	return step(0.0, along) * exp(-off * off / (wide * wide) * 1.6) * beam_on;
}

float in_search(vec3 p) {
	vec3 q = p - search_from; float along = dot(q, search_dir);
	float off = length(q - search_dir * along), wide = 0.12 + max(along, 0.0) * 0.13;
	return step(0.0, along) * exp(-off * off / (wide * wide) * 1.8) / (1.0 + along * along * 0.0012) * exp(-along * 0.012) * search_on;
}

vec3 far_rain(vec3 color, vec3 from, vec3 at) {
	vec3 d = at - from; float len = length(d); d /= max(len, 0.001);
	// Seen level, the rain takes the brightness of the sky just over the horizon
	vec3 veil = sky_glow(normalize(vec3(d.x, abs(d.y) * 0.5 + 0.035, d.z)));
	// but rain in front of a light behind the hill stays dark itself
	// It hangs in curtains that the wind drives across, leaning
	float way = atan(d.x, -d.z) + d.y * 0.35;
	float curtain = sin(way * 11.0 + clock * 0.10 + 1.7 * sin(way * 4.3 - clock * 0.06)) * 0.5 + sin(way * 27.0 - clock * 0.17 + 1.3 * sin(way * 9.1)) * 0.3;
	return mix(veil * mix(1.0, 0.28, flash), color, exp(-len * rain_far * (1.0 + 0.42 * curtain)));
}

float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
vec3 hash3(float n) { return fract(sin(vec3(n, n + 17.3, n + 41.7) * vec3(127.1, 311.7, 74.7)) * 43758.5453); }

// How far outside the wheelhouse a point in the boat's own space is (roof and overhang included); below 0 is inside
float out_of_house(vec3 b) {
	vec3 q = abs(b - vec3(0.0, 2.2, -1.65)) - vec3(1.66, 1.62, 1.96);
	return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0);
}
