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
	float n = texture(noise, (wpos.xy + wpos.zz) * 0.35).r;
	ALBEDO = t.rgb * (0.9 + 0.16 * n);
	EMISSION = t.rgb * t.rgb * glow;
	ROUGHNESS = 0.55;
}
