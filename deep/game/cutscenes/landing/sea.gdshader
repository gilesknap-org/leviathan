shader_type spatial;
// The open sea in a storm at night. Swell from sea_waves, chop from a loop of real wind sea, foam that is born on crests and
// drawn out down their backs. It lights itself from the sky's own formula, so only lamps come through light().
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx, ambient_light_disabled, fog_disabled, shadows_disabled;
#include "storm_air.gdshaderinc"
#include "sea_waves.gdshaderinc"
uniform sampler2DArray chop : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
#include "sea_bow.gdshaderinc"
uniform sampler2D hull : filter_linear, repeat_disable;
uniform sampler2D shore : filter_linear, repeat_enable;
uniform float shore_turn = 0.0;             // how far the landing is turned, radians
uniform vec2 shore_from = vec2(0.0);
uniform float bulk = 0.0;                   // the island as it is seen from high up, see island_stone
uniform float known = 1.0;                  // 0 until the island has been seen: nothing gives it away
uniform vec4 lamps[8];                      // place in the scene, reach
uniform vec3 lamp_color[8];
uniform vec4 own[8];                        // the boat's own lamps: place in the world, reach
uniform vec3 own_color[8];
varying vec3 at;                            // scene space, before the swell moved it
varying vec3 world;

vec3 chop_at(vec2 p, float t, float lod) {
	float f = fract(t / 8.0) * 32.0; float a = floor(f);
	return (mix(textureLod(chop, vec3(p / 36.0, a), lod), textureLod(chop, vec3(p / 36.0, mod(a + 1.0, 32.0)), lod), f - a).xyz - 0.5) * 8.0;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	float d = distance(at.xz + origin.xz, CAMERA_POSITION_WORLD.xz);
	vec3 s = swell_at(at.xz, clock);
	float keep = smoothstep(1500.0, 700.0, d);
	at.y = s.x * keep;
	at.y += chop_at(at.xz, clock, 1.0).z * 0.17 * smoothstep(130.0, 40.0, d) * mix(0.6, 1.0, shelter(at.xz));
	at.y += wake_height(at.xz);
	world = at + origin;
	float tau = clock - surge_at;
	if (surging(tau)) {
		// Behind the crest she comes up through it, and it falls away from her sides
		vec3 her = (to_boat * vec4(world, 1.0)).xyz;
		world.y -= max(her.y - 1.2, 0.0) * smoothstep(0.95, 1.22, tau) * smoothstep(11.0, 3.5, length(her.xz * vec2(1.0, 0.55)));
		// Its lip is thrown out ahead of it and hangs over its own face. The noise is no finer than the mesh, or the lip goes in zigzags
		vec2 q = surge_place(at.xz, tau); float over = (q.x - 0.2) / 1.7;
		over = exp(-over * over) * surge_crest(at.xz, q.y, tau) / 7.4 * smoothstep(-1.3, -0.1, tau) * (0.35 + 1.3 * textureLod(foam_map, vec2(q.y / 17.0, tau * 0.05), 6.0).b);
		world += vec3(SURGE_WAY.x * 2.6, -0.35 + 2.4 * (textureLod(foam_map, vec2(q.y / 9.0 + 0.4, tau * 0.35), 5.0).r - 0.40), SURGE_WAY.y * 2.6) * over;
	}
	VERTEX = world - MODEL_MATRIX[3].xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// See tools/setpieces/sea_hull.py, which made the picture of it
float hull_width(vec3 b) { return texture(hull, ((b.zy + vec2(7.6, 1.7)) * 10.0 + 0.5) / vec2(153.0, 48.0)).r * 3.0; }

void fragment() {
	vec3 b = (to_boat * vec4(world, 1.0)).xyz;
	float side = 9.0, tau = clock - surge_at; bool great = surging(tau);
	if (abs(b.z) < 9.0 && abs(b.x) < 5.0) {
		float w = hull_width(b);
		// What stands higher than her rail goes over it, and is off her decks again as the panes come clear
		if (abs(b.x) < w - 0.05 && abs(b.z) < 7.4 && b.y < mix(2.0, 2.9, smoothstep(-3.6, -7.0, b.z)) + (great ? 9.0 * smoothstep(1.08, 1.22, tau) : 0.0)) discard;
		side = max(abs(b.x) - w, 0.0) + max(-6.0 - b.z, 0.0) + max(b.z - 7.3, 0.0);
	}
	vec2 p = at.xz;
	// It stands against the panes and does not come in
	if (great && out_of_house(b) < 0.03) discard;
	vec3 to_eye = CAMERA_POSITION_WORLD - world; float dist = length(to_eye); vec3 v = to_eye / dist;
	float open_sea = shelter(p);
	vec3 s = still_at(p, clock);

	// Chop, twice over: the second turned and larger, so that no pattern repeats
	float f = fract(clock / 8.0) * 32.0, fa = floor(f), fb = mod(fa + 1.0, 32.0);
	vec3 c1 = (mix(texture(chop, vec3(p / 36.0, fa)), texture(chop, vec3(p / 36.0, fb)), f - fa).xyz - 0.5) * 8.0;
	mat2 turn = mat2(vec2(0.883, 0.469), vec2(-0.469, 0.883));
	vec2 q = turn * p / 61.0 + 0.31;
	float g = fract(clock / 10.4 + 0.4) * 32.0, ga = floor(g), gb = mod(ga + 1.0, 32.0);
	vec3 c2 = (mix(texture(chop, vec3(q, ga)), texture(chop, vec3(q, gb)), g - ga).xyz - 0.5) * 8.0;
	c2.xy = c2.xy * turn;
	vec3 r1 = (texture(ripple, p / 5.0 + vec2(0.02, 0.16) * clock).xyz - 0.5) * 8.0;
	vec3 r2 = (texture(ripple, (turn * p) / 2.3 + vec2(-0.05, 0.27) * clock).xyz - 0.5) * 8.0;
	float gust = 0.55 + 0.9 * texture(foam_map, p / 310.0 + vec2(0.0, -0.02) * clock).b;
	float small = smoothstep(90.0, 8.0, dist);
	vec2 slope = s.yz + (c1.xy * 0.105 + c2.xy * 0.085) * gust * mix(0.55, 1.0, open_sea) + (r1.xy * 0.050 + r2.xy * 0.045) * small * gust;

	// Foam. Whole crests break, not all of them, and leave lace that the wave draws out behind it
	float high = s.x / (3.9 * max(open_sea, 0.42)) + c1.z * 0.05 + c2.z * 0.07;
	vec2 drift = p + slope * 1.5;
	float patches = texture(foam_map, p / 140.0 + 0.37).b;
	// From high up a whole front would be white at once: there it is seen that a crest breaks here and there, a few boats' lengths at a time
	float aloft = smoothstep(9.0, 34.0, CAMERA_POSITION_WORLD.y - origin.y);
	float here = (texture(foam_map, (turn * p) / 83.0 + 0.11).b - 0.5) * 2.6 + (texture(foam_map, p / 31.0 + 0.53).b - 0.5) * 1.2;
	float lace = texture(foam_map, drift / 7.5).r;
	float lace2 = texture(foam_map, (turn * drift) / 19.0).r;
	float streak = texture(foam_map, vec2(drift.y / 34.0 - clock * 0.012, drift.x / 11.0)).g;
	float streak2 = texture(foam_map, vec2(drift.y / 90.0, drift.x / 31.0 + 0.4)).g;
	float back = smoothstep(0.10, -0.12, s.z);          // the side the wave has already left
	float crest = smoothstep(0.70, 1.05, high + (patches - 0.45) * 1.5 + (here * 1.7 - 0.50) * aloft) * mix(0.55, 1.0, open_sea);
	// Close by, what is one white sheet from afar is lace of a hand's breadth, and the dark water stands in its holes
	float close = smoothstep(55.0, 14.0, dist);
	float bubbles = 0.5, relief = smoothstep(26.0, 5.0, dist);
	float web = lace * 0.62 + lace2 * 0.5;
	if (close > 0.0) {
		float hand = texture(foam_map, (turn * drift) / 2.3 + 0.7).r;
		bubbles = hand * 0.55 + texture(foam_map, drift / 0.83).r * 0.45;
		web = mix(web, lace * 0.40 + lace2 * 0.28 + hand * 0.42, close);
	}
	float white = smoothstep(1.02 - crest * mix(1.02, 0.52, close), 1.28 - crest * mix(0.80, 0.56, close), web) * smoothstep(0.02, 0.35, crest);
	float trail = smoothstep(0.30, 0.95, high + 0.35 + (patches - 0.5) * 1.3 + (here * 1.2 - 0.36) * aloft) * mix(0.35, 1.0, back) * mix(0.55, 1.0, open_sea);
	white = max(white, trail * smoothstep(0.50, 0.86, lace * 0.55 + streak2 * 0.62) * 0.55);
	white = max(white, smoothstep(0.56, 0.86, streak * 0.60 + streak2 * 0.52) * (0.10 + 0.42 * back * gust * open_sea));
	// Round the boat: the wave she pushes, breaking along its top; the wash between it and her side; what she leaves astern
	float milk = 0.0;
	vec2 rel = p - boat_at; float astern = 7.2 - dot(rel, track), off = dot(rel, vec2(-track.y, track.x));
	if (astern > -3.0 && astern < 480.0 && abs(off) < 48.0) {
		const float e = 0.12;
		float h0 = wake_height(p); vec2 lean = vec2(wake_height(p + vec2(e, 0.0)) - h0, wake_height(p + vec2(0.0, e)) - h0) / e;
		slope += lean;
		float go = smoothstep(0.4, 4.5, way) * 0.85 + 0.15, hard = go * (0.62 + 0.75 * plunge);
		float c = abs(off), wide = 0.62 + 0.055 * max(astern, 0.0), from_ridge = (c - ridge(astern)) / wide;
		// Torn water, finer than the sea's own lace, that hangs behind as she goes. It is laid along the wave and up its side, not
		// from above, or a steep face would draw it out smooth
		float steep = smoothstep(0.25, 0.9, length(lean));
		vec2 tp = p + c2.xy * 0.05 + mix(slope * 0.5, normalize(lean + 1e-4) * h0 * 1.4, steep);
		vec3 fine = texture(foam_map, tp / 3.1).rgb, broad = texture(foam_map, (turn * tp) / 7.3 + 0.2).rgb;
		float torn = fine.r * 0.55 + broad.r * 0.60;
		float clots = texture(foam_map, tp / 23.0 + 0.6).b, shreds = texture(foam_map, tp / 5.7 + 0.4).b;
		// White along the lip only, and that is ragged; from it lace runs down the face with the dark water showing through
		float ragged = from_ridge + (shreds - 0.45) * 1.5;
		float fades = exp(-max(astern - 3.0, 0.0) * 0.052) * smoothstep(-0.9, 1.6, astern) * hard;
		float lip = exp(-ragged * ragged * 9.0) * fades * 1.25;
		float face = exp(-from_ridge * from_ridge * (from_ridge > 0.0 ? 1.1 : 0.8)) * fades * (0.44 + 0.26 * smoothstep(1.5, 9.0, astern));
		float wash = smoothstep(0.2, -1.0, from_ridge) * exp(-max(astern - 6.0, 0.0) * 0.050) * smoothstep(0.0, 2.5, astern) * (0.30 + 0.30 * hard);
		float aft = astern - 14.2, band = 1.9 + 9.0 * (1.0 - exp(-max(aft, 0.0) * 0.0061));
		float churn = smoothstep(-0.8, 0.8, aft) * smoothstep(band * 1.25, band * 0.55, c + (clots - 0.45) * 1.8) * mix(exp(-max(aft, 0.0) * 0.017), exp(-max(aft, 0.0) * 0.006), 0.5) * go * (0.65 + 0.35 * smoothstep(0.0, band, c));
		float skin = (exp(-side * 5.0) * 0.8 + exp(-side * 1.1) * 0.30) * go;
		float push = min(max(max(lip, face), max(max(wash, churn * 1.05), skin)), 1.0);
		float holds = 1.10 - push * 0.74;
		white = max(white, smoothstep(holds, holds + 0.20, torn + (clots - 0.45) * 0.45) * min(push * 2.2, 1.0));
		milk = clamp(max(churn * 1.1, max(lip * 0.6, wash * 0.8)), 0.0, 1.0);
		if (relief > 0.0) bubbles = mix(bubbles, fine.r * 0.5 + texture(foam_map, tp / 0.83).r * 0.5, steep);
		slope += (r1.xy * 0.10 + r2.xy * 0.12) * relief;
	}
	// The great wave. Its face is dark and drawn upwards; its lip is torn and falls down the face in tongues; behind it all is white
	float stands = 0.0, edge = 0.0, under = 0.0;
	if (great) {
		vec3 sg = surge_slope(p, clock); vec2 q = surge_place(p, tau);
		stands = clamp(surge_crest(p, q.y, tau) / 7.4, 0.0, 1.0);
		slope = slope * mix(1.0, 0.8, stands) + sg.yz;
		under = smoothstep(0.02, -0.06, dot(normalize(vec3(-s.y - sg.y, 1.0, -s.z - sg.z)), v)) * smoothstep(0.0, 0.1, stands);
		float grown = smoothstep(-1.8, -0.5, tau);
		// Down the face by the way the water goes, not by the map, or a steep wall would draw everything out into icicles
		float down = q.x + max(surge_crest(p, q.y, tau) - sg.x, 0.0) * 0.85 * step(0.0, q.x);
		float lobes = textureLod(foam_map, vec2(q.y / 21.0 + 0.2, 0.31 + down / 40.0 - tau * 0.06), 4.0).b, shreds = texture(foam_map, vec2(q.y / 7.0, down / 8.0 - tau * 0.45)).b;
		float tongue = 1.3 + (mix(0.0, 4.6, smoothstep(0.32, 0.66, lobes)) + (shreds - 0.42) * 4.4) * grown;
		float sway = q.y + (textureLod(foam_map, vec2(q.y / 19.0, down / 19.0 - tau * 0.2), 6.0).b - 0.45) * 2.5;     // or it hangs in straight bars; finer noise would lay it in bands
		float falls = texture(foam_map, vec2(sway / 4.3, down / 4.9 - tau * 0.75)).r, fine = texture(foam_map, vec2(sway / 1.5, down / 1.7 - tau * 1.7)).r;
		float torn = falls * 0.55 + fine * 0.50 + lace * 0.08;
		float lip = smoothstep(tongue + 1.1, tongue - 0.7, down) * smoothstep(-2.6 - 2.5 * lobes, -0.9, q.x) * smoothstep(0.12, 0.5, stands);
		float drawn = texture(foam_map, vec2(q.y / 1.1 + c1.x * 0.02, dot(p, SURGE_WAY) / 17.0)).g;
		float veins = smoothstep(9.0, 1.0, q.x) * step(0.0, q.x) * stands;
		// What foam lay on the sea is drawn out thin as the face takes it up: the wall itself is black water
		float face = smoothstep(21.0, 11.0, q.x) * step(0.0, q.x) * sqrt(stands);
		white = max(white * (1.0 - 0.90 * face), smoothstep(1.0 - lip * 0.92, 1.16 - lip * 0.70, torn) * smoothstep(0.0, 0.2, lip));
		white = max(white, smoothstep(0.72, 1.0, drawn * 0.85 + lace * 0.22) * face * 0.38);
		milk = max(milk, max(lip * 0.8, veins * smoothstep(5.0, 0.0, q.x) * 0.35));
		// Its back is black water again, and what the crest has left lies on it in torn lace that thins out
		float back = smoothstep(0.5, -1.6, q.x) * smoothstep(-34.0, -10.0, q.x) * grown * smoothstep(0.05, 0.3, stands);
		vec2 bp = p + slope * 0.35 + c2.xy * 0.06;
		float rags = texture(foam_map, bp / 3.4).r * 0.5 + texture(foam_map, (turn * bp) / 1.4 + 0.3).r * 0.3 + texture(foam_map, bp / 11.0 + 0.6).r * 0.3, gaps = texture(foam_map, bp / 17.0 + 0.15).b;
		white = mix(white, smoothstep(0.60, 0.80, rags + (gaps - 0.46) * 0.9) * 0.8, back);
		milk = mix(milk, 0.45, back);
		edge = smoothstep(4.2, 0.4, q.x) * smoothstep(-2.5, 0.0, q.x) * stands;
		bubbles = mix(bubbles, fine, max(lip, back * 0.6));
	}
	// Against the cliffs it goes white and falls back
	vec2 sp = p - shore_from;
	float land = length(sp) - texture(shore, vec2((atan(sp.x, sp.y) - shore_turn) / TAU, 0.5)).r * 200.0;
	if (land < 60.0) {
		float beat = sin(clock * 0.75 + patches * 9.0 + land * 0.10);
		float broad = texture(foam_map, (turn * p) / 47.0 + vec2(0.0, clock * 0.004)).r * 0.6 + lace2 * 0.5;
		float surf = smoothstep(13.0, 1.0, land - 2.5 * beat);
		float left = smoothstep(44.0, 6.0, land) * (0.75 + 0.25 * beat);            // what has run back off the rock
		white = max(white, known * max(smoothstep(0.98 - surf * 0.85, 1.22 - surf * 0.60, web * 0.6 + broad * 0.5), smoothstep(1.02 - left * 0.42, 1.30 - left * 0.40, broad + (patches - 0.45) * 0.7) * 0.55));
		milk = max(milk, known * surf * 0.8);
	}
	float thick = white * mix(0.65 + 0.35 * lace, 0.45 + 0.70 * bubbles, relief);

	// Far water shows its slopes as roughness
	float blur = clamp(dist / 420.0, 0.0, 1.0);
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (dot(n, v) < 0.02) n = normalize(n + v * (0.02 - dot(n, v)));
	float facing = max(dot(n, v), 0.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - min(facing, 1.0), 5.0) * mix(0.85, 0.42, blur);
	vec3 r = reflect(-v, n); r.y = abs(r.y) + 0.04; r = normalize(r);
	// Close to her the water shows her side and her lit windows, and not the sky
	vec4 her = vec4(0.0);
	if (abs(b.x) < 16.0 && abs(b.z) < 20.0) {
		vec3 rb = normalize(mat3(to_boat) * r) + 1e-5, inv = 1.0 / rb, far1 = (vec3(0.0, 1.0, 0.0) - b) * inv, reach1 = abs(inv) * vec3(2.25, 1.0, 6.9);
		float in1 = max(max(far1.x - reach1.x, far1.y - reach1.y), far1.z - reach1.z), out1 = min(min(far1.x + reach1.x, far1.y + reach1.y), far1.z + reach1.z);
		vec3 far2 = (vec3(0.0, 2.8, -1.75) - b) * inv, reach2 = abs(inv) * vec3(1.65, 1.1, 2.1);
		float in2 = max(max(far2.x - reach2.x, far2.y - reach2.y), far2.z - reach2.z), out2 = min(min(far2.x + reach2.x, far2.y + reach2.y), far2.z + reach2.z);
		if (out1 > max(in1, 0.0)) her = vec4(vec3(0.0), 0.88);
		else if (out2 > max(in2, 0.0)) {
			vec3 hits = b + rb * in2; float pane = smoothstep(2.50, 2.62, hits.y) * smoothstep(3.52, 3.40, hits.y);
			her = vec4(vec3(1.0, 0.60, 0.26) * 0.42 * pane, 0.88);
		}
		her *= smoothstep(16.0, 9.0, length(vec2(max(abs(b.x) - 2.0, 0.0), max(abs(b.z) - 7.0, 0.0))));
	}
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 0.6 + sky_glow(normalize(vec3(n.x, 0.55, n.z))) * 0.8;

	// Light that has gone into the wave and comes out green near a thin crest
	vec3 body = vec3(0.0020, 0.0060, 0.0078) + above * vec3(0.030, 0.085, 0.090);
	body += milk * vec3(0.10, 0.25, 0.25) * above * (0.5 + 0.8 * lace);       // air beaten into it
	float thin = max(smoothstep(0.35, 1.25, high), edge * 1.3) * (0.35 + 0.65 * pow(max(dot(-v, normalize(flash_dir)), 0.0), 2.0));
	body += thin * vec3(0.030, 0.105, 0.098) * (above * 5.0 + BOLT * flash * 0.10);
	float lit_by_beam = in_beam(world + vec3(0.0, 2.0, 0.0));
	float lit_by_search = in_search(world);
	// Her searchlight and her lamps stand a few metres from that wall and would burn it out
	lit_by_search *= 1.0 - 0.85 * stands;
	vec3 glare = LANTERN * (lit_by_beam * (0.10 + 0.22 * bulk) + lit_by_search * 0.9);
	vec3 water = body * (1.0 - fresnel) + mix(sky_glow(r), her.rgb, her.a) * fresnel + glare * vec3(0.010, 0.017, 0.016);
	vec3 froth = vec3(0.70, 0.78, 0.80) * (above * 2.3 + BOLT * flash * 0.13 * max(dot(n, normalize(flash_dir + vec3(0.0, 0.8, 0.0))), 0.0) + glare);

	froth *= mix(1.0, 0.45 + 0.95 * bubbles, relief);
	// By night the island's foot is known by its surf
	froth *= 1.0 + 1.6 * bulk * smoothstep(20.0, 4.0, land);
	// The lip in the jetty's lamps, and the lightning behind it comes through where it is thin
	froth += edge * (BOLT * flash * 0.16 + sky_glow(vec3(0.0, 1.0, 0.0)) * 0.8);
	if (great) for (int i = 0; i < 8; i++) if (lamps[i].w > 0.0) { vec3 to = lamps[i].xyz - (world - origin); float far = length(to); froth += lamp_color[i] * 1.6 / (60.0 + far * far) * (0.35 + 0.65 * max(dot(n, to / far), 0.0)); }
	// Lamps ashore, broken up on the water
	vec3 spark = vec3(0.0);
	float rough = mix(0.055, 0.20, blur);
	for (int i = 0; i < 8; i++) {
		if (lamps[i].w <= 0.0) continue;
		vec3 to = lamps[i].xyz + origin - world; float far = length(to); to /= far;
		vec3 half_way = normalize(to + v); float c = max(dot(n, half_way), 0.0);
		float a2 = rough * rough, dd = c * c * (a2 - 1.0) + 1.0;
		spark += lamp_color[i] * a2 / (dd * dd) * 0.030 * (0.05 + 0.95 * pow(1.0 - clamp(dot(half_way, v), 0.0, 1.0), 5.0)) / (1.0 + far * far / (lamps[i].w * lamps[i].w));
	}
	if (dot(rel, rel) < 1600.0) for (int i = 0; i < 8; i++) {
		if (own[i].w <= 0.0) continue;
		vec3 to = own[i].xyz - world; float far = length(to); to /= far;
		vec3 half_way = normalize(to + v); float c = max(dot(n, half_way), 0.0), a2 = 0.0064, dd = c * c * (a2 - 1.0) + 1.0;
		// She stands between her port lamp and the water to starboard
		float over = (to_boat * vec4(own[i].xyz, 1.0)).x;
		float falls = (abs(over) < 1.0 ? 1.0 : smoothstep(-1.2, 2.4, b.x * sign(over))) / (1.0 + far * far / (own[i].w * own[i].w));
		spark += own_color[i] * a2 / (dd * dd) * 0.009 * (0.05 + 0.95 * pow(1.0 - clamp(dot(half_way, v), 0.0, 1.0), 5.0)) * falls;
		froth += own_color[i] * 0.055 * (0.35 + 0.65 * max(dot(n, to), 0.0)) * falls * mix(1.0, 0.45 + 0.95 * bubbles, relief);
	}
	// However bright the lamp, the water breaks it into strokes and never turns into one white patch
	spark *= 1.0 - 0.75 * stands;
	spark /= 1.0 + 0.8 * max(spark.r, max(spark.g, spark.b));
	vec3 col = mix(water + spark, froth, clamp(thick, 0.0, 1.0));
	col = far_rain(col, CAMERA_POSITION_WORLD, world);
	// Seen from below, while the great wave stands over our eye, it does not mirror the sky: it is the dark water of sea_flood
	col = mix(col, (dot(sky_glow(vec3(0.0, 1.0, 0.0)), vec3(0.6)) * 2.0 + flash * 0.10) * vec3(0.045, 0.200, 0.155) * (0.75 + 0.5 * lace) + vec3(0.0010, 0.0016, 0.0012), under);
	EMISSION = col;
	ALBEDO = mix(vec3(0.004, 0.012, 0.014), vec3(0.62, 0.68, 0.70), thick) * exp(-dist * rain_far);
	ROUGHNESS = mix(mix(0.10, 0.34, blur), 0.8, thick);
	SPECULAR = mix(0.5, 0.2, thick) * (1.0 - 0.9 * stands);
	ALBEDO *= (1.0 - 0.62 * stands) * (1.0 - under);
	SPECULAR *= 1.0 - under;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
