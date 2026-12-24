shader_type spatial;
// The black lake: an opaque mirror, so screen-space reflections work on it, and it knows where the Eye is and draws it exactly.
render_mode diffuse_burley, specular_disabled;
#include "eye.gdshaderinc"
global uniform float pulse;
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float ripple = 0.05;
uniform vec3 eye_at = vec3(0.0, 37.0, 143.0);
uniform float eye_radius = 24.0;
uniform float eye_open = 0.0;
uniform mat3 turn = mat3(1.0);
uniform vec4 rings[4];	// x, z, age, strength of things that have touched the water
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz * 0.22;
	vec2 slope = ((texture(ripples, p + vec2(0.012, 0.008) * TIME).xy - 0.5) + (texture(ripples, p * 2.7 - vec2(0.02, 0.015) * TIME).xy - 0.5) * 0.5) * ripple * (1.0 + 1.5 * pulse);
	for (int i = 0; i < 4; i++) {
		vec2 off = wpos.xz - rings[i].xy; float r = length(off), front = rings[i].z * 3.2;
		slope += off / max(r, 0.05) * sin((r - front) * 5.0) * exp(-abs(r - front) * 0.9) * rings[i].w * exp(-rings[i].z * 0.35) * 0.12;
	}
	vec3 wn = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 look = normalize(wpos - CAMERA_POSITION_WORLD), ray = reflect(look, wn);
	ALBEDO = vec3(0.002, 0.004, 0.006);
	EMISSION = vec3(0.0);
	if (eye_open > 0.001) {
		vec3 to = eye_at - wpos; float along = dot(to, ray), miss = dot(to, to) - along * along;
		if (along > 0.0 && miss < eye_radius * eye_radius) {
			vec3 hit = wpos + ray * (along - sqrt(eye_radius * eye_radius - miss)) - eye_at;
			vec3 d = hit / eye_radius;
			float u = clamp(abs(atan(d.x, -d.z)) / 1.32 * 1.09, 0.0, 1.0), gap = sqrt(max(1.0 - pow(u, 2.2), 0.0));
			float up = asin(clamp(d.y, -1.0, 1.0));
			float seen = smoothstep(-0.03, 0.03, eye_open * gap * 0.70 - 0.05 - up) * smoothstep(-0.03, 0.03, up + eye_open * gap * 0.50 + 0.05) * step(d.z, 0.0);
			float gloss; vec3 c = eye_light(normalize(turn * d), normalize(turn * ray), gloss);
			float fres = 0.10 + 0.90 * pow(1.0 - clamp(dot(-look, wn), 0.0, 1.0), 3.0);
			EMISSION = c * seen * fres;
		}
	}
	ROUGHNESS = 0.03; SPECULAR = 0.5;
}
