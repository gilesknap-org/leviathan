shader_type spatial;
// Signs, posters, menus and cut-out people from an atlas.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float glow = 0.0;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec4 t = texture(picture, UV);
	if (t.a < 0.5) discard;
	// From behind it is a bare board: nobody reads a sign in a mirror
	if (!FRONT_FACING) t.rgb = vec3(0.62, 0.55, 0.44);
	vec2 at = vec2(wpos.x + wpos.z, wpos.y);
	float n = texture(noise, at * 0.35).r, run = texture(noise, vec2(at.x * 0.9, at.y * 0.06)).g;
	// Printer's ink fades before enamel does: the reds first
	vec3 c = mix(vec3(dot(t.rgb, vec3(0.3, 0.55, 0.15))), t.rgb, 0.78) * 0.76 + vec3(0.022, 0.020, 0.015);
	c = mix(c, c * 0.6 + vec3(0.16, 0.15, 0.12), 0.7 * smoothstep(0.45, 0.8, n));
	c *= mix(vec3(1.0), vec3(0.66, 0.58, 0.47), 0.6 * smoothstep(0.5, 0.8, run));
	ALBEDO = c;
	EMISSION = c * c * glow;
	ROUGHNESS = 0.72;
}
