shader_type canvas_item;
// The sheet the map lies on: Halden's printed survey paper, or a page of Marlow's notebook.
#include "res://ui/map/ink.gdshaderinc"

uniform float printed = 1.0;
uniform vec3 plan_paper : source_color = vec3(0.79, 0.78, 0.70);
uniform vec3 page_paper : source_color = vec3(0.77, 0.71, 0.60);
uniform vec3 rule : source_color = vec3(0.30, 0.42, 0.50);
// Metres of the map at the sheet's corner, and to one of the interface's own dots.
uniform vec2 corner;
uniform float metre = 0.1;
uniform vec2 size = vec2(1600.0, 860.0);
uniform float grid = 10.0;

void fragment() {
	vec2 dots = UV * size;
	vec2 at = corner + dots * metre;
	float px = fwidth(dots.x);
	vec3 c = mix(page_paper, plan_paper, printed);
	c *= 0.93 + 0.12 * cloud(dots * 0.006 + 3.0);
	c *= 0.975 + 0.05 * noise(dots * 0.9);
	// foxing, and two folds
	c = mix(c, c * vec3(0.86, 0.76, 0.60), smoothstep(0.60, 0.86, cloud(dots * 0.0035 + 21.0)) * 0.55);
	for (int i = 1; i < 3; i++) {
		float d = (dots.x - size.x * float(i) / 3.0) + noise(vec2(dots.y * 0.02, float(i))) * 2.0;
		c *= 1.0 + 0.05 * smoothstep(7.0, 0.0, abs(d - 4.0)) - 0.07 * smoothstep(3.0, 0.0, abs(d));
	}
	if (printed > 0.5) {
		vec2 g = abs(fract(at / grid + 0.5) - 0.5) * grid / metre;
		vec2 f = abs(fract(at / (grid * 5.0) + 0.5) - 0.5) * grid * 5.0 / metre;
		float fine = smoothstep(px * 1.1, 0.0, min(g.x, g.y) - 0.35);
		float bold = smoothstep(px * 1.1, 0.0, min(f.x, f.y) - 0.55);
		c = mix(c, rule, fine * 0.16 * smoothstep(0.5, 0.12, metre) + bold * 0.20);
	}
	vec2 edge = min(dots, size - dots);
	c *= 0.80 + 0.20 * smoothstep(0.0, 130.0, min(edge.x, edge.y) + 34.0 * cloud(dots * 0.01));
	COLOR = vec4(c, 1.0);
}
