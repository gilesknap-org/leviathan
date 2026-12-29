shader_type spatial;
render_mode cull_disabled;
#include "lamp.gdshaderinc"
uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tailoring : hint_default_black, filter_linear_mipmap_anisotropic;
uniform bool tailored = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;

void fragment() {
	to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
	vec3 orm = texture(surface, UV).rgb;
	vec3 cloth = texture(pigment, UV).rgb * tint.rgb;
	vec3 bump = texture(relief, UV).rgb;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float grain = rough * orm.g;
	float fine = 1.0 - smoothstep(2.5, 6.0, -VERTEX.z);
	if (tailored && fine > 0.0) {
		vec3 sewing = texture(tailoring,UV).rgb;
		float cotton = sewing.b * fine * (1.0-orm.b);
		float wool = smoothstep(0.6,0.9,sewing.g);
		float hem = (sewing.r - 0.50) * cotton;
		// Finer warp and weft on canvas than the loops in a hand-knit jumper.
		vec2 thread = UV * mix(vec2(793.0,610.0), vec2(128.0,98.0),wool);
		float fade = 1.0 - smoothstep(0.26,0.58,length(fwidth(thread)));
		float diagonal = sin(TAU * (thread.x + thread.y*0.5)) * cos(TAU*thread.y);
		float loop = cos(TAU * (thread.y - 0.58*abs(fract(thread.x)-0.5)));
		float yarn = mix(diagonal, loop, wool) * fade * cotton;
		// Catch light along a raised hem and keep the indentation next to it.
		cloth *= 1.0 + hem * 0.94 + yarn*0.098;
		cloth += vec3(0.045,0.04,0.033)*max(hem,0.0);
		bump.xy += vec2(yarn,-yarn)*0.08;
		bump.xy = mix(vec2(0.5),bump.xy,1.0+cotton*(0.21+0.18*wool));
		grain = mix(grain,0.86,cotton*0.36);
	}
	ALBEDO = cloth;
	METALLIC = orm.b;
	NORMAL_MAP = bump;
	ROUGHNESS = grain;
	AO = orm.r;
}
