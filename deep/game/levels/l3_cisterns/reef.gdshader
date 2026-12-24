shader_type spatial;
// Shelves and tubes on the walls. Wet, banded like something that grew a ring a year, lit from inside along the rim.
// INSTANCE_CUSTOM: colour 0 blue, 0.5 green, 1 coral; phase; size.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
global uniform float breath;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float shy = 0.0;	// 1: tubes, which draw in when the eye comes near
varying vec3 own;
varying float open;

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
	open = 1.0;
	if (shy > 0.0) {
		float far = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
		open = smoothstep(1.7, 3.0, far + 0.5 * (COLOR.r - 0.5));
		VERTEX.y *= mix(0.35, 1.0 + 0.05 * sin(TIME * 0.8 + own.y * 6.3 + COLOR.r * 9.0), open);
		VERTEX.xz += vec2(sin(TIME * 0.6 + own.y * 6.3), cos(TIME * 0.47 + COLOR.r * 6.3)) * 0.05 * COLOR.g * COLOR.g * open;
	} else {
		VERTEX.xz *= 1.0 + 0.14 * min(UV.y, 1.0) * sin(UV.x * 15.0 + own.y * 40.0);
		VERTEX.y += 0.012 * UV.y * step(UV.y, 1.01) * sin(TIME * 0.7 + UV.x * 12.0 + own.y * 6.3) + 0.01 * breath;
	}
}

void fragment() {
	float a = UV.x, r = min(UV.y, 1.0), below = smoothstep(0.98, 1.15, UV.y), t = own.x;
	vec3 light = t < 0.5 ? mix(vec3(0.05, 0.42, 1.0), vec3(0.10, 1.0, 0.60), t * 2.0) : mix(vec3(0.10, 1.0, 0.60), vec3(1.0, 0.34, 0.20), t * 2.0 - 1.0);
	vec3 flesh = t < 0.5 ? mix(vec3(0.035, 0.07, 0.12), vec3(0.04, 0.10, 0.075), t * 2.0) : mix(vec3(0.04, 0.10, 0.075), vec3(0.17, 0.065, 0.05), t * 2.0 - 1.0);
	float grain = texture(noise, vec2(a * 2.0 + own.y * 5.0, r * 0.35 + own.y)).x, fine = texture(noise, vec2(a * 9.0, r * 1.7) + own.y * 3.0).y;
	float rings = smoothstep(0.25, 0.8, 0.5 + 0.5 * sin(r * 24.0 + grain * 5.0 + sin(a * 21.0 + own.y * 9.0) * 0.5));
	float gills = 0.5 + 0.5 * sin(a * 330.0 + grain * 2.0);
	float rim = smoothstep(0.86, 0.99, r) * (1.0 - below);
	float slow = 0.75 + 0.25 * sin(TIME * 0.5 + own.y * 6.3) + 0.35 * pulse;
	float spots = smoothstep(0.62, 0.8, fine) * (1.0 - below) * smoothstep(0.25, 0.6, r);
	ALBEDO = mix(flesh * (0.6 + rings * 1.3) * (0.6 + 0.8 * fine), flesh * (0.7 + 0.5 * gills), below) + mix(vec3(0.20, 0.23, 0.20), light * 0.2, 0.4) * rim;
	EMISSION = light * slow * (rim * 0.30 + spots * 0.10 + below * (0.012 + gills * 0.02) * r);
	if (shy > 0.0) {
		float mouth = smoothstep(0.9, 1.05, UV.y);
		ALBEDO = flesh * (0.7 + 0.9 * r) * (0.7 + 0.6 * fine);
		EMISSION = light * slow * open * (mouth * 0.55 + smoothstep(0.7, 1.0, r) * 0.05);
	}
	ROUGHNESS = 0.32 + 0.3 * fine;
	SPECULAR = 0.4;
}
