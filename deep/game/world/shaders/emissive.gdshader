shader_type spatial;
// Lamps and screens. `lit` is driven per instance by LightFixture.
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 off_color : source_color = vec3(0.10, 0.10, 0.09);
uniform float energy = 4.0;
uniform float flicker = 0.0;
// A lit window: 1 shows a room behind drawn curtains instead of an even glow
uniform float room = 0.0;
instance uniform float lit = 1.0;
instance uniform vec3 lamp : source_color = vec3(1.0);
varying vec3 wpos;
varying vec3 wnormal;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnormal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 c = texture(picture, UV).rgb * tint * lamp;
	float f = 1.0 - flicker * step(0.92, fract(sin(floor(TIME * 13.0)) * 43758.5));
	if (room > 0.0) {
		float x = abs(wnormal.x) > abs(wnormal.z) ? wpos.z : wpos.x;
		// Folds of cloth, a lamp somewhere behind them, and the sill in shadow
		float folds = 0.78 + 0.22 * sin(x * 34.0 + 2.6 * sin(x * 7.3) + 0.4 * sin(wpos.y * 3.0));
		vec2 q = vec2(x * 0.55, wpos.y * 0.45);
		float lamp_near = 0.5 + 0.5 * sin(q.x * 6.283 + 1.3 * sin(wpos.y * 1.9 + x * 0.31)) * cos(q.y * 5.1 + x * 0.7);
		c *= mix(1.0, folds * mix(0.22, 1.25, lamp_near * lamp_near), room);
		c.b *= mix(1.0, 0.55 + 0.45 * lamp_near, room);
	}
	ALBEDO = off_color; ROUGHNESS = 0.25;
	EMISSION = c * energy * lit * f;
}
