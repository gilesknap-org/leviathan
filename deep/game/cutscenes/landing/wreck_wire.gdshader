shader_type spatial;
// The mooring wire: greased steel in the dark, and along it, without a break, the light of the lamp on the jetty post.
render_mode specular_schlick_ggx, fog_disabled, shadows_disabled;

uniform vec3 lamp;                 // in the world
uniform float taut = 0.0;          // 0 hanging, 1 about to go
uniform float loose = 0.0;         // 1 once it has parted
uniform float links = 24.0;
const float THIN = 1.15 / 720.0;    // never narrower than this much of the picture's height, or the rain hides it
varying float place;               // 0 at her bow, 1 at the post
varying vec3 axis;
varying vec3 here;

void vertex() {
	place = (float(INSTANCE_ID) + 0.5 + VERTEX.y) / links;
	axis = normalize(MODEL_MATRIX[1].xyz);
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float least = distance(here, CAMERA_POSITION_WORLD) / PROJECTION_MATRIX[1][1] * THIN;
	VERTEX.xz *= max(1.0, least / 0.037);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - here), l = lamp - here;
	float far = length(l);
	// A round bar shows a lamp as one line down its whole length, on the side between the lamp and the eye
	vec3 mid = v + l / far;
	mid = normalize(mid - axis * dot(mid, axis) + v * 0.02);
	vec3 n = (INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).xyz;
	float line = pow(max(dot(n, mid), 0.0), 14.0);
	float lay = 0.82 + 0.18 * sin(place * 420.0);      // the strands
	float near = 1.0 / (1.0 + far * far / 60.0);
	float tail = loose * smoothstep(0.55, 1.0, place);
	ALBEDO = vec3(0.055, 0.045, 0.036);
	METALLIC = 0.5;
	ROUGHNESS = 0.4;
	EMISSION = vec3(1.0, 0.47, 0.12) * (0.02 + line * lay) * (0.22 + 0.75 * taut * (1.0 - loose) + 0.16 * loose + 0.7 * tail) * (0.4 + near);
}
