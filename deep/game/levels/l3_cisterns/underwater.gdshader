shader_type canvas_item;
// Head under water: slow refraction, blue depth at the edges, darkness closing in as the breath runs out.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount = 1.0;
uniform float panic = 0.0;

void fragment() {
	vec2 wave = vec2(sin(SCREEN_UV.y * 9.0 + TIME * 1.3) + sin(SCREEN_UV.y * 21.0 - TIME * 0.9) * 0.4, cos(SCREEN_UV.x * 8.0 + TIME * 1.1)) * 0.0035 * amount;
	vec3 c = texture(screen, SCREEN_UV + wave).rgb;
	float edge = length((SCREEN_UV - 0.5) * vec2(1.25, 1.1));
	c = mix(c, c * vec3(0.42, 0.95, 1.12) + vec3(0.0, 0.014, 0.022), amount);
	float beat = 0.5 + 0.5 * sin(TIME * (3.0 + panic * 5.0));
	c *= 1.0 - amount * smoothstep(0.75 - 0.45 * panic, 1.0 - 0.35 * panic, edge + 0.05 * panic * beat) * (0.6 + 0.4 * panic);
	COLOR = vec4(c, 1.0);
}
