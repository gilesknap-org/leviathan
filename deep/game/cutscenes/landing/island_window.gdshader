shader_type spatial;
// A lit window of the station, seen through the rain: two panes by three, somebody's lamp behind them. Flat on the wall.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform float windows = 0.0;
uniform float bulk = 0.0;                   // from so far off that a pane is a point it has to be the larger for it
varying vec3 world;
void vertex() { VERTEX.xy *= 1.0 + 0.7 * bulk; world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(UV * vec2(2.0, 3.0)) - 0.5);
	vec2 w = fwidth(UV * vec2(2.0, 3.0)) + 0.02;
	float pane = smoothstep(0.46, 0.46 - w.x, g.x) * smoothstep(0.45, 0.45 - w.y, g.y);
	float room = 0.65 + 0.35 * smoothstep(1.0, 0.2, length((UV - vec2(0.42, 0.35)) * vec2(1.2, 1.0)) * 1.3);
	vec3 col = mix(vec3(0.006), vec3(1.0, 0.50, 0.17) * room, pane) * windows * 7.5;
	ALBEDO = far_rain(col, CAMERA_POSITION_WORLD, world);
}
