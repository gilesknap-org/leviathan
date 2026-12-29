shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform sampler2D streak;
instance uniform float floor_y = -1e6;
instance uniform bool grain;
varying float age;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	// Keep spent powder short. Steel filings draw streaks while hot.
	VERTEX.y *= grain ? 0.19 : mix(1.13, 0.23, smoothstep(0.04, 0.58, age));
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fall = max(0.0, floor_y - world.y);
	if (fall > 0.0) {
		// A shallow secondary arc as a filing skips off the floor.
		world.y = floor_y + 0.01 + 0.42 * fall * max(0.0, 1.0 - 1.43 * fall);
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec3 hot = grain ? vec3(3.7, 1.3, 0.25) : vec3(4.6, 3.8, 2.65);
	vec3 orange = mix(hot, vec3(2.3, 0.46, 0.058), smoothstep(0.07, 0.33, age));
	ALBEDO = mix(orange, vec3(0.34, 0.008, 0.001), smoothstep(0.32, 0.82, age));
	ALPHA = texture(streak, UV).a * (1.0 - smoothstep(0.66, 1.0, age));
}
