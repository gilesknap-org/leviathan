shader_type spatial;
// Shelves and tubes on the walls. Wet, banded like something that grew a ring a year, lit from inside along the rim.
// INSTANCE_CUSTOM: colour 0 blue, 0.5 green, 1 coral; phase; size.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
global uniform float breath;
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
		VERTEX.y += 0.012 * UV.y * step(UV.y, 1.01) * sin(TIME * 0.7 + UV.x * 12.0 + own.y * 6.3) + 0.01 * breath;
	}
}

void fragment() {
	float a = UV.x, r = min(UV.y, 1.0), below = smoothstep(0.98, 1.15, UV.y), t = own.x;
	vec3 light = t < 0.5 ? mix(vec3(0.05, 0.42, 1.0), vec3(0.10, 1.0, 0.60), t * 2.0) : mix(vec3(0.10, 1.0, 0.60), vec3(1.0, 0.34, 0.20), t * 2.0 - 1.0);
	vec3 flesh = t < 0.5 ? mix(vec3(0.10, 0.17, 0.26), vec3(0.12, 0.24, 0.20), t * 2.0) : mix(vec3(0.12, 0.24, 0.20), vec3(0.34, 0.17, 0.14), t * 2.0 - 1.0);
	float rings = 0.5 + 0.5 * sin(r * 26.0 + sin(a * 40.0 + own.y * 9.0) * 0.7);
	float gills = 0.5 + 0.5 * sin(a * 210.0);
	float rim = smoothstep(0.82, 1.0, r) * (1.0 - below);
	float slow = 0.75 + 0.25 * sin(TIME * 0.5 + own.y * 6.3) + 0.35 * pulse;
	ALBEDO = flesh * mix(0.75 + rings * 0.7, 0.6 + gills * 0.5, below) + light * rim * 0.12;
	EMISSION = light * slow * (rim * 0.42 + below * (0.05 + gills * 0.07) + (1.0 - below) * rings * r * 0.02);
	if (shy > 0.0) {
		float mouth = smoothstep(0.9, 1.05, UV.y);
		ALBEDO = flesh * (0.8 + 0.5 * r);
		EMISSION = light * slow * open * (mouth * 0.9 + smoothstep(0.55, 1.0, r) * 0.12);
	}
	ROUGHNESS = 0.3 + 0.2 * rings;
	SPECULAR = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
