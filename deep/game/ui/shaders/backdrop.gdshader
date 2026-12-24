shader_type canvas_item;
// Blurred, darkened game behind a menu; darkest on the left, where the menu is.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float dark = 0.62;
uniform float blur = 3.0;

void fragment() {
	vec3 c = vec3(0.0);
	vec2 px = SCREEN_PIXEL_SIZE * exp2(blur);
	for (int i = 0; i < 9; i++) {
		c += textureLod(screen, SCREEN_UV + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * px, blur).rgb;
	}
	c /= 9.0;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.55) * vec3(0.92, 0.98, 1.0);
	float side = smoothstep(0.95, 0.0, UV.x);
	c *= 1.0 - clamp(dark + side * 0.32, 0.0, 0.97);
	COLOR = vec4(c + vec3(0.006, 0.008, 0.01), 1.0);
}
