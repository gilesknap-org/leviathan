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
	// A cone's outline is where it turns edge-on: fade well before it, twice over, so no line shows
	float rim = smoothstep(0.05, 0.95, abs(dot(normalize(NORMAL), VIEW))); rim *= rim;
	float streak = 0.35 + 1.1 * texture(noise, vec2(UV.x * 5.0 + TIME * 0.003, 0.3 + UV.y * 0.04)).z;
	float dust = streak * (0.35 + 1.1 * texture(noise, vec2(UV.x * 2.0 + TIME * 0.006, UV.y * 0.5 - TIME * 0.01)).x * texture(noise, wpos.xy * 0.13 + TIME * 0.004).y * 2.0);
	ALBEDO = color * energy * rim * soft * dust * mix(smoothstep(1.0, 0.25, UV.y), pow(clamp(1.0 - UV.y * 2.0, 0.0, 1.0), 1.6), tail) * smoothstep(0.0, 0.05, UV.y);
	ALPHA = 1.0;
}
