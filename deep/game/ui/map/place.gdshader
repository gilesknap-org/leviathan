shader_type canvas_item;
// One level, small, in the view of all places: what has been walked of it, a dot to a metre.
#include "res://ui/map/ink.gdshaderinc"

uniform sampler2D walked : filter_linear, repeat_disable;
uniform vec2 span = vec2(100.0);
uniform float seed = 0.0;
// 1 for the level one is on.
uniform float here = 0.0;
uniform vec3 lead : source_color = vec3(0.14, 0.125, 0.12);
uniform vec3 page : source_color = vec3(0.90, 0.85, 0.74);

float over(vec2 at, float wide) {
	float sum = 0.0;
	for (int i = -1; i < 2; i++) {
		for (int k = -1; k < 2; k++) {
			sum += texture(walked, (at + vec2(float(i), float(k)) * wide) / span).r * (i == 0 ? 2.0 : 1.0) * (k == 0 ? 2.0 : 1.0);
		}
	}
	return sum / 16.0;
}

void fragment() {
	vec2 at = UV * span;
	float px = max(fwidth(at.x) + fwidth(at.y), 0.0001) * 0.72;
	vec2 from = at + seed * 31.0;
	float w = (noise(from * 0.3) - 0.5) * 0.34 + (noise(from * 0.9 + 5.0) - 0.5) * 0.12;
	// Far off, the small corners go and only the shape stays.
	float wide = max(0.8, px * 0.9);
	float d = (over(at, wide) - 0.42) * 4.6 * wide + w;
	float grain = tooth(FRAGCOORD.xy);
	float press = 0.55 + 0.6 * noise(from * 0.14 + 12.0);
	float half_ = max(px * 0.62, 0.16);
	float stroke = smoothstep(half_ + px, half_ - px * 0.3, abs(d)) * (0.75 + 0.35 * press);
	vec2 turned = vec2(at.x * 0.82 + at.y * 0.57, at.y * 0.82 - at.x * 0.57);
	float shade = smoothstep(-1.7 * wide, -0.2, d) * smoothstep(0.1, -0.1, d) * 0.30;
	float wash = smoothstep(-0.05, 0.25, d) * mix(0.62, 0.80, here);
	float a = clamp(stroke * (0.55 + 0.7 * grain) + shade * grain, 0.0, 1.0);
	COLOR = vec4(mix(page, lead, clamp(a * 1.2, 0.0, 1.0)), max(wash, a * 0.96));
}
