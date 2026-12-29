shader_type spatial;
render_mode cull_disabled;

// One convex chip, deformed and spun independently by each particle.
// The exposed break is pale and rough, the outer plate takes the room light.
instance uniform vec4 finish : source_color = vec4(0.65, 0.48, 0.32, 1.0);
uniform vec3 proportions = vec3(1.0);
uniform float gloss = 0.0;
varying float facet;
varying float tone;

void vertex() {
	float n = float(INSTANCE_ID) * 0.618034 + INSTANCE_CUSTOM.x;
	float r = fract(n);
	float s = fract(n * 4.37);
	float u = fract(n * 0.716);
	vec3 axis = normalize(vec3(r - 0.53, s - 0.42, u - 0.36));
	float a = u * TAU + (s - 0.5) * 24.0 * INSTANCE_CUSTOM.y;
	float sn = sin(a);
	float cs = cos(a);
	vec3 p = VERTEX;
	p.x += r * p.y * 0.34;
	p.xy *= vec2(0.76 + s * 0.42, 0.87 + u * 0.45);
	p *= 0.77 + fract(UV.x * 17.71 + n * (UV.x + 1.0)) * 0.48;
	p *= proportions;
	VERTEX = p * cs + cross(axis, p) * sn + axis * dot(axis, p) * (1.0 - cs);
	facet = UV.y;
	tone = 0.64 + r * 0.61;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	ALBEDO = mix(finish.rgb, vec3(0.81, 0.65, 0.42), facet * 0.41) * tone;
	ROUGHNESS = 0.85 - gloss * (1.0 - facet);
	SPECULAR = 0.29;
}
