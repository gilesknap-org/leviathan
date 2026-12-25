shader_type spatial;
// The wheelhouse panes in the rain: beads that swell and let go, runs that wander down, an arc the blade has just cleared,
// and now and then a whole sheet of sea. Where there is no water the glass is all but not there.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D foam_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float hold = 0.10;                  // how long a sheet blinds, seconds
uniform vec3 pivots[3];                     // of the wipers on the panes ahead, x, y and length of the blade's reach
uniform float reach = 0.541;                // half the arc, radians
uniform float pace = 4.65;                  // radians a second
uniform float drench = 0.0;                 // a sheet of water, 0 to 1
uniform float drench_at = -10.0;            // when it struck
uniform float outside = 0.0;               // 1: seen from outside, where the wet glass only shines; in between while the lens comes in at the door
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
// Whole numbers all the way, or neighbouring squares disagree about the corner they share
float lattice(ivec2 i) {
	uvec2 q = uvec2(i) * uvec2(1597334673u, 3812015801u); uint n = (q.x ^ q.y) * 1597334673u;
	return float((n ^ (n >> 15u)) & 65535u) / 65535.0;
}
float soft(vec2 p) {
	vec2 c = floor(p), f = p - c; ivec2 i = ivec2(c); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(lattice(i), lattice(i + ivec2(1, 0)), f.x), mix(lattice(i + ivec2(0, 1)), lattice(i + ivec2(1, 1)), f.x), f.y);
}
// How thick water stands on the pane while it pours down, about 0 to 1, smooth enough to see through
float pour(vec2 p, float lean) {
	p.x += p.y * lean;
	float wide = soft(p * vec2(4.3, 1.5) + vec2(0.0, clock * 1.3));
	p.x += (wide - 0.5) * 0.16;
	return wide * 0.34 + soft(p * vec2(11.0, 2.4) + vec2(3.0, clock * 2.7)) * 0.36 + soft(p * vec2(26.0, 5.5) + vec2(7.0, clock * 5.0)) * 0.21
		+ soft(p * vec2(57.0, 15.0) + vec2(1.0, clock * 9.0)) * 0.09;
}
void fragment() {
	vec3 from_out = vec3(0.0); float out_a = 0.0;
	if (outside > 0.0) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), look = normalize(world - CAMERA_POSITION_WORLD); if (dot(n, look) > 0.0) n = -n;
		vec2 q = abs(out_of.x) > 0.5 ? vec2(at.z + at.y * 1.3, at.y) : at.xy;       // the wind drags it aft along her sides
		float down = texture(noise, vec2(q.x * 2.6, q.y * 0.22 + clock * 0.16)).x * 0.6 + texture(noise, vec2(q.x * 6.1, q.y * 0.5 + clock * 0.33)).y * 0.4;
		vec3 b = beads(q, 0.016, 0.5, 3.0); float streams = smoothstep(0.52, 0.66, down);
		n = normalize(n + vec3((down - 0.5) * 0.5, b.y * b.z * 0.5, (down - 0.5) * 0.5));
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, -look), 0.0, 1.0), 5.0);
		vec3 shine = sky_glow(reflect(look, n)) * f + sky_glow(vec3(0.0, 1.0, 0.0)) * (streams * 0.55 + b.z * step(0.4, -b.y) * 1.6) + BOLT * flash * f * 0.2;
		// Breath on the inside takes a little of the lamps
		shine += vec3(1.0, 0.60, 0.28) * 0.010 * (0.5 + down) * step(at.z, -0.3);
		out_a = clamp(f * 0.9 + streams * 0.22 + b.z * 0.25 + 0.07, 0.0, 0.85);
		from_out = shine / max(out_a, 0.05);
		ALPHA = out_a;
		ALBEDO = from_out;
	}
	if (outside < 1.0) {
	bool ahead = abs(out_of.z) > 0.5 && at.z < -2.0;
	vec2 p = ahead ? at.xy : (abs(out_of.x) > 0.5 ? vec2(at.z * sign(at.x), at.y) : at.xy);
	float since = 1.6, film = 0.0;
	if (ahead) {
		for (int i = 0; i < 3; i++) {
			vec2 q = p - pivots[i].xy; float l = length(q), a = atan(q.x, q.y);
			// Where the blade turns it leaves a wet lip, and water hangs from it and runs
			float frayed = (texture(noise, p * vec2(1.6, 0.9) + vec2(0.0, clock * 0.02)).x - 0.5) * 0.06 + 0.02 * sin(p.y * 47.0 + p.x * 13.0) * step(a, 0.0);
			float rimmed = max(smoothstep(reach - 0.07, reach, abs(a) + frayed), smoothstep(pivots[i].z - 0.035, pivots[i].z, l + frayed * 0.3));
			if (l > pivots[i].z + 0.02 || l < 0.05 || rimmed >= 1.0 || abs(q.x) > 0.44) continue;
			// The blade is at -reach * cos(pace * clock): how long ago was it here?
			a = clamp(a, -reach, reach); float c = acos(clamp(-a / reach, -1.0, 1.0)), w = clock * pace;
			since = min(mod(w - c, TAU), mod(w + c, TAU)) / pace;
			since = mix(since, 1.6, rimmed * rimmed);
			film = smoothstep(0.16, 0.0, since) * (0.25 + 0.75 * step(0.55, fract(l * 41.0)));
		}
	}
	float dry = smoothstep(0.02, 1.45, since);         // 0 just wiped
	float side = ahead ? 0.0 : 1.0;
	float hit = clock - drench_at;
	float sheet = drench * smoothstep(0.0, 0.05, hit);
	float fan = 1.0 - smoothstep(1.35, 1.6, since);      // where the blade goes
	float wet = mix(0.10 + 0.55 * dry, 0.75, step(1.55, since) * 0.7) * mix(1.0, 0.06 + 0.60 * dry * dry, fan) + sheet * 0.3;
	float lean = ahead ? (at.x - 0.0) * 0.10 : -0.55;   // the wind carries it aft along the sides

	vec3 w = beads(p, 0.010, wet * 0.48, 1.0) * vec3(1.0, 1.0, 0.8);
	vec3 b2 = beads(p + 0.31, 0.023, wet * 0.40 * smoothstep(0.15, 0.7, dry), 5.0);
	vec3 b3 = beads(p * vec2(1.0, 0.85) + 0.77, 0.045, wet * 0.34 * smoothstep(0.55, 0.95, dry), 11.0);
	if (b2.z > w.z) w = b2; if (b3.z > w.z) w = b3;
	vec3 r1 = runs(p, 0.055, wet * 0.60 * smoothstep(0.35, 0.85, dry), 2.0, lean);
	vec3 r2 = runs(p + 0.4, 0.034, wet * 0.45 * smoothstep(0.35, 0.85, dry), 8.0, lean);
	if (r1.z > w.z) w = r1; if (r2.z > w.z) w = r2;

	// Rivers of it straight after a sea has come over: thick glassy water sliding down, breaking into runs as it thins
	float left_on = sheet * exp(-max(hit - 0.35, 0.0) * 1.15);
	// For a moment there is nothing to be seen through it at all. The side panes only take what runs off
	float full = sheet * mix(1.0, hold > 0.3 ? 1.0 : 0.45, side) * smoothstep(0.0, 0.05, hit) * exp(-max(hit - hold, 0.0) * 5.0);
	float river_on = 0.0, blind = 0.0, h = 0.0, froth = 0.0; vec2 grain = vec2(0.0);
	if (left_on > 0.02) {
		float e = 0.004;
		h = pour(p, lean); grain = vec2(pour(p + vec2(e, 0.0), lean) - h, pour(p + vec2(0.0, e), lean) - h) / e;
		river_on = smoothstep(0.80 - left_on * 0.75, 1.02 - left_on * 0.60, h) * smoothstep(0.02, 0.2, left_on) * smoothstep(0.1, 0.8, dry);
		blind = smoothstep(0.75 - full * 0.95, 1.05 - full * 0.75, h) * smoothstep(0.0, 0.1, full);
		// The one that hides the way leaves no gap
		blind = max(blind, step(0.3, hold) * smoothstep(0.35, 0.75, full)) * mix(1.0, 0.15 + 0.85 * dry, smoothstep(hold, hold + 0.2, hit));
		// Air beaten into it, drawn out by the fall
		vec2 fr = vec2(p.x * 1.5 + p.y * lean - grain.x * 0.010, p.y * 0.8 + clock * 1.7 - grain.y * 0.012);
		float lace = textureLod(foam_map, fr, 1.5).r * 0.6 + textureLod(foam_map, fr * 0.43 + 0.3, 1.0).r * 0.5;
		froth = smoothstep(0.62, 1.15, h * 0.75 + lace * 0.62);
	}
	vec2 slope = w.xy * w.z * 0.8 + clamp(grain * 0.35, vec2(-2.4), vec2(2.4)) * max(river_on, full);

	// Through a drop the world stands on its head: its top shows what is low, its foot the sky
	vec2 uv = SCREEN_UV + vec2(slope.x, slope.y) * vec2(-0.009, 0.013);
	uv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 through = textureLod(screen, uv, mix(1.6, 3.2, max(river_on, full))).rgb;
	float rim = smoothstep(0.45, 1.0, length(w.xy)) * w.z;
	vec3 around = sky_glow(normalize(vec3(0.0, 0.35, -1.0)));
	// The panes' frame is dark and must not fill the drops beside it
	// and against the sky no drop is black: its middle is clear, its upper edge a little dimmer, its lower edge a fine bright line
	vec3 plain = textureLod(screen, SCREEN_UV, 1.0).rgb;
	through = mix(through, max(through, max(plain * 0.94, around * (0.30 + 1.1 * left_on))), w.z);     // thrown water is not in the picture of the screen
	through *= 1.0 - 0.20 * rim * smoothstep(0.1, 0.8, w.y);
	through += (around * 0.9 + plain * 0.5 + cabin * 0.6) * smoothstep(0.62, 0.95, length(w.xy)) * w.z * smoothstep(0.25, 0.9, -w.y);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0)) * 1.6 + sky_glow(vec3(0.0, 0.1, -1.0)) + vec3(1.0, 0.85, 0.62) * 0.010 + LANTERN * in_beam(world) * 0.12;
	// The sheet itself: dark and green where it is thick, bright where it turns towards the sky, white where it carries air
	float glint = smoothstep(0.5, 5.0, -grain.y + abs(grain.x) * 0.25);
	vec3 sea = above * (vec3(0.13, 0.24, 0.24) * (0.45 + 0.9 * h) + vec3(0.30, 0.38, 0.40) * glint * 0.6 + vec3(0.62, 0.74, 0.74) * froth * 0.75);
	vec3 col = mix(through, sea, blind * (hold > 0.3 ? 0.99 : 0.93));
	float a = max(max(w.z * mix(1.0, 0.35, smoothstep(0.05, 0.4, left_on)), film * 0.25), max(max(river_on, full * 0.9) * 0.92, blind));
	// Bare glass still catches a little of the room
	float f = pow(max(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0), 4.0);
	vec3 haze = above * 0.10 + cabin * f;
	float in_a = clamp(a + 0.05, 0.0, 1.0);
	ALPHA = mix(in_a, out_a, outside);
	ALBEDO = mix(mix(haze, col, a / max(a + 0.05, 0.001)) * in_a, from_out * out_a, outside) / max(ALPHA, 0.001);
	}
}
