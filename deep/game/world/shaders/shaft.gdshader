shader_type spatial;
// A cheap shaft of light: a cone or card whose edges and depth crossings are soft.
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(0.6, 0.75, 0.9);
uniform float energy = 0.25;
uniform float tail = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float raw = texture(depth_map, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) * 0.7, 0.0, 1.0) * smoothstep(0.4, 2.5, -VERTEX.z);
	// How much lit air the eye looks through: most down the middle, none at the outline, so the cone never shows its edge
	float through = abs(dot(normalize(NORMAL), VIEW)); through *= through;
	float core = through * through * through;
	// Air that drifts across it, broad and faint: haze and rain, not wool
	float drift = mix(texture(noise, wpos.xz * 0.021 + wpos.y * 0.017 + TIME * 0.006).x, texture(noise, vec2(wpos.x + wpos.z, wpos.y) * 0.06 - TIME * vec2(0.004, 0.011)).y, 0.4);
	// The side of a CylinderMesh uses only the upper half of its picture
	float far = UV.y, end = UV.y * 2.0;
	// The same light on a wider ring is thinner light
	float along = mix(smoothstep(1.0, 0.25, far), smoothstep(0.95, 0.15, end) / (0.35 + 3.2 * end), tail);
	ALBEDO = color * energy * (through * 0.45 + core * 0.35) * soft * (0.55 + 0.9 * drift) * along * smoothstep(0.0, 0.05, far);
	ALPHA = 1.0;
}
