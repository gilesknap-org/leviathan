shader_type spatial;
// The sky: canvas on a frame, painted by staff in panels of 6 x 4 m. `dusk` 0 is noon, 1 the sunset it sticks at, `night` for after the parade.
// Where the paint has gone it is cut away and the rock shows. The long crack is one exact curve with even teeth; it has been filled four times.
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dusk = 0.0;
uniform float night = 0.0;
uniform vec3 sun_at = vec3(0.0, 30.0, 0.0);
uniform float bright = 1.0;
varying vec3 wpos;
const float ROUND = 301.593;                              // metres of wall in one turn
const vec2 PANEL = vec2(6.03186, 4.0);

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Colours as they are mixed in the pot
vec3 pot(float r, float g, float b) { return pow(vec3(r, g, b), vec3(2.2)); }

// The noise laid along the wall, a whole number of times round so that there is no seam in the south
vec3 lay(vec2 wall, vec4 slope, vec2 scale, vec2 shift) {
	scale.x = max(round(scale.x * ROUND), 1.0) / ROUND;
	return textureGrad(noise, wall * scale + shift, slope.xy * scale, slope.zw * scale).rgb;
}

// The same with everything smaller than `width` metres rubbed out, for shapes with a clean outline
vec4 rub(vec4 slope, float width) {
	return vec4(max(length(slope.xz), width), 0.0, 0.0, max(length(slope.yw), width));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }

void fragment() {
	vec3 d = normalize(wpos - vec3(0.0, 0.0, 6.0));
	float around = atan(d.x, -d.z);                         // 0 north, + east
	float high = clamp(wpos.y / 33.0, 0.0, 1.0);
	vec2 wall = vec2(around * 48.0, wpos.y);
	vec4 slope = vec4(dFdx(wall), dFdy(wall));
	slope.x -= ROUND * round(slope.x / ROUND);
	slope.z -= ROUND * round(slope.z / ROUND);
	vec2 q = vec2(wall.x + ROUND, wall.y) / PANEL;
	vec2 cell = vec2(mod(floor(q.x), 50.0), floor(q.y));
	vec2 fq = fract(q);
	vec2 w = vec2(length(slope.xz), length(slope.yw)) / PANEL;
	float odd = hash(cell);

	// Every panel was a day's work: a shade off its neighbours, with the brush going one way
	float brush = lay(wall, slope, vec2(0.03, 0.22), vec2(odd)).r - 0.5;
	float h = clamp(high + brush * 0.06 + (odd - 0.5) * 0.05, 0.0, 1.0);
	float west = smoothstep(-0.35, 0.95, -d.x);
	vec3 noon = mix(pot(0.80, 0.90, 0.88), pot(0.52, 0.77, 0.87), smoothstep(0.0, 0.32, h));
	noon = mix(noon, pot(0.24, 0.53, 0.76), smoothstep(0.2, 0.9, h));
	vec3 low = mix(pot(0.92, 0.66, 0.58), pot(1.0, 0.80, 0.48), west);
	vec3 mid = mix(pot(0.68, 0.48, 0.62), pot(0.95, 0.52, 0.42), west);
	vec3 even = mix(low, mid, smoothstep(0.05, 0.38, h));
	even = mix(even, pot(0.27, 0.29, 0.50), smoothstep(0.30, 0.85, h));
	vec3 c = mix(noon, even, dusk);

	// Clouds from one stencil and a wide brush: flat underneath, soft on top, never quite white
	vec4 broad = rub(slope, 1.1);
	vec4 plain = rub(slope, 0.35);
	float shape = lay(wall, broad, vec2(0.0133, 0.034), vec2(0.0)).r * 0.66 + lay(wall, plain, vec2(0.033, 0.075), vec2(0.31)).g * 0.28 + lay(wall, slope, vec2(0.11, 0.2), vec2(0.7)).b * 0.06;
	float above = lay(wall + vec2(0.0, 1.6), broad, vec2(0.0133, 0.034), vec2(0.0)).r * 0.66 + lay(wall + vec2(0.0, 1.6), plain, vec2(0.033, 0.075), vec2(0.31)).g * 0.28 + 0.03;
	// Above the last row of panels the wall closes in on itself: plain blue up there
	float crown = 1.0 - smoothstep(0.80, 0.93, high);
	float band = smoothstep(0.05, 0.2, high) * (1.0 - smoothstep(0.55, 0.88, high));
	float body = smoothstep(0.535, 0.60, shape - 0.05 * (1.0 - band)) * band;
	float lit = smoothstep(-0.04, 0.10, shape - above);
	vec3 puff = mix(mix(pot(0.70, 0.78, 0.80), pot(0.92, 0.90, 0.84), lit), mix(pot(0.62, 0.42, 0.50), pot(1.0, 0.75, 0.55), lit * (0.35 + 0.65 * west)), dusk);
	c = mix(c, puff, body * 0.85);

	// The painted sea along the south, where the lake stops being real
	float sea = smoothstep(0.35, 0.6, d.z) * (1.0 - smoothstep(4.35, 4.5, wpos.y));
	float crest = smoothstep(0.35, 0.65, abs(fract(wpos.y * 0.9 + sin(around * 60.0) * 0.1) - 0.5) * 2.0);
	vec3 waves = mix(mix(pot(0.24, 0.50, 0.60), pot(0.42, 0.66, 0.68), crest * (1.0 - smoothstep(0.2, 0.6, w.y * 3.6))), pot(0.62, 0.42, 0.48), dusk * 0.7);
	c = mix(c, waves, sea);

	// Damp comes through from the rock: brown rings, and runs below the joints
	vec3 stain = lay(wall, slope, vec2(0.02, 0.026), vec2(0.13));
	float ring = smoothstep(0.60, 0.68, stain.b) * (1.0 - 0.6 * smoothstep(0.68, 0.76, stain.b));
	float run = smoothstep(0.52, 0.8, lay(wall, slope, vec2(0.24, 0.012), vec2(0.5)).g) * (1.0 - 0.7 * fq.y);
	c *= mix(vec3(1.0), vec3(0.80, 0.70, 0.55), clamp(ring * 0.65 + run * 0.32, 0.0, 1.0) * crown);
	c *= 0.93 + 0.14 * odd;
	c = mix(c, c * vec3(0.12, 0.14, 0.30) + pot(0.05, 0.05, 0.11), night);
	vec2 plan = (high > 0.62 ? wpos.xz : wall) * 0.45;
	vec2 star = fract(plan) - 0.5 - (vec2(hash(floor(plan)), hash(floor(plan) + 7.0)) - 0.5) * 0.7;
	float stars = step(0.86, hash(floor(plan) + 3.0)) * (1.0 - smoothstep(0.025, 0.045, length(star))) * night * step(0.3, high);

	// Panel joints: a dark gap with a pale lip, held to the width of a pixel far away and thinned instead
	vec2 near = min(fq, 1.0 - fq) * PANEL;
	vec2 pixel = w * PANEL;
	vec2 seam = (1.0 - smoothstep(vec2(0.035), vec2(0.035) + pixel * 1.5, near)) * min(vec2(1.0), 0.09 / max(pixel, 0.001));
	c *= 1.0 - 0.5 * max(seam.x, seam.y);
	vec2 lip = (1.0 - smoothstep(vec2(0.0), vec2(0.35), near)) * (1.0 - seam);
	c *= 1.0 - 0.10 * max(lip.x, lip.y);

	// The crack: across the north sky, rising at one steady rate, with teeth at one steady interval
	float turn = around + 0.05;
	float path = 1.2 + 27.0 * smoothstep(-1.15, 0.75, turn);
	float off = wpos.y - path - abs(fract(turn * 14.0) - 0.5) * 0.9;
	float here = step(-1.12, turn) * step(turn, 0.8);
	float fills = 0.0;
	float soft = max(pixel.y, 0.06);
	for (int i = 1; i <= 4; i++) {
		fills = max(fills, (1.0 - smoothstep(0.17, 0.17 + soft, abs(off + float(i) * 0.62))) * (0.55 + 0.12 * float(i)));
	}
	c = mix(c, mix(pot(0.83, 0.80, 0.70), pot(0.86, 0.62, 0.48), dusk) * mix(1.0, 0.2, night), fills * here * 0.8);
	float gap = (1.0 - smoothstep(0.05, 0.13, abs(off))) * here;

	// Fallen away in a few big patches that stop at a joint as often as not; round them the paint curls and the canvas shows
	float bite = lay(wall, rub(slope, 1.6), vec2(0.0099, 0.018), vec2(0.62)).g * 0.93 + lay(wall, slope, vec2(0.10, 0.14), vec2(0.2)).r * 0.07;
	float hungry = 0.690 - 0.035 * (1.0 - smoothstep(0.0, 0.3, high)) + 1.0 - crown + 0.05 * (odd - 0.5) - 0.05 * here * (1.0 - smoothstep(0.3, 3.0, abs(off - 0.4)));
	hungry += 1.0 * step(odd, 0.35) * step(0.02, min(near.x, near.y));  // some panels hold to the last nail
	// and here and there a whole panel has dropped off its nails
	if (hash(cell + 5.0) > 0.972 && cell.y > 0.5 && cell.y < 6.5) {
		bite = max(bite, hungry + (min(near.x, near.y) - 0.10 + brush * 0.35) * 0.16);
	}
	bool gone = bite > hungry || gap > 0.5;
	if (gone && !FRONT_FACING) discard;
	float away = hungry - bite;
	float canvas = 1.0 - smoothstep(0.018, 0.034, away);
	c = mix(c, pot(0.66, 0.58, 0.45) * mix(vec3(1.0), vec3(0.95, 0.62, 0.48), dusk) * mix(1.0, 0.16, night), canvas * 0.9);
	c *= mix(0.22, 1.0, smoothstep(0.0, 0.010 + 0.02 * pixel.y, away));   // and the edge is in its own shadow, so it does not sparkle

	vec3 to_sun = normalize(sun_at - CAMERA_POSITION_WORLD);
	float glare = max(dot(to_sun, normalize(wpos - CAMERA_POSITION_WORLD)), 0.0);
	float halo = pow(glare, 60.0) * 0.5 + pow(glare, 9.0) * 0.10;
	if (!FRONT_FACING) {
		// Seen from behind: bare canvas on battens
		ALBEDO = pot(0.62, 0.53, 0.42) * (0.8 + 0.4 * brush) * (1.0 - 0.6 * max(seam.x, seam.y));
		EMISSION = vec3(0.0);
	} else {
		ALBEDO = c * 0.12;
		EMISSION = (c * 1.2 + stars * 0.9 + halo * mix(pot(1.0, 0.93, 0.76), pot(1.0, 0.66, 0.36), dusk) * (1.0 - night * 0.7)) * bright;
	}
	if (gone) {
		// The rock is a few metres behind and gets no light but what comes through the hole
		vec3 look = normalize(wpos - CAMERA_POSITION_WORLD);
		vec2 back = wall + vec2(dot(look, vec3(cos(around), 0.0, sin(around))), look.y) * 2.5;
		vec3 stone = lay(back, slope, vec2(0.12, 0.12), vec2(0.3)) * 0.6 + lay(back, slope, vec2(0.5, 0.5), vec2(0.1)) * 0.4;
		ALBEDO = vec3(0.0);
		EMISSION = mix(pot(0.09, 0.09, 0.10), pot(0.25, 0.23, 0.21), smoothstep(0.35, 0.8, stone.r)) * mix(vec3(1.0), vec3(1.0, 0.6, 0.5), dusk) * (1.0 - 0.8 * night) * (0.25 + 0.75 * smoothstep(0.0, 0.07, bite - hungry));
	}
	ROUGHNESS = 0.95;
}
