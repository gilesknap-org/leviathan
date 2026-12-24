shader_type spatial;
// Mushrooms: a dark pigmented crown, a thin rim that lets light through, gills that glow underneath.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
global uniform vec3 gloom;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 crown : source_color = vec3(0.36, 0.24, 0.20);
uniform vec3 rim_color : source_color = vec3(0.50, 0.62, 0.50);
uniform vec3 glow : source_color = vec3(0.12, 0.85, 0.62);
uniform float energy = 0.8;
varying vec3 at;
varying vec3 up;
varying float kin;
void vertex() {
	at = VERTEX; up = NORMAL;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	kin = fract(sin(dot(o, vec3(12.98, 4.14, 78.23))) * 437.5);
}
void fragment() {
	float y = normalize(up).y;
	vec4 n = texture(noise, at.xz * 2.3 + at.y * 1.1 + kin);
	vec4 f = texture(noise, at.xz * 9.0 + at.y * 5.0);
	// COLOR.a: 0 on the stem or at the middle of the cap, 1 at its edge
	float out_ = COLOR.a;
	float under = smoothstep(0.05, -0.35, y);
	float spots = smoothstep(0.60, 0.70, f.x) * (1.0 - out_);
	vec3 c = mix(crown * mix(0.35, 1.7, n.x) * mix(1.25, 0.55, smoothstep(0.55, 0.97, out_)), rim_color, smoothstep(0.86, 1.0, out_) * 0.7);
	c = mix(c, rim_color * 0.9, spots * 0.55);
	c = mix(c, mix(rim_color, glow, 0.35) * 0.7, under);
	c *= mix(vec3(1.0), vec3(1.25, 0.95, 0.75), kin * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.28, 0.6, f.y); SPECULAR = 0.55;
	SSS_STRENGTH = 0.35;
	BACKLIGHT = c * 0.35 * out_;
	float thin = smoothstep(0.90, 1.0, out_) * 0.42 * (0.6 + 0.6 * n.y);
	EMISSION = gloom * c * (0.6 + 0.6 * y) + glow * energy * (under * (0.22 + 0.5 * out_) + thin) * (0.55 + 0.6 * kin) * (0.8 + 0.4 * pulse);
}
