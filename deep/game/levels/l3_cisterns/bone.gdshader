shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 wn;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }

vec4 tri(float s) {
	vec3 b = abs(wn); b /= b.x + b.y + b.z;
	return texture(noise, w.zy * s) * b.x + texture(noise, w.xz * s) * b.y + texture(noise, w.xy * s) * b.z;
}

void fragment() {
	vec4 broad = tri(0.12), fine = tri(0.9);
	float pit = smoothstep(0.42, 0.62, fine.x), stain = smoothstep(0.35, 0.65, broad.x + (fine.y - 0.5) * 0.4);
	float ring = clamp(COLOR.a, 0.3, 1.0) * (1.0 - 0.5 * COLOR.g);
	ALBEDO = mix(vec3(0.075, 0.085, 0.08), vec3(0.34, 0.33, 0.27), stain) * (0.55 + 0.45 * pit) * ring;
	vec3 bump = (vec3(fine.x, fine.y, fine.z) - 0.5) * 0.9 + (broad.xyz - 0.5) * 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + bump), 0.0)).xyz);
	ROUGHNESS = 0.32 + 0.35 * fine.z; SPECULAR = 0.5;
	RIM = 0.25; RIM_TINT = 0.6;
}
