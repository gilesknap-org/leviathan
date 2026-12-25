shader_type canvas_item;
// What Marlow makes of the land between the places: strokes that come one by one as the places are walked.
// The pictures are from deep/tools/map/body.py, which says what is in them.
#include "res://ui/map/ink.gdshaderinc"

uniform sampler2D lines : filter_linear, repeat_disable;
uniform sampler2D tone : filter_linear, repeat_disable;
uniform sampler2D parts : filter_nearest, repeat_disable;
// How much of each part is drawn. The last is the coast seen from above.
uniform float drawn[9];
// The shading, which is the last thing of all.
uniform float shaded = 0.0;
uniform vec2 span = vec2(920.0, 560.0);
uniform vec3 lead : source_color = vec3(0.17, 0.155, 0.15);

float line(float d, float half_, float px) {
	return smoothstep(half_ + px, half_ - px * 0.3, abs(d));
}

float there(float order, float share) {
	return share > 0.002 ? smoothstep(0.0, 0.10, share * 1.12 - order) : 0.0;
}

void fragment() {
	vec2 at = UV * span;
	float px = max(fwidth(at.x), 0.0001);
	vec4 l = texture(lines, UV);
	vec4 t = texture(tone, UV);
	int part = clamp(int(texture(parts, UV).r * 255.0 / 16.0 + 0.5), 0, 8);
	float grain = tooth(FRAGCOORD.xy);
	float press = 0.55 + 0.6 * noise(at * 0.06 + 12.0);
	float w = (noise(at * 0.13 + 5.0) - 0.5) * 2.2 + (noise(at * 0.5) - 0.5) * 0.7;
	float w2 = (noise(at * 0.11 + 65.0) - 0.5) * 4.6 + (noise(at * 0.4 + 9.0) - 0.5) * 0.8;
	float thick = max(px * 0.85, 0.22);

	float order = l.b;
	float edge = (l.r * 255.0 - 128.0) / 8.0;
	// One part runs out into the next.
	float share = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 off = vec2(cos(float(i) * 1.05), sin(float(i) * 1.05)) * (5.0 + 11.0 * noise(at * 0.09 + float(i) * 7.3));
		share += drawn[clamp(int(texture(parts, UV + off / span).r * 255.0 / 16.0 + 0.5), 0, 8)] / 6.0;
	}
	// Nothing of the head, and none of the neck's folds, before its own time.
	bool head = drawn[4] > 0.0;
	if (part == 4 && !head) {
		share = 0.0;
	}
	float own = there(order, share);
	float stroke = line(edge + w, thick * (0.7 + 0.6 * press), px) * own;
	stroke = max(stroke, 0.55 * line(edge + w2 + 0.8, thick * 0.6, px) * there(order + 0.22, share));
	float within = l.g * 255.0 / 8.0;
	float inner = line(within + (noise(at * 0.3 + 30.0) - 0.5) * 0.9, thick * 0.75, px) * there(order + (part == 4 ? -0.1 : 0.12), share);
	inner *= part == 3 && !head ? 0.0 : 1.0;
	stroke = max(stroke, inner * (part == 7 ? 0.42 : part == 4 ? 0.95 : 0.6));
	float coast = (t.b * 255.0 - 128.0) / 8.0;
	stroke = max(stroke, 0.7 * line(coast + w * 0.5, thick * 0.7, px) * there(order, drawn[8]));

	// Shading in short strokes one way, thicker where it is darker, close under the outline first.
	vec2 turned = vec2(at.x * 0.82 + at.y * 0.57, at.y * 0.82 - at.x * 0.57) + (vec2(noise(at * 0.08), noise(at * 0.08 + 40.0)) - 0.5) * 3.0;
	float gap = 3.1;
	float dark = clamp((0.80 - t.g) * 1.9, 0.0, 1.0) * smoothstep(-0.5, 1.5, edge);
	float run = smoothstep(0.30, 0.46, noise(vec2(floor(turned.y / gap) * 3.7, turned.x * 0.05)) + dark * 0.35);
	float hatch = line(abs(fract(turned.y / gap) - 0.5) * gap, thick * (0.35 + 0.9 * dark), px) * run * smoothstep(0.05, 0.35, dark);
	float rim = smoothstep(9.0, 0.0, edge) * smoothstep(-0.5, 1.0, edge);
	float shade = max(hatch * 0.55, dark * 0.20 + rim * 0.10) * shaded * own;

	float a = clamp(stroke * (0.42 + 0.85 * grain) * (0.7 + 0.4 * press) * 0.86 + shade * (0.45 + 0.8 * grain), 0.0, 1.0);
	COLOR = vec4(lead, a);
}
