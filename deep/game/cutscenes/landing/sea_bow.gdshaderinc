// The wave the Nellie pushes, for the sea itself and for the drops that fly off it. Wants `foam_map`.
uniform float way = 4.0;                    // the boat's speed
uniform vec2 boat_at = vec2(0.0);           // scene space
uniform vec2 track = vec2(0.0, -1.0);       // the way she goes over the ground, which is where her wake lies
uniform float plunge = 0.4;                 // how hard her bow is in it
// What the boat does to the water. s: metres astern of the stem, c: metres off her track
float ridge(float s) { return 2.75 * (1.0 - exp(-max(s + 0.2, 0.0) * 0.50)) + 0.34 * max(s - 2.5, 0.0); }
float wake_height(vec2 p) {
	vec2 r = p - boat_at; float s = 7.2 + dot(r, vec2(track.x, track.y)) * -1.0, c = abs(dot(r, vec2(-track.y, track.x)));
	if (s < -2.0 || s > 90.0 || c > 34.0) return 0.0;
	float go = smoothstep(0.4, 4.5, way), wide = 0.82 + 0.045 * max(s, 0.0), off = (c - ridge(s)) / wide;
	float hard = go * (0.46 + 0.80 * plunge);
	float h = hard * 0.95 * exp(-max(s, 0.0) * 0.085) * exp(-off * off) * smoothstep(-1.5, 2.2, s);
	float trough = off * 0.75 + 1.35;         // multiplied out: pow() of what is below zero is nothing at all on some cards
	h -= hard * 0.34 * exp(-max(s - 2.0, 0.0) * 0.10) * exp(-trough * trough) * smoothstep(0.0, 3.0, s);
	// a second, smaller ridge inside the first
	float off2 = (c - ridge(s - 4.5)) / (wide * 0.8);
	h += hard * 0.34 * exp(-max(s - 4.5, 0.0) * 0.07) * exp(-off2 * off2) * smoothstep(4.5, 7.5, s);
	float aft = s - 14.4;
	float inside = smoothstep(ridge(s) + 0.5, ridge(s) * 0.4, c);
	h += go * 0.24 * cos(aft * 9.81 / max(way * way, 4.0) - 0.6) * exp(-max(aft, 0.0) * 0.030) * inside * smoothstep(-1.0, 1.0, aft);
	// No two metres of it stand equally high
	h *= 0.70 + 0.62 * textureLod(foam_map, p / 31.0 + 0.13, 4.0).b;
	return h * smoothstep(90.0, 55.0, s);
}
