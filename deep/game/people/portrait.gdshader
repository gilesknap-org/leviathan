shader_type spatial;
#include "lamp.gdshaderinc"

uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;
uniform sampler2D anatomy : filter_linear_mipmap, repeat_disable;
uniform vec3 iris = vec3(0.09, 0.07, 0.034);
uniform bool mapped = false;
uniform float upper_lid = -0.18;
uniform bool hands = false;
uniform bool still = false;

// The iris coordinates ride on each eye bone. The lid casts its shadow in
// head space and reflections move across the cornea as the viewer moves.
vec3 eye_colour(vec2 eye, float lid, vec3 white) {
	float radius = length(eye) / 0.485;
	float theta = atan(eye.y, eye.x + 0.00001);
	float striae = sin(47.0*theta + 3.0*radius) * 0.17
		+ sin(83.0*theta - 5.0*radius) * 0.19 + sin(22.0*theta + radius) * 0.1;
	float rim = smoothstep(0.78, 0.99, radius);
	vec3 body = iris * (1.5 + striae) + vec3(0.065, 0.029, 0.004) * (1.0-smoothstep(0.45,0.73,radius));
	body *= 1.0 - 0.90 * rim;
	body = mix(vec3(0.003, 0.002, 0.002), body, smoothstep(0.44, 0.52, radius));
	vec3 sclera = mix(vec3(0.34,0.264,0.234), white, 0.33);
	return mix(body, sclera, smoothstep(1.0,1.09,radius)) * lid;
}

void fragment() {
	to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
	vec3 orm = texture(surface, UV).rgb;
	vec3 paint = texture(pigment, UV).rgb * tint.rgb;
	vec3 normals = texture(relief, UV).rgb;
	float grain = rough * orm.g;
	AO = orm.r;
	vec3 gleam = vec3(0.0);
	float close_up = 1.0 - smoothstep(2.6, 3.9, -VERTEX.z);
	if (mapped && close_up > 0.0) {
		vec4 detail = texture(anatomy, UV);
		if (detail.b > 0.90 && !still) {
			vec2 ball = (detail.rg - 0.5) / 0.48;
			float up = NORMAL.y;
			float lid = 1.0 - smoothstep(upper_lid, upper_lid + 0.43, up)*0.84;
			float water = smoothstep(-0.38,-0.30, up) * (1.0-smoothstep(-0.30,-0.24, up));
			vec3 reflected = reflect(-VIEW, NORMAL);
			float glint = 1.0 - smoothstep(0.032, 0.117, length(reflected.xy-vec2(-0.295,0.19)));
			float fill = 1.0 - smoothstep(0.0, 0.20, length(reflected.xy-vec2(0.23,0.18)));
			gleam = close_up * (vec3(glint*0.45+fill*0.047) + vec3(0.033,0.022,0.017)*water);
			paint = mix(paint, eye_colour(ball, lid, paint), close_up);
			grain = mix(grain, 0.215, close_up);
			dielectric = mix(dielectric, 0.024, close_up);
		} else if (detail.b > 0.90) {
			// Closed lids. No reflection under the lashes.
			grain = mix(grain, 0.82, close_up);
		} else if (detail.b > 0.41) {
			bool enamel = detail.b > 0.66;
			paint *= mix(vec3(1.0), enamel ? vec3(1.17,1.15,1.08) : vec3(2.30,1.85,1.66), close_up);
			grain = mix(grain, enamel ? 0.36 : 0.30, close_up);
			if (!enamel) {
				// Soft return from the lower lip catches the top of the tongue.
				gleam = vec3(0.013,0.003,0.002) * close_up * max(NORMAL.y,0.0);
			}
		} else {
			// Olwen alone carries this cheek mask in the alpha channel.
			paint *= 1.0 + 0.025 * (1.0-detail.a) * close_up;
			vec3 up_axis = VIEW_MATRIX[1].xyz;
			NORMAL = normalize(NORMAL - up_axis*dot(up_axis,NORMAL)*(1.0-detail.a)*0.62*close_up);
			float flush = (detail.r-0.50)*close_up;
			float lip = smoothstep(0.035,0.18,detail.b);
			paint *= vec3(1.0) + flush * vec3(0.26,-0.10,-0.18);
			paint *= 1.0 + (detail.g - 0.5)*1.54*close_up;
			grain += (0.024 - lip*0.043)*close_up;
			normals.xy = mix(normals.xy, vec2(0.5), 0.10 * close_up);
			vec2 texel = 1.0 / vec2(textureSize(anatomy, 0));
			vec2 pores = vec2(texture(anatomy,UV+vec2(texel.x,0.0)).g,texture(anatomy,UV+vec2(0.0,texel.y)).g);
			normals.xy += clamp(detail.g - pores, vec2(-0.09), vec2(0.09))*0.31*close_up;
		}
	}
	if (hands) {
		if (still) { paint *= COLOR.rgb; }
		float nail = 1.0 - smoothstep(0.36,0.455,grain);
		paint *= mix(vec3(1.0), vec3(1.16,1.09,1.04),nail*close_up);
		normals.xy = mix(vec2(0.5), normals.xy, 1.28);
	}
	ALBEDO = paint;
	NORMAL_MAP = normals;
	ROUGHNESS = clamp(grain,0.11,1.0);
	EMISSION = gleam;
}
