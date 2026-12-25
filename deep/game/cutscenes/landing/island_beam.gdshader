shader_type spatial;
// The lighthouse's light on the rain, all the way out until there is none left. A ribbon that always turns its flat side to
// us; the width of a real beam, brightest near the lamp and where we look along it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float long = 760.0;
uniform float way = 1.0;
uniform float whole = 0.0;                  // 0: only the glow about the lamp, the rain between hides the rest; 1: all of it
varying vec2 k;
varying float fade;
varying vec3 at;
void vertex() {
	float s = pow(VERTEX.y, 1.8) * long;               // metres out
	vec3 dir = beam_dir * way; vec3 p = beam_from + dir * s, to = CAMERA_POSITION_WORLD - p; float d = length(to);
	vec3 side = cross(dir, to / d); float edge_on = length(side); side /= max(edge_on, 1e-4);
	float w = 1.1 + s * 0.030;
	p += side * VERTEX.x * w * 1.6;
	at = p; k = vec2(VERTEX.x, s);
	// How much lit rain lies along the line of sight: more when it is seen from one end
	float through = min(1.0 / max(edge_on, 0.16), 4.5);
	fade = through * exp(-s * 0.0052) * (3.0 / (3.0 + s * 0.030)) * exp(-d * rain_far * 0.45) * smoothstep(0.0, 18.0, d);
	fade *= mix(exp(-s / 14.0) * 0.30, 1.0, whole);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float across = exp(-k.x * k.x * 3.4) * smoothstep(1.0, 0.72, abs(k.x));
	float rain = texture(noise, vec2(at.x * 0.03 + at.z * 0.03 + at.y * 0.012, at.y * 0.010 + clock * 0.55)).x * texture(noise, vec2((at.x - at.z) * 0.011, at.y * 0.02 + clock * 0.30)).y;
	float body = 0.55 + 1.6 * rain;
	ALBEDO = LANTERN * across * fade * body * 0.34 * smoothstep(long, long * 0.55, k.y) * beam_on;
	ALPHA = 1.0;
}
