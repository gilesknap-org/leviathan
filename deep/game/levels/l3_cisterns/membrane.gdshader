shader_type spatial;
// The wall at the end of the laboratory. It draws back from the middle like a pupil. UV: angle 0..1, 0 rim to 1 middle.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
global uniform float breath;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float open = 0.0;
uniform float ring = 0.0;	// the fork's note, spreading
uniform float rim[72];
uniform float sunk = 0.0;	// how deep it goes where it meets the rock
varying vec3 place;
varying float join;	// distance inside the rock's edge

float edge(float turn) {
	float t = fract(turn) * 72.0; int i = int(t);
	return mix(rim[i % 72], rim[(i + 1) % 72], fract(t));
}

float shape(vec2 uv, out float r) {
	float hem = 0.86 + 0.10 * sin(uv.x * 6.283 * 3.0 + 1.0) + 0.05 * sin(uv.x * 6.283 * 7.0);
	r = mix(1.0, mix(0.0, hem, open), uv.y);
	float fold = sin(uv.x * 6.283 * 13.0 + 2.0 * sin(uv.x * 6.283 * 3.0));
	float bulge = (1.0 - r * r) * (0.35 + 0.10 * breath + 0.12 * pulse) * (1.0 - open);
	return bulge + fold * (0.03 + 0.10 * open) * uv.y + (texture(noise, vec2(cos(uv.x * 6.283), sin(uv.x * 6.283)) * r * 0.25).y - 0.5) * 0.5 * uv.y + sin(r * 30.0 - TIME * 14.0) * 0.012 * ring
		- sunk * smoothstep(-0.12, 0.0, r - edge(uv.x));
}

vec3 at(vec2 uv) {
	float r; float z = shape(uv, r);
	return vec3(cos(uv.x * 6.283) * r, sin(uv.x * 6.283) * r, z);
}

void vertex() {
	vec2 size = VERTEX.xy;	// half width and height, stored per vertex
	vec3 s = vec3(size, 1.0), p = at(UV) * s;
	vec3 a = at(UV + vec2(0.004, 0.0)) * s - p, b = at(UV + vec2(0.0, 0.01)) * s - p;
	vec3 n = cross(a, b); NORMAL = length(n) > 1e-7 ? normalize(n) * (n.z < 0.0 ? -1.0 : 1.0) : vec3(0.0, 0.0, 1.0);
	VERTEX = p; place = p;
	float r; shape(UV, r); join = sunk > 0.0 ? edge(UV.x) - r : 1.0;
}

void fragment() {
	vec2 p = place.xy;
	float n = textureLod(noise, p * 0.22, 2.0).x, m = textureLod(noise, p * 0.09 + 0.4, 3.0).y;
	// Vessels that branch across it, and folds that gather towards the middle
	vec2 bent = p + (textureLod(noise, p * 0.15, 4.0).xy - 0.5) * 1.3;
	float vein = pow(1.0 - abs(textureLod(noise, bent * 0.13, 4.0).x * 2.0 - 1.0), 14.0) + 0.6 * pow(1.0 - abs(textureLod(noise, bent * 0.31 + 0.3, 3.5).y * 2.0 - 1.0), 18.0);
	float a = atan(p.y, p.x), r = length(p) / 2.4;
	float fold = 0.5 + 0.5 * sin(a * 22.0 + texture(noise, vec2(r * 0.4, 0.1)).x * 6.0 + r * 3.0);
	float gather = smoothstep(1.0, 0.1, r);
	ALBEDO = mix(vec3(0.13, 0.085, 0.085), vec3(0.30, 0.20, 0.17), n * 0.7 + m * 0.4) * (1.0 - 0.35 * gather * fold) * (1.0 - 0.4 * vein);
	float back = 0.5 + 0.5 * n;	// lit from the other side
	EMISSION = vec3(1.0, 0.36, 0.13) * (0.035 * back + 0.02 * gather) * (0.6 + 1.1 * pulse) * (1.0 - 0.7 * vein) + vec3(0.1, 0.65, 1.0) * vein * (0.05 + 0.9 * ring * (0.5 + 0.5 * sin(r * 14.0 - TIME * 9.0)));
	// Towards the rock it is thicker, redder and darker, in streaks that run out into the roots
	float reach = 0.10 + 0.16 * textureLod(noise, vec2(a * 1.9, 0.3), 1.0).x + 0.10 * n;
	float thick = 1.0 - smoothstep(0.02, reach, join);
	ALBEDO = mix(ALBEDO, vec3(0.080, 0.044, 0.042) * (0.55 + 0.8 * m), thick);
	ALBEDO *= 1.0 - 0.65 * smoothstep(0.06, 0.0, join);
	EMISSION *= 1.0 - 0.85 * thick;
	ROUGHNESS = 0.26 + 0.3 * n; SPECULAR = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
