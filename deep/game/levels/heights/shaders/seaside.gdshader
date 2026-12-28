shader_type spatial;
// Bright enamel, cloth, turf and sand in flat colour with patterns laid in world space. Vertex colour: R edge wear, G grime (tools/world/solids.py).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform int pattern = 0;
uniform int axis = 0;
uniform float scale = 1.0;
uniform float roughness = 0.42;
uniform float metallic = 0.0;
uniform float fade = 1.0;
// 1 on what moves: its dirt goes with it instead of sliding over it (HeightsParts.part).
instance uniform float loose : instance_index(2) = 0.0;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = loose > 0.5 ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = loose > 0.5 ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 flat_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	return a.y > 0.6 ? p.xz : (a.x > a.z ? p.zy : p.xy);
}

float line(float x, float width) {
	float w = fwidth(x);
	float d = abs(fract(x - 0.5) - 0.5);
	return 1.0 - smoothstep(width, width + w, d);
}

void fragment() {
	vec2 uv = flat_uv(wpos, wnrm);
	vec3 big = texture(noise, uv * 0.045).rgb;
	vec3 fine = texture(noise, uv * 0.6).rgb;
	vec3 c = tint;
	float rough = roughness;
	float groove = 0.0;
	if (pattern == 1) {
		vec2 q = uv * scale;
		vec2 w = max(fwidth(q), 1e-4);
		// Filtered checks: they settle to the average far away instead of crawling
		vec2 i = 2.0 * (abs(fract((q - 0.5 * w) * 0.5) - 0.5) - abs(fract((q + 0.5 * w) * 0.5) - 0.5)) / w;
		c = mix(tint, second, clamp(0.5 - 0.5 * i.x * i.y, 0.0, 1.0));
		float close = 1.0 - smoothstep(0.1, 0.5, max(w.x, w.y));
		groove = max(line(q.x, 0.012), line(q.y, 0.012)) * close;
		// No two slabs have faded alike
		c *= 1.0 + 0.24 * (fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 43758.5) - 0.5) * close;
	} else if (pattern == 2) {
		float across = (axis == 0 ? uv.x : uv.y) * scale, along = (axis == 0 ? uv.y : uv.x);
		float board = floor(across);
		float shade = fract(sin(board * 91.7) * 43758.5);
		float grain = texture(noise, vec2(across * 0.6, along * 0.05 + shade)).r;
		c = mix(tint, second, clamp(shade * 0.6 + grain * 0.7 - 0.15, 0.0, 1.0));
		groove = line(across, 0.035) * (1.0 - smoothstep(0.2, 0.8, fwidth(across)));
	} else if (pattern == 3) {
		c = mix(tint, second, smoothstep(0.35, 0.7, big.r * 0.6 + fine.r * 0.5));
		c *= 0.86 + 0.28 * texture(noise, uv * 2.3).r;
		// Mown stripes, as at a cricket ground, and nobody has watered it since August
		c *= 1.0 + 0.06 * smoothstep(-0.3, 0.3, sin(wpos.x * 1.57));
		c = mix(c, vec3(0.36, 0.29, 0.14), 0.6 * smoothstep(0.5, 0.75, big.b * 0.75 + fine.g * 0.25));
	} else if (pattern == 4) {
		c = mix(tint, second, smoothstep(0.3, 0.75, big.g * 0.6 + fine.g * 0.45));
		c *= 0.93 + 0.14 * texture(noise, uv * 3.1).b;
	} else if (pattern == 5) {
		vec2 q = uv * scale; vec2 cell = floor(q); vec2 f = fract(q) - 0.5;
		float h = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
		float shape = h < 0.4 ? length(f) - 0.26 : (h < 0.7 ? abs(f.x) + abs(f.y) - 0.3 : abs(length(f) - 0.27) - 0.05);
		vec3 dot_color = mix(second, h < 0.55 ? vec3(0.02, 0.55, 0.95) : vec3(1.0, 0.65, 0.03), step(0.3, h));
		c = mix(dot_color, tint, smoothstep(-0.02, 0.02 + fwidth(q.x), shape));
	} else if (pattern == 6) {
		c = mix(tint, second, texture(noise, uv * 4.0).r);
	} else if (pattern == 7) {
		vec2 q = uv * vec2(scale, scale * 2.4); q.x += 0.5 * mod(floor(q.y), 2.0);
		float h = fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 43758.5);
		c = mix(tint * (0.86 + 0.24 * h), second, max(line(q.x, 0.04), line(q.y, 0.07)));
	}
	vec3 wide = texture(noise, uv * 0.017 + 0.4).rgb;
	float upright = 1.0 - smoothstep(0.3, 0.7, abs(wnrm.y));
	float level = smoothstep(0.7, 0.95, wnrm.y);
	// Two summers of artificial sun: the colour goes chalky in patches as wide as a wall
	c *= 0.88 + 0.24 * wide.g;
	float chalk = fade * smoothstep(0.42, 0.8, big.b * 0.6 + wide.r * 0.4);
	c = mix(c, vec3(1.0, 0.95, 0.86) * (dot(c, vec3(0.3, 0.55, 0.15)) * 0.7 + 0.12), chalk * 0.42);
	// The sky drips: runs down everything upright, dirt on everything flat
	float run = texture(noise, vec2(uv.x * 0.8, uv.y * 0.05)).g * 0.7 + fine.r * 0.3;
	c *= mix(vec3(1.0), vec3(0.62, 0.55, 0.45), fade * upright * smoothstep(0.5, 0.8, run) * 0.6);
	c = mix(c, vec3(0.34, 0.28, 0.20), fade * level * smoothstep(0.45, 0.85, big.g * 0.6 + fine.b * 0.4) * 0.38);
	// Salt creeping up from the ground: promenade at 0, and 3.4 on the shop roofs, the Crescent and by the station
	bool roofs = wpos.y > 3.3 && wpos.x < 12.95 && wpos.z < (wpos.x > -27.0 ? -6.7 : -14.2);
	float foot = roofs ? wpos.y - 3.4 : max(wpos.y, 0.0);
	float damp = foot + (big.r - 0.5) * 0.9 + (fine.g - 0.5) * 0.35;
	float still = fade * upright * (1.0 - loose);
	c = mix(c, vec3(0.42, 0.40, 0.35), still * (1.0 - smoothstep(0.1, 0.85, damp)) * 0.4);
	c *= mix(vec3(1.0), vec3(0.50, 0.44, 0.36), still * (1.0 - smoothstep(0.0, 0.22, foot + (fine.r - 0.5) * 0.2)) * 0.8);
	if (pattern == 0 && metallic < 0.1 && roughness < 0.6) {
		// Enamel comes off in chips, with rust round them
		float chip = (texture(noise, uv * 1.15).r * 0.65 + texture(noise, uv * 3.1).g * 0.35) * fade;
		c = mix(c, vec3(0.17, 0.085, 0.045), smoothstep(0.755, 0.775, chip) * 0.8);
		c = mix(c, vec3(0.30, 0.27, 0.23), smoothstep(0.78, 0.80, chip));
		rough += 0.35 * smoothstep(0.755, 0.775, chip);
	}
	c = mix(c, vec3(0.36, 0.31, 0.25), COLOR.r * smoothstep(0.42, 0.72, fine.b) * 0.75);
	c *= 1.0 - 0.55 * groove;
	c *= mix(vec3(1.0), vec3(0.50, 0.41, 0.32), clamp(COLOR.g * (0.6 + fine.g * 0.8), 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = clamp(rough + 0.12 + (fine.r - 0.4) * 0.22 + chalk * 0.2 + groove * 0.3, 0.04, 1.0);
	METALLIC = metallic;
	SPECULAR = 0.4;
}
