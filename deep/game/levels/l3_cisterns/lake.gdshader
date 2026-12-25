shader_type spatial;
// The black lake: an opaque mirror, so screen-space reflections work on it. The Eye in it is CisternMirror's picture.
render_mode diffuse_burley, specular_disabled;
global uniform float pulse;
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : hint_default_black, filter_linear, repeat_disable;
uniform float ripple = 0.05;
uniform float eye_open = 0.0;
uniform vec4 rings[4];	// x, z, age, strength of things that have touched the water
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec2 on_screen(mat4 projection, mat4 view, vec3 way) {
	vec4 c = projection * vec4((view * vec4(way, 0.0)).xyz, 1.0);
	return c.xy / max(c.w, 0.01) * 0.5;
}

void fragment() {
	vec2 p = wpos.xz * 0.22;
	vec2 slope = ((texture(ripples, p + vec2(0.012, 0.008) * TIME).xy - 0.5) + (texture(ripples, p * 2.7 - vec2(0.02, 0.015) * TIME).xy - 0.5) * 0.5) * ripple * (1.0 + 1.5 * pulse);
	for (int i = 0; i < 4; i++) {
		vec2 off = wpos.xz - rings[i].xy; float r = length(off), front = rings[i].z * 3.2;
		slope += off / max(r, 0.05) * sin((r - front) * 5.0) * exp(-abs(r - front) * 0.9) * rings[i].w * exp(-rings[i].z * 0.35) * 0.12;
	}
	vec3 wn = normalize(vec3(slope.x, 1.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = vec3(0.002, 0.004, 0.006);
	EMISSION = vec3(0.0);
	if (eye_open > 0.001) {
		vec3 look = normalize(wpos - CAMERA_POSITION_WORLD), ray = reflect(look, wn);
		// On still water the image lies straight ahead, under the surface; a ripple only shifts it
		vec2 at = SCREEN_UV + on_screen(PROJECTION_MATRIX, VIEW_MATRIX, ray * vec3(1.0, -1.0, 1.0)) - on_screen(PROJECTION_MATRIX, VIEW_MATRIX, look);
		float fres = 0.10 + 0.90 * pow(1.0 - clamp(dot(-look, wn), 0.0, 1.0), 3.0);
		EMISSION = texture(mirror, vec2(1.0 - at.x, at.y)).rgb * fres;
	}
	ROUGHNESS = 0.03; SPECULAR = 0.5;
}
