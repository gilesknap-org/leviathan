shader_type spatial;
// INSTANCE_CUSTOM: phase, how far it wanders, speed, colour (0 blue, 0.5 green, 1 coral).
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, fog_disabled, depth_draw_never;
global uniform float pulse;
uniform int kind = 0;
varying vec3 lit;
varying float bright;

vec3 place(float t, vec4 own) {
	float a = own.x * 6.283;
	if (kind == 0) return vec3(sin(t * 0.11 + a), 0.35 * sin(t * 0.23 + a * 2.0), cos(t * 0.09 + a * 1.7)) * own.y;
	if (kind == 1) return vec3(cos(t * 0.55 + a * 0.35), 0.0, sin(t * 0.55 + a * 0.35)) * own.y * (1.0 + 0.2 * sin(t * 1.3 + a)) + vec3(0.0, 0.10 * sin(t * 0.9 + a), 0.0);
	return vec3(sin(t * 2.1 + a) + 0.4 * sin(t * 5.3), 0.7 * sin(t * 1.7 + a * 3.0) + 0.3 * sin(t * 6.1 + a), cos(t * 1.9 + a * 2.0) + 0.4 * cos(t * 4.7)) * own.y * 0.7;
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = TIME * own.z, size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + place(t, own), p = VERTEX;
	bright = 1.0;
	if (kind == 0) {
		float beat = sin(t * 1.6 + own.x * 6.283);
		p.xz *= 1.0 - 0.16 * beat * smoothstep(0.2, 1.0, UV.y);
		p.y += 0.12 * beat;
		p.xz += vec2(sin(t * 0.9 + UV.y * 2.5 + own.x * 6.0), cos(t * 0.8 + UV.y * 2.1)) * 0.30 * max(UV.y - 1.0, 0.0);
		// The rim and the threads carry the light; the crown is nearly clear
		bright = UV.y <= 1.0 ? 0.05 + 0.26 * pow(UV.y, 6.0) : 0.30 * (2.0 - UV.y);
	} else {
		vec3 way = normalize(place(t + 0.05, own) - place(t, own) + 1e-5);
		vec3 right = normalize(cross(way, vec3(0.0, 1.0, 0.0)) + 1e-5), up = cross(right, way);
		if (kind == 1) {
			p.x += 0.14 * sin(t * 11.0 + own.x * 40.0 - UV.y * 3.0) * UV.y * UV.y;
			bright = 0.55 + 0.45 * sin(t * 2.0 + own.x * 20.0);
		} else {
			p.y += abs(p.x) * sin(TIME * 38.0 + own.x * 50.0) * 0.9;
			bright = 0.5;
		}
		p = right * p.x + up * p.y - way * p.z;
	}
	// They make room
	vec3 off = at - CAMERA_POSITION_WORLD;
	float far = length(off);
	at += off / max(far, 0.01) * (kind == 2 ? 0.4 : 1.8) * smoothstep(kind == 2 ? 1.0 : 3.2, 0.3, far) * vec3(1.0, 0.35, 1.0);
	float hue = own.w;
	lit = hue < 0.5 ? mix(vec3(0.10, 0.45, 1.0), vec3(0.14, 1.0, 0.65), hue * 2.0) : mix(vec3(0.14, 1.0, 0.65), vec3(1.0, 0.45, 0.28), hue * 2.0 - 1.0);
	if (kind == 2) lit = vec3(1.0, 0.75, 0.45);
	VERTEX = (VIEW_MATRIX * vec4(at + p * size, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = lit * bright * (0.9 + 0.5 * pulse);
}
