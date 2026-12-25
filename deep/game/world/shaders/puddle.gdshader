shader_type spatial;
// A film of water on a cave floor. water.gdshader copies the whole screen and its depth, 0.3 to 0.45 ms at 4K whatever its size; this does not.
// The ground gives it its edge; the oval only hides the corners of its sheet.
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.008, 0.006);
uniform float cover : hint_range(0.0, 1.0) = 0.82;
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
	float torn = texture(ripples, wpos.xz * 0.23).z - 0.5;
	ALBEDO = deep;
	ROUGHNESS = 0.05;
	ALPHA = cover * smoothstep(1.0, 0.75, length(UV * 2.0 - 1.0) + torn * 0.3);
}
