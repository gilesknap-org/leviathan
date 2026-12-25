shader_type spatial;
// Ribbon fish: a whole shoal in one MultiMesh, each bent along its own closed way by where it is on it. Vertex: x across, y up, z how far
// behind the nose, in lengths. Custom: phase, length (m), height, which side of the way.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "garden.gdshaderinc"
uniform vec3 middle = vec3(0.0);
uniform vec3 reach = vec3(12.0, 2.0, 12.0);
uniform float lap = 60.0;           // seconds for one round
uniform float energy = 1.05;
varying vec3 tint;
varying float along;

vec3 way(float u, vec4 me) {
	float a = u * TAU, k = 0.72 + 0.28 * me.w;
	return middle + reach * vec3(cos(a) * k + 0.10 * sin(3.0 * a + me.w * 5.0), 0.55 * sin(2.0 * a + me.w * 4.0) + (me.z - 0.5), sin(a) * k + 0.08 * cos(4.0 * a));
}

void vertex() {
	vec4 me = INSTANCE_CUSTOM;
	float round_ = TAU * 0.5 * (reach.x + reach.z), u = me.x + TIME / lap - VERTEX.z * me.y / round_, e = 0.004;
	vec3 at = way(u, me), ahead = normalize(way(u + e, me) - way(u - e, me)), side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0))), up = cross(side, ahead);
	float wave = sin(VERTEX.z * 9.0 - TIME * 3.4 + me.x * 40.0) * (0.02 + 0.10 * VERTEX.z);
	float lean = 0.35 * sin(VERTEX.z * 5.0 - TIME * 1.3 + me.x * 20.0) + COLOR.g * (1.0 - COLOR.r) * 0.4 * sin(VERTEX.z * 22.0 - TIME * 5.0);
	vec3 u2 = normalize(up + side * lean);
	vec3 n = side * NORMAL.x + u2 * NORMAL.y - ahead * NORMAL.z;
	tint = mix(hue(at), HUE[int(me.x * 977.0) % GLADES], 0.55);
	along = VERTEX.z;
	VERTEX = at + (u2 * VERTEX.y + side * (VERTEX.x + wave)) * me.y;
	NORMAL = normalize(n);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float eye = step(0.95, COLOR.r) * step(0.95, COLOR.g);
	float bar = 0.55 + 0.45 * sin(along * 46.0);
	vec3 c = mix(vec3(0.92, 0.86, 0.90), tint, 0.55 + 0.35 * COLOR.g) * (1.0 - 0.45 * COLOR.r);
	ALBEDO = eye > 0.5 ? vec3(0.02) : c;
	ROUGHNESS = 0.25; SPECULAR = 0.6;
	BACKLIGHT = tint * 0.5;
	EMISSION = eye > 0.5 ? vec3(0.0) : tint * energy * COLOR.a * (0.25 + 0.5 * bar * (1.0 - COLOR.g) + 0.5 * pow(1.0 - facing, 2.0)) + gloom * c * 0.9;
}
