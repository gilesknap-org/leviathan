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
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
		groove = max(line(q.x, 0.012), line(q.y, 0.012)) * (1.0 - smoothstep(0.1, 0.5, max(w.x, w.y)));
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
		// Mown stripes, as at a cricket ground
		c *= 1.0 + 0.10 * sign(sin(wpos.x * 1.57)) ;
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
	// Two summers of artificial sun: chalky patches, never dull
	c = mix(c, min(c * 1.35 + 0.03, vec3(1.0)), fade * smoothstep(0.52, 0.85, big.b) * 0.55);
	c = mix(c, mix(c, vec3(0.93, 0.88, 0.78), 0.6), COLOR.r * smoothstep(0.5, 0.75, fine.b) * 0.7);
	c *= 1.0 - 0.5 * groove;
	c *= mix(vec3(1.0), vec3(0.62, 0.52, 0.42), clamp(COLOR.g * (0.6 + fine.g * 0.8), 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = clamp(rough + (fine.r - 0.5) * 0.18 + groove * 0.3, 0.04, 1.0);
	METALLIC = metallic;
	SPECULAR = 0.45;
}
