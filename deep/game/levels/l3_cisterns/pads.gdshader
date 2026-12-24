shader_type spatial;
// cap.gdshader for many small caps at once, each bobbing by itself. INSTANCE_CUSTOM: colour, phase, radius.
render_mode skip_vertex_transform, cull_disabled, diffuse_burley;
global uniform float pulse;
varying vec3 own;

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
	vec3 at = MODEL_MATRIX[3].xyz, off = at - CAMERA_POSITION_WORLD;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.8 + own.y * 6.283;
	w.y += 0.012 * sin(t) + ((w.x - at.x) * sin(t * 0.8) + (w.z - at.z) * cos(t * 0.7)) * 0.05;
	w.xz += vec2(sin(t * 0.31), cos(t * 0.27)) * 0.05;
	w.xz += normalize(off.xz + 1e-3) * 0.9 * smoothstep(1.7, 0.2, length(off.xz)) * smoothstep(1.6, 0.6, abs(off.y));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * NORMAL, 0.0)).xyz);
}

void fragment() {
	float a = UV.x, r = min(UV.y, 1.0), below = smoothstep(0.98, 1.1, UV.y);
	vec3 light = mix(vec3(0.05, 0.42, 1.0), vec3(0.12, 1.0, 0.62), own.x);
	float rings = 0.5 + 0.5 * sin(r * 16.0 + sin(a * 31.0) * 0.6);
	float d = abs(fract((a + sin(r * 7.0 + own.y * 9.0) * 0.02) * 11.0) - 0.5) * 2.0, vein = smoothstep(0.8, 1.0, d) * smoothstep(0.1, 0.4, r);
	float rim = smoothstep(0.78, 1.0, r) * (1.0 - below);
	ALBEDO = mix(vec3(0.10, 0.17, 0.18), vec3(0.28, 0.38, 0.36), rings * 0.35 + rim * 0.5) * (1.0 - 0.4 * vein);
	EMISSION = light * (vein * 0.10 + rim * 0.38 + below * 0.04) * (0.8 + 0.5 * pulse);
	ROUGHNESS = 0.3;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
