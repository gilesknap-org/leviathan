shader_type fog;
// Drifting unevenness in the air, so beams and pools of light show dust and wisps instead of a flat fill.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float density = 0.02;
uniform vec3 tint : source_color = vec3(0.6);
void fog() {
	vec3 p = WORLD_POSITION;
	float a = texture(noise, p.xz * 0.045 + vec2(TIME * 0.004, p.y * 0.05)).x;
	float b = texture(noise, p.xy * 0.11 + vec2(p.z * 0.07, -TIME * 0.008)).y;
	float c = texture(noise, p.zy * 0.21 + vec2(p.x * 0.09, TIME * 0.011)).z;
	float w = a * 0.5 + b * 0.32 + c * 0.18;
	DENSITY = density * 3.2 * smoothstep(0.40, 0.66, w);
	ALBEDO = tint;
}
