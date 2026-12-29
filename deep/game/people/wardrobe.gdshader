shader_type spatial;
render_mode cull_disabled;
#include "lamp.gdshaderinc"
uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D tailoring : hint_default_black, filter_linear_mipmap;
uniform bool pinstripe = false;
uniform bool tailored = false;
uniform bool kit_cloth = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;

void fragment() {
	to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
	vec3 orm = texture(surface, UV).rgb;
	vec3 cloth = texture(pigment, UV, pinstripe ? 0.70 : 0.0).rgb * tint.rgb;
	vec3 bump = texture(relief, UV).rgb;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float grain = rough * orm.g;
	float fine = 1.0 - smoothstep(2.4, 3.9, -VERTEX.z);
	if (kit_cloth) {
		// The kit atlas carries vertex wear. Soften each large stitch on
		// the cream collar while leaving the waxed coat and leather alone.
		float cream = smoothstep(0.16,0.36,cloth.r) * fine;
		cloth = mix(cloth, texture(pigment, UV, 2.3).rgb, cream * 0.68) * COLOR.rgb;
		bump.xy = mix(bump.xy, vec2(0.5), cream * 0.58);
		grain = mix(grain, 0.91, cream);
	}
	if (tailored && fine > 0.0) {
		vec3 sewing = texture(tailoring,UV).rgb;
		float cotton = sewing.b * fine * (1.0-orm.b);
		float wool = smoothstep(0.6,0.9,sewing.g);
		float hem = (sewing.r - 0.50) * cotton;
		// Follow the existing stitch relief. A second UV grid would cross
		// rows at the packed islands and shimmer on folds.
		float loop = length(bump.xy-0.5);
		float yarn = (loop-0.13) * wool * cotton;
		float fade = 1.0 - smoothstep(1.2, 2.8, -VERTEX.z);
		yarn *= fade;
		// Catch light along a raised hem and keep the indentation next to it.
		cloth *= 1.0 + hem * 0.94 + yarn*0.14;
		cloth += vec3(0.045,0.04,0.033)*max(hem,0.0);
		bump.xy = mix(vec2(0.5),bump.xy,1.0+cotton*mix(0.09,0.06*fade-0.12,wool));
		grain = mix(grain,0.86,cotton*0.36);
	}
	ALBEDO = cloth;
	METALLIC = orm.b;
	NORMAL_MAP = bump;
	ROUGHNESS = grain;
	AO = orm.r;
}
