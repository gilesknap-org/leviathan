shader_type spatial;
// Red amber: looks lit from inside, denser where thicker.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.55, 0.05, 0.015);
uniform vec3 bright : source_color = vec3(1.0, 0.42, 0.08);
uniform float energy = 2.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float a = texture(noise, (wpos - eye * 0.12).xy * 0.9 + wpos.z * 0.7).x;
	float b = texture(noise, (wpos - eye * 0.30).zy * 0.6 + wpos.x * 0.5).w;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float core = pow(facing, 1.5) * (0.35 + 1.1 * a) + b * 0.35;
	ALBEDO = mix(deep, bright, core * 0.5) * 0.35;
	ROUGHNESS = 0.08; SPECULAR = 0.7;
	EMISSION = mix(deep, bright, clamp(core, 0.0, 1.0)) * energy * (0.25 + core * core) * (0.8 + 0.35 * pulse);
}
