shader_type spatial;
// Water with nothing to do. Sky in it, the floor through it, a ripple when the wind remembers.
render_mode blend_mix, cull_back, shadows_disabled;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.05, 0.20, 0.20);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 s = texture(ripples, wpos.xz * 0.4 + TIME * 0.03).xy + texture(ripples, wpos.zx * 0.9 - TIME * 0.02).xy - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x * 0.05, 1.0, -s.y * 0.05)), 0.0)).xyz);
	float face = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	ALBEDO = tint;
	ROUGHNESS = 0.03;
	SPECULAR = 0.6;
	ALPHA = mix(0.22, 0.82, pow(face, 3.0));
}
