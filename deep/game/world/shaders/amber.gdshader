shader_type spatial;
// Red amber: a dark skin, a hot heart that shifts with the view, flaws hanging inside.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.42, 0.03, 0.01);
uniform vec3 bright : source_color = vec3(1.0, 0.36, 0.06);
uniform float energy = 2.6;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 p1 = wpos - eye * 0.05, p2 = wpos - eye * 0.16;
	float a = texture(noise, p1.xy * 1.3 + p1.z * 0.9).x;
	float b = texture(noise, p2.zy * 0.8 + p2.x * 0.7).w;
	float flaw = smoothstep(0.60, 0.72, texture(noise, p2.xz * 3.1 + p2.y * 2.0).z);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float hot = clamp(pow(facing, 2.2) * (a * 0.9 + b * 0.8) - flaw * 0.25, 0.0, 1.0);
	vec3 tone = mix(deep, bright, smoothstep(0.05, 0.55, hot));
	tone = mix(tone, bright * vec3(1.0, 1.7, 2.4), smoothstep(0.6, 1.0, hot));
	ALBEDO = mix(deep * 0.5, bright * 0.35, hot);
	ROUGHNESS = 0.07 + 0.2 * a; SPECULAR = 0.75;
	EMISSION = tone * energy * (0.05 + 0.35 * hot + 1.3 * hot * hot) * (0.8 + 0.35 * pulse);
}
