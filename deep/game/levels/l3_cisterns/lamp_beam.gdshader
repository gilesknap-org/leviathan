shader_type spatial;
// Vance's big lamp in the damp air. A ribbon from the lamp to where the light lands, which always turns its flat side to the eye.
// UV: x side -1..1, y 0 at the lamp to 1 where it lands. The node looks along -Z and is one metre long: its scale is the length.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 colour : source_color = vec3(1.0, 0.72, 0.42);
uniform float energy = 0.0;
uniform float spread = 0.0384;	// tangent of half its angle
varying float along;
varying float wide;
varying float through;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 whole = (MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
	float far = length(whole);
	vec3 dir = whole / far;
	along = UV.y * far; wide = UV.x;
	vec3 p = from + dir * along;
	vec3 to = CAMERA_POSITION_WORLD - p;
	vec3 side = cross(dir, normalize(to));
	float edge = length(side);
	p += side / max(edge, 1e-3) * UV.x * (0.11 + along * spread);
	// More lit air lies along the line of sight when it is seen from one end; and none of it right before the eye
	through = min(1.0 / max(edge, 0.25), 4.0) * smoothstep(0.4, 3.0, length(to));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float across = exp(-wide * wide * 3.0) * smoothstep(1.0, 0.7, abs(wide));
	ALBEDO = colour * energy * across * through * (0.09 + 0.5 / (1.0 + along * 0.5));
}
