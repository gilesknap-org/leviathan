shader_type spatial;
// An infected node. Vertex colour: R 0 heart to 1 petal, G how far along the petal, B random, A angle round it / TAU.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
global uniform vec3 gloom;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform float open = 0.0;
uniform float burnt = 0.0;
varying vec3 p;

void vertex() {
	float petal = COLOR.r, t = COLOR.g, a = COLOR.a * 6.2831853;
	p = VERTEX;
	if (petal > 0.5) {
		// Petals close over the heart, and lie back when it opens
		float bend = mix(0.0, 1.15 + 0.35 * COLOR.b, open) * t;
		vec3 out_dir = vec3(sin(a), 0.0, -cos(a));
		float r = dot(VERTEX, out_dir), y = VERTEX.y - 0.25;
		float c = cos(bend), s = sin(bend);
		VERTEX += out_dir * ((c * r + s * y) - r) + vec3(0.0, (c * y - s * r) - y, 0.0);
		VERTEX.y = max(VERTEX.y, 0.04 + 0.1 * t) - burnt * t * 0.05;
	} else {
		VERTEX *= (1.0 + 0.10 * pulse) * (1.0 - 0.55 * smoothstep(0.0, 0.7, burnt));
	}
}

void fragment() {
	vec4 n = texture(noise, p.xz * 0.35 + p.y * 0.21), v = texture(veins, vec2(p.x + p.z, p.y) * 0.45);
	float heart = 1.0 - COLOR.r;
	vec3 sick = mix(vec3(0.018, 0.008, 0.03), vec3(0.12, 0.045, 0.17), v.b), ash = mix(vec3(0.05, 0.05, 0.06), vec3(0.30, 0.28, 0.30), n.y);
	vec3 fire = vec3(1.0, 0.44, 0.05) * (heart * (1.6 + 2.4 * v.b) * (0.25 + 0.75 * open) + pow(clamp(1.0 - v.b, 0.0, 1.0), 4.0) * 1.4) * (0.7 + 0.7 * pulse);
	// Open, the heart is no lamp: it glows from within, less towards its edge, so that one sees its shape and can read what is written before it
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	fire *= mix(1.0, 0.05 + 0.22 * facing * facing, heart * open);
	float edge = smoothstep(0.12, 0.0, abs(burnt * 1.3 - n.x - 0.12)) * step(0.01, burnt) * step(burnt, 0.98);
	float gone = smoothstep(-0.02, 0.06, burnt * 1.3 - n.x - 0.12);
	ALBEDO = mix(sick, ash, gone); ROUGHNESS = mix(0.22, 0.85, gone); SPECULAR = 0.6;
	EMISSION = fire * (1.0 - gone) + edge * vec3(0.5, 0.8, 1.0) * 5.0 + gloom * ALBEDO;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
