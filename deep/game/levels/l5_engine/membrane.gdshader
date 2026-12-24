shader_type spatial;
// The skin between the Garden and the heart. Lit from behind by something slow. It draws back from the middle like a pupil. UV: angle 0..1, 0 rim to 1 middle.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
global uniform float breath;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float open = 0.0;
uniform float garden = 1.0;	// which side the green place is on, +1 or -1 along Z
uniform float ring = 0.0;	// the fork's note, spreading
varying vec3 place;

float shape(vec2 uv, out float r) {
	float hem = 0.86 + 0.10 * sin(uv.x * 6.283 * 3.0 + 1.0) + 0.05 * sin(uv.x * 6.283 * 7.0);
	r = mix(1.0, mix(0.0, hem, open), uv.y);
	float fold = sin(uv.x * 6.283 * 13.0 + 2.0 * sin(uv.x * 6.283 * 3.0));
	float bulge = (1.0 - r * r) * (0.35 + 0.10 * breath + 0.12 * pulse) * (1.0 - open);
	return bulge + fold * (0.03 + 0.10 * open) * uv.y + (texture(noise, vec2(cos(uv.x * 6.283), sin(uv.x * 6.283)) * r * 0.25).y - 0.5) * 0.5 * uv.y + sin(r * 30.0 - TIME * 14.0) * 0.012 * ring;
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
	// Behind it hangs something vast: its outline darkens the middle, and the light swells round it with every beat
	float shadow = smoothstep(0.95, 0.35, length(p * vec2(1.0, 0.72) + vec2(0.1, 0.25)) / 1.9 + (n - 0.5) * 0.25);
	float seen_from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).z * garden;
	if (seen_from < 0.0) {
		// From her side: soft green day, and the shadows of leaves
		float leaf = smoothstep(0.36, 0.66, textureLod(noise, p * vec2(0.09, 0.05) + vec2(TIME * 0.004, 0.2), 0.0).z);
		EMISSION = mix(vec3(0.16, 0.62, 0.46), vec3(0.75, 0.80, 0.42), m) * (0.42 + 0.12 * pulse) * (1.15 - 0.75 * leaf) * (0.5 + 0.7 * n) * (1.0 - 0.8 * vein) * (1.0 - 0.35 * gather * fold);
	} else EMISSION = mix(vec3(1.0, 0.34, 0.20), vec3(0.45, 0.02, 0.02), shadow) * (0.10 + 0.75 * pulse) * (0.55 + 0.6 * n) * (1.0 - 0.75 * vein) * (1.0 - 0.6 * shadow);
	ROUGHNESS = 0.26 + 0.3 * n; SPECULAR = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
