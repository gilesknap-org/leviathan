shader_type spatial;
// Water seen from the side, through old glass: light at the top, dark at the bed, curtains of it moving, and a little weed adrift.
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D caustics : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.20, 0.62, 0.60);
uniform vec3 deep : source_color = vec3(0.01, 0.10, 0.13);
uniform float energy = 0.55;
varying vec3 wpos;
varying float below;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The box is one metre high before it is stretched, so this is metres under the surface.
	below = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	float t = exp(-below * 0.9);
	vec2 p = vec2(wpos.x + wpos.z * 0.6, wpos.y);
	float curtain = texture(caustics, vec2(p.x * 0.22 + TIME * 0.012, p.y * 0.035 - TIME * 0.006)).r + texture(caustics, vec2(p.x * 0.31 - TIME * 0.015, p.y * 0.05)).r;
	float cloud = texture(noise, p * 0.16 + vec2(TIME * 0.008, 0.0)).x;
	float weed = smoothstep(0.80, 0.86, texture(noise, p * vec2(0.9, 0.6) + vec2(TIME * 0.01, TIME * 0.006)).z);
	vec3 c = mix(deep, shallow, clamp(t * 0.85 + (cloud - 0.5) * 0.3, 0.0, 1.0));
	float line = smoothstep(0.035, 0.0, below);
	ALBEDO = c * 0.6;
	EMISSION = c * energy * (0.35 + curtain * (0.35 + 1.1 * t)) * (1.0 - 0.5 * weed) + vec3(0.45, 0.85, 0.80) * line * 0.5;
	ALPHA = clamp(mix(0.9, 0.62, t) + weed * 0.1 + line, 0.0, 1.0);
	ROUGHNESS = 0.08;
}
