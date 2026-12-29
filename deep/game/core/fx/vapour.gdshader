shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D vapour : source_color, filter_linear_mipmap;
uniform vec3 shade : source_color;
uniform float density;
uniform float warmth = 0.0;
varying float life;

void vertex() {
	life = INSTANCE_CUSTOM.y * (warmth > 0.0 ? 1.18 : 1.5);
}

void fragment() {
	vec4 cloud = texture(vapour, UV);
	ALBEDO = shade * cloud.rgb;
	NORMAL = VIEW;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// A last orange glow in the powder smoke as the open flame goes out.
	float glow = smoothstep(0.025, 0.065, life) * (1.0 - smoothstep(0.075, 0.131, life));
	EMISSION = ALBEDO * 0.11 + vec3(1.6, 0.51, 0.08) * warmth * glow * cloud.a;
	ALPHA = cloud.a * density * (1.0 - smoothstep(0.07, 0.94, life));
}
