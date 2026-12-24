shader_type spatial;
// Living blood on the move: opaque, thick, lit a little from below. UV: metres across and along. Vertex red: how fast it runs.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "fever.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D tissue : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.002, 0.010);
uniform vec3 bright : source_color = vec3(0.36, 0.018, 0.024);
uniform float glow = 0.26;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(UV.y * 0.9 - TIME * (1.0 + COLOR.r * 5.0)) * 0.07 + sin(UV.x * 1.3 + UV.y * 0.5 - TIME * 2.0) * 0.04) * (0.25 + COLOR.r) + 0.05 * pulse;
}

vec4 stream(vec2 uv, float scale, float speed, float offset) {
	// Two copies that fade over each other, so that a stretched pattern never tears at a bend
	float t = TIME * speed;
	return texture(noise, vec2(uv.x * scale * 1.6, uv.y * scale * 0.55 - t) + offset);
}

void fragment() {
	float run = COLOR.r;
	vec2 uv = UV + vec2(sin(UV.y * 0.31) * 0.5, 0.0);
	vec4 a = stream(uv, 0.055, 0.030 + run * 0.21, 0.0), b = stream(uv, 0.16, 0.055 + run * 0.42, 0.37), c = stream(uv, 0.42, 0.07 + run * 0.75, 0.7);
	float h = a.x * 0.55 + b.y * 0.3 + c.z * 0.15;
	float h2 = a.y * 0.5 + b.z * 0.3 + c.x * 0.2;
	float bank = smoothstep(2.4, 4.6, abs(UV.x));
	vec3 n = normalize(vec3((h - 0.5) * (0.5 + run), 1.0, (h2 - 0.5) * (0.5 + run)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float cells = smoothstep(0.54, 0.66, b.w * 0.6 + c.w * 0.4);
	float froth = smoothstep(0.60, 0.72, c.y * 0.5 + b.x * 0.5) * smoothstep(0.35, 1.0, run) ;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(deep, bright, smoothstep(0.35, 0.75, h) * 0.7 + cells * 0.25);
	col = mix(col, vec3(0.42, 0.09, 0.09), froth * 0.5 + bank * cells * 0.25);
	ALBEDO = col; ROUGHNESS = mix(0.09, 0.3, froth); SPECULAR = 0.6;
	vec3 through = mix(vec3(1.0, 0.10, 0.05), inner_light(wpos, 0.5), 0.25);
	EMISSION = through * glow * (0.10 + 0.9 * pow(h2, 2.0)) * (0.35 + 0.65 * facing) * (0.8 + 0.35 * pulse) + gloom * col;
	SSS_STRENGTH = 0.3;
}
