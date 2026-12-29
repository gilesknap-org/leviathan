shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// Both passes share this instance slot. A weak spot keeps the same
// emitter, launch and lifetime as the creature's ordinary fluid.
instance uniform float amber : instance_index(0) = 0.0;
uniform vec3 liquid : source_color;
varying float life;
varying float thread;

void vertex() {
	life = INSTANCE_CUSTOM.y * 1.56;
	thread = fract(float(INSTANCE_ID) * 0.618 + 0.24);
	if (amber > 0.5) {
		float t = INSTANCE_CUSTOM.y * 0.26;
		// A few strings stretch out behind the leading beads and pinch off.
		VERTEX.xy *= vec2(0.79, 1.1 + 1.8 * thread * (1.0 - life));
		MODELVIEW_MATRIX[3].xyz += mat3(VIEW_MATRIX) * vec3(0.0, -6.2 * t * t, 0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(vec2(p.x * (1.26 + 0.38 * p.y), p.y));
	float edge = 1.0 - smoothstep(0.52, 0.99, radius);
	float wet = 1.0 - smoothstep(0.02, 0.29, length(p - vec2(0.0, -0.43)));
	ALBEDO = liquid;
	EMISSION = liquid * 0.26 + vec3(0.48, 0.32, 0.22) * wet;
	if (amber > 0.5) {
		float bead = length(vec2(p.x, (p.y + 0.46) * 2.1));
		float tail = length(vec2(p.x * (2.7 + 2.1 * p.y), p.y));
		float fluid = min(bead, tail);
		float inside = 1.0 - smoothstep(0.51, 0.78, fluid);
		float glint = 1.0 - smoothstep(0.13, 0.37, length(vec2(p.x + 0.24, (p.y + 0.57) * 3.2)));
		float heat = 1.0 - smoothstep(0.12, 0.79, life);
		ALBEDO = mix(vec3(0.06, 0.008, 0.001), vec3(0.77, 0.19, 0.007), inside * (0.34 + 0.66 * heat));
		EMISSION = vec3(2.4, 0.79, 0.036) * inside * heat + vec3(3.8, 3.4, 2.8) * glint;
		edge = 1.0 - smoothstep(0.83, 1.0, fluid);
	}
	ALPHA = edge * (1.0 - smoothstep(0.55, 0.96, life));
}
