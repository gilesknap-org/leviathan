shader_type spatial;
// A film of water on a cave floor, clear at its edge and darker where it is deeper. water.gdshader copies the whole picture for what lies
// behind it, whatever its size; this only darkens that. The oval hides the corners of the sheet.
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.035, 0.020, 0.013);
uniform float cover : hint_range(0.0, 1.0) = 0.75;
uniform float full = 0.028;  // this deep, in metres, it is at its darkest
uniform float ripple = 0.12;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 a = texture(ripples, wpos.xz * 0.35 + TIME * vec2(0.02, 0.012)).xy - 0.5;
	vec2 b = texture(ripples, wpos.xz * 0.8 - TIME * vec2(0.02, 0.034) + 0.37).xy - 0.5;
	vec2 slope = (a + b * 0.7) * ripple;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	float under = wpos.y - (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).y;
	float torn = texture(ripples, wpos.xz * 0.23).z - 0.5;
	ALBEDO = deep;
	ROUGHNESS = 0.05;
	ALPHA = cover * smoothstep(0.0, full, under) * smoothstep(1.0, 0.75, length(UV * 2.0 - 1.0) + torn * 0.3);
}
