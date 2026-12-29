shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "lamp.gdshaderinc"
uniform sampler2D pigment : source_color, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;
uniform bool beard = false;
uniform bool brows = false;
uniform bool roots = false;
uniform sampler2D hairline : hint_default_white, filter_linear_mipmap;

void fragment() {
	vec4 hair = texture(pigment, UV, beard ? 0.35 : 0.85);
	vec3 bump = texture(relief,UV).rgb;
	vec3 orm = texture(surface, UV).rgb;
	// The painter's atlas runs from the ends at V=0 to the roots at V=1.
	// Stagger the break across each clump, keeping coverage at the scalp.
	float fine = 1.0 - smoothstep(2.2, 5.5, -VERTEX.z);
	float strand = sin(4153.0*UV.x + 7.0*UV.y) * 0.5 + sin(1862.0*UV.x+3.0*UV.y) * 0.5;
	strand *= 1.0 - smoothstep(0.00033,0.00086,fwidth(UV.x));
	float edge = smoothstep(0.045,0.53,UV.y + strand * 0.16);
	ALPHA = brows ? 0.36 : hair.a * mix(1.0, edge, fine);
	if (beard) {
		// Retain the fine ends of the existing moustache cards over the lip.
		ALPHA = min(1.0, hair.a*1.32);
	}
	if (roots) {
		vec3 crop = texture(hairline, UV).rgb;
		ALPHA = mix(1.0, mix(beard ? 0.60 : 0.32, 1.0, crop.r), fine * crop.b);
		strand = (crop.g-0.5)*2.8;
		bump.xy = mix(vec2(0.5),bump.xy,1.0+fine*(beard ? -0.25 : 0.27));
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.025;
	ALBEDO = hair.rgb * tint.rgb * (1.0 + 0.22 * strand * fine * (brows ? 0.0 : 1.0));
	ROUGHNESS = clamp(orm.g*rough + 0.13,0.4,0.85);
	NORMAL_MAP = bump;
	AO = orm.r;
}
