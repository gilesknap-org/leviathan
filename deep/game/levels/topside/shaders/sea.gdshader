shader_type spatial;
// Open sea seen from a beach and from a cliff: swell, ripples, glitter, clear shallows, and foam that knows how deep it is.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#include "swell.gdshaderinc"
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.30, 0.66, 0.60);
uniform vec3 deep : source_color = vec3(0.012, 0.13, 0.20);
uniform vec3 foam_color : source_color = vec3(0.96, 0.92, 0.86);
varying vec3 wpos;
varying float lift;

float waves(vec2 p, float t) {
	return 0.34 * sin(p.x * 0.115 + p.y * 0.05 + t * 0.75) + 0.20 * sin(p.x * 0.19 - p.y * 0.13 + t * 1.05) + 0.11 * sin(p.x * 0.05 + p.y * 0.41 - t * 1.25);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = ground_uv(w.xz);
	float inside = step(abs(uv.x - 0.5), 0.499) * step(abs(uv.y - 0.5), 0.499);
	float depth = mix(12.0, w.y - ground_height(w.xz), inside);
	// Swell flattens as it feels the bottom, and does not reach the horizon
	lift = waves(w.xz, TIME) * smoothstep(-0.4, 7.0, depth) * smoothstep(900.0, 250.0, distance(w.xz, CAMERA_POSITION_WORLD.xz));
	VERTEX.y += lift;
	wpos = w + vec3(0.0, lift, 0.0);
}

void fragment() {
	float dist = length(VERTEX);
	vec2 p = wpos.xz;
	vec2 wind = vec2(-0.86, -0.5);
	float flat_far = smoothstep(420.0, 40.0, dist);
	vec2 s1 = texture(ripples, p * 0.11 + wind * TIME * 0.045).xy - 0.5;
	vec2 s2 = texture(ripples, p * 0.31 - wind.yx * TIME * 0.06).xy - 0.5;
	vec2 s3 = texture(ripples, p * 0.021 + wind * TIME * 0.010).xy - 0.5;
	// The same broad ripples again, turned and at another size, changing over by the hundred metres: from the cliffs one
	// picture laid side by side is plain to see
	vec2 q = vec2(p.x * 0.80 - p.y * 0.60, p.x * 0.60 + p.y * 0.80);
	vec2 s4 = texture(ripples, q * 0.0137 - wind * TIME * 0.007).xy - 0.5;
	s3 = mix(s3, vec2(s4.x * 0.80 + s4.y * 0.60, s4.y * 0.80 - s4.x * 0.60), smoothstep(0.40, 0.60, texture(noise, q * 0.0021).y)) * mix(0.55, 1.0, flat_far);
	vec2 slope = s1 * 0.34 * mix(0.35, 1.0, smoothstep(260.0, 50.0, dist)) + s2 * 0.24 * flat_far + s3 * 0.42;
	float e = 1.5;
	slope += vec2(waves(p + vec2(e, 0.0), TIME) - waves(p, TIME), waves(p + vec2(0.0, e), TIME) - waves(p, TIME)) / e * 1.4;
	slope *= mix(0.50, 1.0, flat_far);
	vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));

	vec2 uv = ground_uv(p);
	float inside = step(abs(uv.x - 0.5), 0.499) * step(abs(uv.y - 0.5), 0.499);
	float depth = mix(14.0, max(wpos.y - ground_height(p), 0.0), inside);
	vec3 body = mix(deep, shallow, exp(-depth * 0.42));
	// Light gathers in the backs of the waves
	body += shallow * 0.22 * smoothstep(0.1, 0.6, lift) * (1.0 - exp(-depth));
	body *= mix(0.85, 1.15, texture(noise, p * 0.006 + TIME * 0.002).x);

	// Foam: a lace edge that the swell drags in and out, two lines of breakers behind it, streaks and a few white horses
	float n1 = texture(ripples, p * 0.23 + wind * TIME * 0.02).z, n2 = texture(noise, p * 0.09 - TIME * 0.008).x;
	float reach = 0.16 + 0.13 * sin(TIME * 0.55 + p.y * 0.09 + n2 * 4.0);
	float edge = smoothstep(reach + 0.22, reach * 0.25, depth);
	float t = depth * 1.55 + TIME * 0.42 + n2 * 1.1 + sin(p.y * 0.045) * 0.8;
	float breaker = pow(max(sin(t * 2.2), 0.0), 7.0) * smoothstep(2.9, 0.7, depth) * smoothstep(0.05, 0.4, depth);
	float lace = smoothstep(0.24, 0.62, n1 * 0.8 + n2 * 0.35);
	float horses = smoothstep(0.42, 0.62, lift + (n2 - 0.5) * 0.9) * smoothstep(0.58, 0.8, n1) * smoothstep(300.0, 90.0, dist) * 0.7;
	float foam = clamp(edge * mix(0.45, 1.0, lace) + breaker * smoothstep(0.15, 0.55, lace) + horses, 0.0, 1.0);

	ALBEDO = mix(body, foam_color, foam);
	EMISSION = body * mix(0.35, 0.12, flat_far) * (1.0 - foam);
	ROUGHNESS = mix(mix(0.26, 0.09, flat_far), 0.75, foam);
	SPECULAR = 0.32;
	ALPHA = clamp(max(1.0 - exp(-depth * 1.35), foam), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
