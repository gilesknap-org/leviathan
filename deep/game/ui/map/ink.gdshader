shader_type canvas_item;
// One storey of a level, drawn from the two pictures deep/tools/map/plan.py made of it. Print where people built, pencil elsewhere.
#include "res://ui/map/ink.gdshaderinc"

uniform sampler2D shape : filter_linear, repeat_disable;
uniform sampler2D marks : filter_nearest, repeat_disable;
// How far each patch has been drawn, 0 to 1, and in the second row whether each hidden place was found.
uniform sampler2D walked : filter_nearest, repeat_disable;
uniform float printed = 1.0;
uniform vec2 span = vec2(100.0);
uniform vec2 corner;
uniform float low;
uniform float high = 1.0;
// 1 for the storey one looks at, less for its neighbours.
uniform float strength = 1.0;
uniform float cell = 0.3;
uniform vec3 ink : source_color = vec3(0.10, 0.15, 0.21);
uniform vec3 lead : source_color = vec3(0.17, 0.155, 0.15);
uniform vec3 water : source_color = vec3(0.24, 0.42, 0.50);

const vec2 AROUND[12] = vec2[](vec2(1, 0), vec2(-0.5, 0.86), vec2(-0.5, -0.86), vec2(0.35, 0.6), vec2(-0.7, 0.05), vec2(0.35, -0.6),
	vec2(0, 1), vec2(0, -1), vec2(-1, 0), vec2(0.8, 0.6), vec2(0.8, -0.6), vec2(0.45, 0.0));

float known(vec2 uv, ivec2 dots) {
	ivec4 m = ivec4(texelFetch(marks, clamp(ivec2(uv * vec2(dots)), ivec2(0), dots - 1), 0) * 255.0 + 0.5);
	int patch_ = m.r + m.g * 256;
	return patch_ > 0 ? texelFetch(walked, ivec2(patch_ - 1, 0), 0).r : 0.0;
}

// Metres inside the wall; hidden places are rock until they are found.
float inside(vec2 uv, float found) {
	vec4 s = texture(shape, uv);
	return (mix(s.r, s.g, found) * 255.0 - 128.0) / 30.0;
}

float line(float d, float half_, float px) {
	return smoothstep(half_ + px, half_ - px * 0.3, abs(d));
}

void fragment() {
	ivec2 dots = textureSize(marks, 0);
	vec2 at = UV * span;
	vec2 map = corner + at;
	float px = max(fwidth(at.x), 0.0001);
	vec4 m = texelFetch(marks, clamp(ivec2(UV * vec2(dots)), ivec2(0), dots - 1), 0) * 255.0;
	int hid = int(m.b + 0.5);
	float found = hid > 0 ? texelFetch(walked, ivec2(hid - 1, 1), 0).r : 0.0;
	int flags = int(m.a + 0.5);
	float own = known(UV, dots);

	// How well this spot is known: a soft edge where the walking stopped.
	float wide = printed > 0.5 ? 1.5 : 2.6;
	float sum = own * 1.5;
	float all = 1.5;
	for (int i = 0; i < 12; i++) {
		vec2 uv = UV + AROUND[i] * wide * (0.75 + 0.5 * noise(map * 0.8 + float(i) * 3.1)) / span;
		if (inside(uv, found) > 0.0) {
			sum += known(uv, dots);
			all += 1.0;
		}
	}
	float seen = sum / all;
	if (seen <= 0.001) {
		discard;
	}

	float d = inside(UV, found);
	// Print stops at the door: nothing of the next room.
	if (printed > 0.5 && (flags & 1) == 1 && own <= 0.0 && d > 0.1) {
		discard;
	}
	float stairs = float((flags >> 1) & 1);
	float made = printed * float(flags & 1);
	float grain = tooth(FRAGCOORD.xy);
	float drawn = smoothstep(0.18, 0.62, seen + (grain - 0.5) * 0.25);

	float h = mix(low, high, texture(shape, UV).b);
	vec2 e = vec2(cell) / span;
	vec2 up = vec2(texture(shape, UV + vec2(e.x, 0)).b - texture(shape, UV - vec2(e.x, 0)).b,
		texture(shape, UV + vec2(0, e.y)).b - texture(shape, UV - vec2(0, e.y)).b) * (high - low) / (2.0 * cell);
	float steep = length(up);
	float wet = texture(shape, UV).a * 3.0;

	vec3 c = vec3(0.0);
	float a = 0.0;

	// ---- print
	float fill = smoothstep(-px, px, d) * drawn;
	vec3 floor_ = vec3(0.90, 0.89, 0.83);
	vec4 print_ = vec4(floor_, fill * 0.62);
	float wall = smoothstep(px, -px, d) * smoothstep(-max(0.36, px * 2.4) - px, -max(0.36, px * 2.4) + px, d);
	float earth = smoothstep(-1.5, -0.4, d) * smoothstep(px, -px, d);
	float hatch = line(abs(fract((map.x + map.y) / 0.62) - 0.5) * 0.62 * 0.707, 0.028, px * 0.8) * smoothstep(0.30, 0.06, px);
	float black = max(wall, hatch * earth * 0.55);
	if (stairs > 0.5 && steep > 0.25) {
		float t = abs(fract(h / 0.36) - 0.5) * 0.36 / steep;
		black = max(black, line(t, 0.02, px) * smoothstep(0.02, 0.2, d) * 0.7 * smoothstep(0.24, 0.06, px));
	}
	black *= smoothstep(0.15, 0.6, seen) * (0.86 + 0.2 * noise(FRAGCOORD.xy * 0.4));
	print_ = mix(print_, vec4(ink, 1.0), black);

	// ---- pencil
	vec2 shake = vec2(noise(map * 0.55), noise(map * 0.55 + 40.0)) - 0.5;
	float w = (noise(map * 0.9 + 5.0) - 0.5) * 0.34 + (noise(map * 3.1) - 0.5) * 0.10;
	float w2 = (noise(map * 0.75 + 65.0) - 0.5) * 0.62 + (noise(map * 2.7 + 9.0) - 0.5) * 0.12;
	float press = 0.55 + 0.6 * noise(map * 0.35 + 12.0);
	float half1 = max(0.075, px * 1.05);
	float stroke = line(d + w, half1 * (0.8 + 0.5 * press), px * 1.2);
	stroke = max(stroke, 0.62 * line(d + 0.10 + w2, half1 * 0.62, px * 1.2) * smoothstep(0.32, 0.5, noise(map * 0.22 + 31.0)));
	// shading outside the wall: short strokes, one way
	vec2 turned = vec2(map.x * 0.82 + map.y * 0.57, map.y * 0.82 - map.x * 0.57) + shake * 0.7;
	float gap = 0.46;
	float row = floor(turned.y / gap);
	float reach = 0.75 + 1.5 * noise(vec2(row * 0.7, turned.x * 0.12)) * (0.6 + 0.8 * noise(map * 0.12 + 77.0));
	float shade = line(abs(fract(turned.y / gap) - 0.5) * gap, max(0.045, px * 0.55), px) * smoothstep(-reach, -reach * 0.35, d) * smoothstep(0.05, -0.12, d);
	shade *= smoothstep(0.42, 0.12, px);
	float tone = smoothstep(-1.7, 0.0, d) * smoothstep(0.1, -0.1, d) * 0.20;
	// lines of height across a slope
	float every = high - low > 24.0 ? 4.0 : 1.0;
	float contour = abs(fract(h / every + (noise(map * 0.25) - 0.5) * 0.10 / every) - 0.5) * every / max(steep, 0.05);
	float slope_ = line(contour, max(0.035, px * 0.5), px) * smoothstep(0.10, 0.24, steep) * smoothstep(0.1, 0.5, d) * smoothstep(0.30, 0.55, noise(map * 0.4 + 90.0));
	float graphite = max(max(stroke, shade * 0.62), slope_ * 0.42);
	graphite = clamp(graphite * (0.50 + 0.85 * grain) * (0.75 + 0.4 * press) + tone * grain, 0.0, 1.0) * drawn;
	float wash = smoothstep(-0.05, 0.1, d + w) * drawn;
	vec4 pencil = vec4(mix(vec3(0.95, 0.91, 0.82), lead, clamp(graphite * 1.25, 0.0, 1.0)), max(wash * 0.20, graphite * 0.94));

	vec4 done = mix(pencil, print_, made);
	// water: short level strokes
	float deep = smoothstep(0.12, 0.5, wet) * smoothstep(0.0, 0.3, d) * drawn;
	if (deep > 0.0) {
		float tall = 0.95;
		float wave = (noise(vec2(map.x * 0.9, floor(map.y / tall))) - 0.5) * 0.5;
		float y = abs(fract(map.y / tall + wave * 0.35) - 0.5) * tall;
		float dash = smoothstep(0.42, 0.55, noise(vec2(map.x * 0.42, floor(map.y / tall) * 5.3)));
		float s = line(y, max(0.04, px * 0.55), px) * dash * mix(0.4 + 0.8 * grain, 1.0, made) * smoothstep(0.4, 0.12, px);
		done = mix(done, vec4(water, 1.0), deep * (0.16 + 0.62 * s));
	}
	COLOR = vec4(done.rgb, done.a * strength);
}
