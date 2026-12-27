shader_type spatial;
// A strip in ink that shows under one lamp only. plain 1: as anybody can read it. Else blank paper, and lit 1: the ink alight.
render_mode cull_disabled;

uniform sampler2D page : source_color, filter_linear_mipmap_anisotropic;
uniform float plain = 0.0;
uniform float lit = 0.0;
uniform vec3 glow : source_color = vec3(0.72, 0.52, 1.0);

void fragment() {
	vec3 seen = texture(page, UV).rgb;
	vec3 paper = vec3(0.70, 0.62, 0.44) * mix(0.72, 1.0, smoothstep(0.0, 0.12, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 0.5)));
	float light = dot(seen, vec3(0.3, 0.6, 0.1));
	// Dark strokes, and red ones, which are not so dark
	float ink = max(1.0 - smoothstep(0.08, 0.30, light), smoothstep(0.12, 0.25, seen.r - seen.g));
	ALBEDO = mix(paper * mix(1.0, 0.45, lit), seen, plain);
	EMISSION = glow * ink * lit * (1.0 - plain) * 2.2;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
