shader_type spatial;
// A thin dark mirror. UV.y: 1 at the very edge.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_burley;
global uniform float pulse;
uniform float drip = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	float r = length(at.xz), age = fract(TIME * 0.45);
	float wave = drip * sin((r - age * 1.6) * 42.0) * smoothstep(0.22, 0.0, abs(r - age * 1.6)) * (1.0 - age) * 0.16 + 0.004 * pulse * sin(r * 30.0 - TIME * 6.0);
	vec2 out_ = at.xz / max(r, 1e-3);
	NORMAL = normalize((VIEW_MATRIX * vec4(out_.x * wave, 1.0, out_.y * wave, 0.0)).xyz);
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.006, 0.014, 0.016);
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = 0.75;
	ALPHA = mix(0.95, 0.6, face) * (1.0 - smoothstep(0.0, 1.0, UV.y));
}
