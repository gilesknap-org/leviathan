shader_type spatial;
// Wet stalks in the evening wind: dark at the foot, thin enough at the tip to let the light through. UV.y: metres from the root.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec3 gloom;
uniform vec3 root : source_color = vec3(0.20, 0.23, 0.15);
uniform vec3 tip : source_color = vec3(0.50, 0.52, 0.30);
uniform vec3 dry : source_color = vec3(0.50, 0.40, 0.27);
varying float up;
varying float kind;

void vertex() {
	up = UV.y;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = fract(sin(dot(floor(at.xz * 0.7), vec2(12.9898, 78.233))) * 43758.5453);
	float gust = sin(TIME * 1.1 + at.x * 0.35 + at.z * 0.22) * 0.6 + sin(TIME * 2.7 + at.x * 1.3 - at.z * 0.9) * 0.4;
	VERTEX.xz += vec2(0.09, 0.03) * (gust + 0.7) * up * up;
}

void fragment() {
	float t = smoothstep(0.02, 0.65, up);
	vec3 c = mix(root, mix(tip, dry, kind * kind), t);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = c * mix(0.8, 1.2, edge);
	ROUGHNESS = mix(0.55, 0.22, t);
	BACKLIGHT = c * vec3(0.9, 1.0, 0.5) * t;
	RIM = 0.35 * t;
	EMISSION = gloom * c * (0.5 + edge);
}
