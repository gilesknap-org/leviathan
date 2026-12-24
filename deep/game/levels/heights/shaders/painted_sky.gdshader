shader_type spatial;
// The sky: canvas and plaster on a frame, painted by staff. `dusk` 0 is noon, 1 the sunset it sticks at, `night` for after the parade.
// Where the paint has gone it is cut away and the rock shows. The long crack is one exact curve with even teeth; it has been filled four times.
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float dusk = 0.0;
uniform float night = 0.0;
uniform vec3 sun_at = vec3(0.0, 30.0, 0.0);
uniform float bright = 1.0;
uniform vec2 radii = vec2(64.0, 44.0);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float cloud(vec2 q) {
	float a = texture(noise, q * vec2(0.055, 0.12)).r, b = texture(noise, q * vec2(0.13, 0.26) + 0.31).g, c = texture(noise, q * 0.55 + 0.7).b;
	return a * 0.6 + b * 0.3 + c * 0.16;
}

void fragment() {
	vec3 d = normalize(wpos - vec3(0.0, 0.0, 6.0));
	float around = atan(d.x, -d.z);                         // 0 north, + east
	float high = clamp(wpos.y / 33.0, 0.0, 1.0);
	vec2 wall = vec2(around * 48.0, wpos.y);
	float brush = texture(noise, wall * vec2(0.05, 0.4)).r - 0.5;
	float h = clamp(high + brush * 0.08, 0.0, 1.0);
	vec3 noon = mix(vec3(0.62, 0.90, 1.0), vec3(0.09, 0.46, 0.95), smoothstep(0.0, 0.85, h));
	float west = smoothstep(-0.35, 0.95, -d.x);
	vec3 low = mix(vec3(1.0, 0.42, 0.42), vec3(1.0, 0.58, 0.10), west), mid = mix(vec3(0.74, 0.30, 0.66), vec3(1.0, 0.30, 0.33), west);
	vec3 top = vec3(0.16, 0.12, 0.44);
	vec3 even = mix(mix(low, mid, smoothstep(0.03, 0.32, h)), top, smoothstep(0.28, 0.95, h));
	vec3 c = mix(noon, even, dusk);
	// Clouds painted with a wide brush: flat undersides, a second tone below
	float k = cloud(wall * 0.55);
	float edge = smoothstep(0.03, 0.12, high) * (1.0 - smoothstep(0.55, 0.9, high));
	float body = smoothstep(0.52, 0.55, k * mix(0.8, 1.0, edge)) * edge;
	float under = smoothstep(0.56, 0.62, cloud(wall * 0.55 + vec2(0.0, 0.7)));
	vec3 puff = mix(mix(vec3(0.72, 0.84, 0.97), vec3(1.0), under), mix(vec3(0.78, 0.25, 0.45), vec3(1.0, 0.72, 0.45), under), dusk);
	c = mix(c, puff, body);
	// The painted sea along the south, where the lake stops being real
	float sea = smoothstep(0.35, 0.6, d.z) * (1.0 - smoothstep(4.4, 4.5, wpos.y));
	vec3 waves = mix(mix(vec3(0.02, 0.42, 0.72), vec3(0.10, 0.62, 0.80), step(0.5, fract(wpos.y * 1.3 + sin(around * 60.0) * 0.12))), vec3(0.55, 0.22, 0.42), dusk * 0.75);
	c = mix(c, waves, sea);
	c = mix(c, c * vec3(0.16, 0.18, 0.42), night);
	float stars = step(0.993, texture(noise, wall * 0.9).b) * night * step(0.3, high);
	// Panel joints
	vec2 q = vec2(around * 48.0 / 6.0, wpos.y / 4.0); vec2 fq = abs(fract(q) - 0.5); vec2 w = fwidth(q);
	float joint = max(smoothstep(0.5 - 0.012 - w.x, 0.5, fq.x), smoothstep(0.5 - 0.015 - w.y, 0.5, fq.y));
	c *= 1.0 - 0.28 * joint;
	// The crack: across the north sky, rising at one steady rate, with teeth at one steady interval
	float run = around + 0.05;
	float path = 1.2 + 27.0 * smoothstep(-1.15, 0.75, run) ;
	float tooth = abs(fract(run * 14.0) - 0.5) * 0.9;
	float off = wpos.y - path - tooth;
	float here = step(-1.12, run) * step(run, 0.8);
	float fills = 0.0;
	for (int i = 1; i <= 4; i++) {
		fills = max(fills, 1.0 - smoothstep(0.18, 0.24, abs(off + float(i) * 0.62 + (texture(noise, wall * 0.3 + float(i)).r - 0.5) * 0.12)));
	}
	vec3 filler = mix(vec3(0.93, 0.90, 0.80), vec3(0.95, 0.62, 0.45), dusk);
	c = mix(c, filler, fills * here);
	float gap = (1.0 - smoothstep(0.05, 0.10, abs(off))) * here;
	// Peeling: most at the foot, and either side of the crack
	float peel = texture(noise, wall * 0.11 + 0.2).g * 0.62 + texture(noise, wall * 0.42).r * 0.38;
	float hungry = 0.735 - 0.10 * (1.0 - smoothstep(0.0, 0.22, high)) - 0.12 * here * (1.0 - smoothstep(0.3, 2.2, abs(off - 0.4)));
	if (peel > hungry || gap > 0.5) discard;
	float curl = smoothstep(hungry - 0.018, hungry, peel);
	c = mix(c, vec3(0.93, 0.88, 0.76), curl * 0.85);
	float halo = pow(max(dot(normalize(sun_at - CAMERA_POSITION_WORLD), normalize(wpos - CAMERA_POSITION_WORLD)), 0.0), 40.0);
	if (!FRONT_FACING) {
		// Seen from behind: bare canvas on battens
		ALBEDO = vec3(0.42, 0.33, 0.22) * (0.8 + 0.4 * brush) * (1.0 - 0.6 * joint);
		EMISSION = vec3(0.0);
	} else {
		ALBEDO = c * 0.45;
		EMISSION = (c * c * 0.75 + stars + halo * mix(vec3(0.7, 0.65, 0.4), vec3(1.0, 0.45, 0.12), dusk) * 0.8) * bright;
	}
	ROUGHNESS = 0.95;
}
