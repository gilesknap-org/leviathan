shader_type spatial;
// The wheelhouse panes in the rain: beads that swell and let go, runs that wander down, an arc the blade has just cleared,
// and now and then a whole sheet of sea. Where there is no water the glass is all but not there.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable;
uniform vec3 pivots[3];                     // of the wipers on the panes ahead, x, y and length of the blade's reach
uniform float reach = 0.541;                // half the arc, radians
uniform float pace = 4.65;                  // radians a second
uniform float drench = 0.0;                 // a sheet of water, 0 to 1
uniform float drench_at = -10.0;            // when it struck
uniform vec3 cabin = vec3(0.020, 0.014, 0.008); // light from inside on the drops
varying vec3 at;
varying vec3 out_of;
varying vec3 world;
void vertex() { at = VERTEX; out_of = NORMAL; world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// Beads: slope in xy, cover in z. `wet` is how much of the glass they take. Each cell looks at its neighbours, so that drops
// lie anywhere and not in rows
vec3 beads(vec2 p, float cell, float wet, float seed) {
	vec2 q = p / cell, i0 = floor(q); vec3 best = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		vec2 i = i0 + vec2(float(k & 1), float(k >> 1)) - step(fract(q), vec2(0.5));
		vec2 h = hash2(i + seed), g = hash2(i * 1.7 + seed + 9.0);
		float life = fract(clock * (0.05 + 0.13 * g.x) + h.y);
		float r = (0.10 + 0.30 * g.y * g.y) * sqrt(min(life * 6.0, 1.0)) * smoothstep(1.0, 0.94, life) * step(hash2(i + seed + 4.0).x, wet);
		vec2 d = q - i - h; d.y *= d.y > 0.0 ? 0.80 : 1.05; d.x += 0.05 * sin(d.y * 14.0 + h.x * 20.0) * r;
		float m = smoothstep(r, r * 0.74, length(d)) * step(0.001, r);
		if (m > best.z) best = vec3(d / max(r, 0.001) * m, m);
	}
	return best;
}
// A run: a heavy drop that slides by fits and starts and leaves small ones behind it
vec3 runs(vec2 p, float wide, float wet, float seed, float lean) {
	p.x += p.y * lean;
	float col = floor(p.x / wide); vec2 h = hash2(vec2(col, seed));
	float t = clock * (0.22 + 0.22 * h.x) + h.y * 9.0;
	float turn = floor(t), k = t - turn; vec2 g = hash2(vec2(col + turn * 7.0, seed + 3.0));
	float down = k + 0.09 * sin(k * 22.0 + h.x * 9.0) * (1.0 - k);
	float head = 1.0 - down * 1.25;                    // 1 is the top of the pane, 0 the foot
	float y = (p.y - 2.59) / 0.92;
	float wander = (sin(p.y * 31.0 + g.x * 20.0) * 0.16 + sin(p.y * 73.0 + g.y * 9.0) * 0.07 + (g.x - 0.5) * 0.4);
	vec2 d = vec2(fract(p.x / wide) - 0.5 - wander, (y - head) * 0.92 / wide);
	float on = step(g.y, wet);
	float r = 0.17 + 0.07 * h.x;
	vec2 e = d; e.y *= e.y > 0.0 ? 0.55 : 1.0;
	float drop = smoothstep(r, r * 0.70, length(e));
	float trail = smoothstep(r * 0.62, r * 0.22, abs(d.x)) * step(0.0, d.y) * exp(-d.y * 0.16);
	vec3 o = vec3(e / r, 1.0) * drop;
	o = max(o.z, trail * 0.5) > drop ? vec3(d.x / r * 1.2, 0.0, trail * 0.55) : o;
	return o * on;
}
void fragment() {
	bool ahead = abs(out_of.z) > 0.5 && at.z < -2.0;
	vec2 p = ahead ? at.xy : (abs(out_of.x) > 0.5 ? vec2(at.z * sign(at.x), at.y) : at.xy);
	float since = 1.6, film = 0.0;
	if (ahead) {
		for (int i = 0; i < 3; i++) {
			vec2 q = p - pivots[i].xy; float l = length(q), a = atan(q.x, q.y);
			if (l > pivots[i].z || l < 0.05 || abs(a) > reach || abs(q.x) > 0.44) continue;
			// The blade is at -reach * cos(pace * clock): how long ago was it here?
			float c = acos(clamp(-a / reach, -1.0, 1.0)), w = clock * pace;
			since = min(mod(w - c, TAU), mod(w + c, TAU)) / pace;
			film = smoothstep(0.16, 0.0, since) * (0.25 + 0.75 * step(0.55, fract(l * 41.0)));
		}
	}
	float dry = smoothstep(0.02, 1.45, since);         // 0 just wiped
	float side = ahead ? 0.0 : 1.0;
	float hit = clock - drench_at;
	float sheet = drench * smoothstep(0.0, 0.05, hit);
	float wet = mix(0.10 + 0.55 * dry, 0.75, step(1.55, since) * 0.7) + sheet * 0.3;
	float lean = ahead ? (at.x - 0.0) * 0.10 : -0.55;   // the wind carries it aft along the sides

	vec3 w = beads(p, 0.010, wet * 0.62, 1.0) * vec3(1.0, 1.0, 0.8);
	vec3 b2 = beads(p + 0.31, 0.023, wet * 0.50 * smoothstep(0.15, 0.7, dry), 5.0);
	vec3 b3 = beads(p * vec2(1.0, 0.85) + 0.77, 0.045, wet * 0.34 * smoothstep(0.55, 0.95, dry), 11.0);
	if (b2.z > w.z) w = b2; if (b3.z > w.z) w = b3;
	vec3 r1 = runs(p, 0.055, wet * 0.60 * smoothstep(0.35, 0.85, dry), 2.0, lean);
	vec3 r2 = runs(p + 0.4, 0.034, wet * 0.45 * smoothstep(0.35, 0.85, dry), 8.0, lean);
	if (r1.z > w.z) w = r1; if (r2.z > w.z) w = r2;

	// Rivers of it straight after a sea has come over
	vec2 fp = vec2(p.x * 1.1 + p.y * lean, p.y * 0.20 + clock * 0.42), fq = vec2(p.x * 2.3 + 0.3, p.y * 0.42 + clock * 0.80);
	float flow = textureLod(foam_map, fp, 5.0).b, flow2 = textureLod(foam_map, fq, 4.5).b;
	vec2 grain = vec2(textureLod(foam_map, fp + vec2(0.03, 0.0), 5.0).b - flow + (textureLod(foam_map, fq + vec2(0.03, 0.0), 4.5).b - flow2) * 0.7,
		textureLod(foam_map, fp + vec2(0.0, 0.03), 5.0).b - flow);
	float blind = sheet * exp(-max(hit - 0.55, 0.0) * 3.4) * mix(1.0, 0.25 + 0.75 * dry, smoothstep(0.5, 0.9, hit));
	float river_on = smoothstep(0.03, 0.6, sheet * exp(-max(hit - 0.4, 0.0) * 1.0)) * mix(0.25, 1.0, dry);
	vec2 slope = w.xy * w.z * 0.8 + grain * 16.0 * river_on;

	// Through a drop the world stands on its head: its top shows what is low, its foot the sky
	vec2 uv = SCREEN_UV + vec2(slope.x, slope.y) * vec2(-0.009, 0.013);
	uv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 through = textureLod(screen, uv, mix(1.6, 3.2, max(river_on, blind))).rgb;
	float rim = smoothstep(0.45, 1.0, length(w.xy)) * w.z;
	vec3 around = sky_glow(normalize(vec3(0.0, 0.35, -1.0)));
	// The panes' frame is dark and must not fill the drops beside it
	through = max(through, around * 0.85 * w.z);
	through *= 1.0 - 0.42 * rim * smoothstep(0.2, -0.5, -w.y);
	through += (around * 1.3 + cabin * 0.6) * rim * smoothstep(0.1, 0.9, -w.y);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 1.6 + sky_glow(vec3(0.0, 0.1, -1.0)) + vec3(1.0, 0.85, 0.62) * 0.010 + LANTERN * in_beam(world) * 0.12;
	float froth = textureLod(foam_map, vec2(p.x * 0.8, p.y * 0.30 + clock * 0.75), 2.5).r * 0.55 + flow2 * 0.7;
	vec3 sea = above * vec3(0.62, 0.80, 0.79) * (0.25 + 1.0 * froth * froth * 1.6);
	vec3 col = mix(through, sea, blind * 0.93);
	float a = max(max(w.z, film * 0.25), max(river_on * 0.92, blind));
	// Bare glass still catches a little of the room
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	vec3 haze = above * 0.10 + cabin * f;
	ALPHA = clamp(a + 0.05, 0.0, 1.0);
	ALBEDO = mix(haze, col, a / max(a + 0.05, 0.001));
}
