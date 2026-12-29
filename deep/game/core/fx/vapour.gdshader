shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, vertex_lighting;

instance uniform float amber : instance_index(0) = 0.0;
uniform sampler2D vapour : source_color, filter_linear_mipmap;
uniform vec3 shade : source_color;
uniform float density;
uniform float warmth = 0.0;
varying float life;

void vertex() {
	life = INSTANCE_CUSTOM.y * (warmth > 0.0 ? 1.18 : 1.5);
	if (warmth < 0.0) {
		// Nine of these right before the lens lie over the whole picture: ten milliseconds in 4K.
		VERTEX.xy *= smoothstep(0.15, 0.6, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD)) * (amber > 0.5 ? 0.64 : 1.0);
	}
	if (warmth > 0.0) {
		MODELVIEW_MATRIX[3].xy += vec2(0.21, 0.37) * life * life;
	}
}

void fragment() {
	vec4 cloud = texture(vapour, UV);
	ALBEDO = shade * cloud.rgb;
	NORMAL = VIEW;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = cloud.a * density * (1.0 - smoothstep(0.07, 0.94, life));
	EMISSION = ALBEDO * 0.11;
	if (warmth > 0.0) {
		// Backlit for a moment. Limit scatter under the player's own lamp.
		float glow = smoothstep(0.025, 0.065, life) * (1.0 - smoothstep(0.075, 0.131, life));
		ALBEDO *= 0.25;
		EMISSION += vec3(2.25, 0.47, 0.044) * glow * cloud.a;
		// Six overlapping puffs. Near the sight line each can contribute
		// at most 3.2% alpha and must clear before another round can fire.
		float open = smoothstep(0.014, 0.069, length(SCREEN_UV - 0.5));
		float limit = 0.032 * (1.0 - smoothstep(0.13, 0.235, life));
		ALPHA = mix(min(ALPHA, limit), ALPHA, open);
	} else if (warmth < 0.0) {
		ALBEDO = mix(shade * 0.68, vec3(0.72, 0.19, 0.014), amber) * cloud.rgb;
		EMISSION = ALBEDO * (0.17 + 1.47 * amber);
		ALPHA *= 1.0 - smoothstep(0.47, 0.86, life);
		if (amber > 0.5) {
			ALPHA *= 0.42 * (1.0 - smoothstep(0.14, 0.25, life));
		}
	}
}
