shader_type spatial;
// Evening sea to the horizon.
render_mode cull_disabled, specular_schlick_ggx, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-0.97, 0.11, -0.12);
uniform float swell = 0.5;
uniform vec2 wake_at = vec2(0.0);
uniform float wake = 0.0;		// 0 none, 1 ring at its widest
varying vec3 wpos;
float lump(vec2 p) {
	return texture(noise, p * 0.0031 + TIME * vec2(0.0022, 0.0008)).x * 2.2 + texture(noise, p * 0.011 - TIME * vec2(0.003, 0.0014)).y * 0.8 - 1.5;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = smoothstep(700.0, 60.0, distance(wpos.xz, CAMERA_POSITION_WORLD.xz));
	VERTEX.y += lump(wpos.xz) * swell * near;
}
void fragment() {
	vec2 p = wpos.xz; float dist = distance(wpos, CAMERA_POSITION_WORLD), fine = smoothstep(160.0, 8.0, dist);
	float e = 0.6; vec2 g = vec2(lump(p + vec2(e, 0.0)) - lump(p - vec2(e, 0.0)), lump(p + vec2(0.0, e)) - lump(p - vec2(0.0, e))) / (2.0 * e) * swell * 2.2;
	vec4 r1 = texture(noise, p * 0.045 + TIME * 0.011), r2 = texture(noise, p * 0.13 - TIME * vec2(0.015, 0.021));
	g += ((r1.xy - 0.5) * 0.34 + (r2.yz - 0.5) * 0.30 * fine) * smoothstep(1400.0, 50.0, dist);
	float r = distance(p, wake_at), ring = 0.0;
	if (wake > 0.0) { float w = wake * 420.0; ring = smoothstep(46.0, 0.0, abs(r - w)) * (1.0 - wake); g += normalize(p - wake_at) * ring * 0.7 * sin((r - w) * 0.16); }
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y)), v = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = 0.03 + 0.97 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
	vec3 refl = reflect(-v, n), s = normalize(sun_dir); refl.y = abs(refl.y);
	float side = pow(max(dot(normalize(vec3(refl.x, 0.001, refl.z)), normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5, 0.0), 2.2);
	vec3 sky = mix(mix(vec3(0.24, 0.17, 0.25), vec3(1.15, 0.40, 0.12), side), mix(vec3(0.08, 0.11, 0.21), vec3(0.45, 0.20, 0.20), side), smoothstep(0.0, 0.3, refl.y));
	vec3 deep = vec3(0.006, 0.035, 0.048) + vec3(0.02, 0.09, 0.08) * max(lump(p) * 0.35 + 0.2, 0.0) * side;
	float glint = pow(max(dot(refl, s), 0.0), 260.0) * 14.0 + pow(max(dot(refl, s), 0.0), 26.0) * 0.6;
	float foam = smoothstep(0.62, 0.72, r2.x * 0.6 + r1.z * 0.4) * (smoothstep(0.55, 0.9, lump(p) + 0.1) * 0.25 + ring * 1.2);
	vec3 col = mix(deep, sky, fres) + vec3(1.0, 0.55, 0.22) * glint + vec3(0.75, 0.55, 0.48) * foam;
	ALBEDO = vec3(0.0); ROUGHNESS = 1.0; SPECULAR = 0.0;
	// The far edge is the colour the sky has there, so the line between them is only a line
	vec3 away = normalize(vec3(-v.x, 0.001, -v.z)); float there = pow(max(dot(away, normalize(vec3(s.x, 0.0, s.z))) * 0.5 + 0.5, 0.0), 2.2);
	EMISSION = mix(col, mix(vec3(0.26, 0.17, 0.24), vec3(1.25, 0.42, 0.10), there) + vec3(1.0, 0.45, 0.12) * (pow(max(dot(-v, s), 0.0), 10.0) * 0.35 + pow(max(dot(-v, s), 0.0), 80.0) * 1.1), smoothstep(400.0, 2600.0, dist));
}
