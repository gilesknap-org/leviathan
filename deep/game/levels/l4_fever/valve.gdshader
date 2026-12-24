shader_type spatial;
// A sphincter. The mesh is a unit disc in XY; vertex colour R is how far in from the rim (0 to 1), G which leaf, B back or front.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
global uniform vec3 gloom;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform float open = 0.0;
uniform float sick = 0.0;
varying vec3 p;
varying float inward;

void vertex() {
	float r = length(VERTEX.xy), a = atan(VERTEX.y, VERTEX.x);
	inward = COLOR.r;
	p = vec3(cos(a) * r, sin(a) * r, VERTEX.z);
	// Gathered folds that run to the middle when shut and swell at the rim when open
	float fold = sin(a * 11.0 + r * 1.6) * 0.5 + 0.5, hole = mix(0.0, 0.93, open);
	float r2 = mix(r, hole + (1.18 - hole) * (r / 1.18), open);
	float bulge = (0.05 + 0.13 * open) * fold * (0.35 + inward) + 0.10 * sin(clamp((1.18 - r) / 1.18, 0.0, 1.0) * 3.14159);
	float twist = (1.0 - open) * inward * 0.5;
	VERTEX = vec3(cos(a + twist) * r2, sin(a + twist) * r2, VERTEX.z * (1.0 + 2.0 * open) + sign(VERTEX.z) * bulge * (1.0 + 0.5 * pulse));
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL;
	vec4 n = texture(noise, p.xy * 0.4), v = texture(veins, vec2(atan(p.y, p.x) * 0.9, length(p.xy) * 1.1));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = length(p.xy), a = atan(p.y, p.x) + (n.y - 0.5) * 0.5;
	float lines = sin(a * 11.0 + r * 1.6) * 0.5 + 0.5, rim = smoothstep(0.95, 1.12, r);
	vec3 well = mix(vec3(0.09, 0.022, 0.05), vec3(0.42, 0.15, 0.17), lines * 0.75 + v.b * 0.25);
	well = mix(well, vec3(0.74, 0.62, 0.52), rim * (0.5 + 0.5 * v.b));
	// Scabbed over with amber where it is sick, black-violet between
	float scab = smoothstep(0.66, 0.90, n.x * 0.45 + n.w * 0.15 + rim * 0.42);
	vec3 bad = mix(vec3(0.016, 0.008, 0.028), vec3(0.17, 0.065, 0.15), lines * 0.8 + v.b * 0.2);
	bad = mix(bad, vec3(0.30, 0.11, 0.015) * (0.4 + 0.8 * n.z), scab);
	ALBEDO = mix(well, bad, sick);
	ROUGHNESS = mix(0.22, 0.38, scab * sick); SPECULAR = 0.6;
	float crease = pow(clamp(1.0 - lines, 0.0, 1.0), 4.0);
	vec3 lit = mix(vec3(1.0, 0.23, 0.17) * crease * inward * 0.7, vec3(1.0, 0.44, 0.05) * (crease * (0.3 + inward) * 1.3 + scab * v.g * 0.5), sick);
	EMISSION = lit * facing * (0.6 + 0.7 * pulse) + gloom * ALBEDO * 1.5;
	SSS_STRENGTH = 0.35;
}
