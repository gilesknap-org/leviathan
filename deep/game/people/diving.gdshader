shader_type spatial;
#include "lamp.gdshaderinc"

uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D glow : source_color, hint_default_black, filter_linear_mipmap;
uniform vec3 bulb : source_color = vec3(0.0);
uniform float energy = 0.0;
uniform bool glass = false;

void fragment() {
	vec3 paint = texture(pigment, UV).rgb;
	vec3 orm = texture(surface, UV).rgb;
	vec3 normal = texture(relief, UV).rgb;
	to_lamp = normalize(vec3(0.16,-0.14,-0.05)-VERTEX);
	dielectric = 0.04;
	float near = 1.0 - smoothstep(3.5,9.0,-VERTEX.z);
	if (glass) {
		// Thick smoked glass, opaque all the way round. Keep the room reflection.
		float side = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
		paint *= vec3(0.53,0.77,0.90);
		paint += vec3(0.025,0.052,0.064) * side;
		orm.g = 0.13 + 0.09*side;
		orm.b = 0.84;
		dielectric = 0.075;
		SPECULAR = 0.72;
	} else {
		// Old nickel, brass and scuffed enamel. Expose brighter metal on
		// ridges from the existing normal map, keeping painted letters.
		// The front window's new lathe normals supersede the old bevel bake.
		normal.xy = mix(vec2(0.5), normal.xy, COLOR.r);
		orm.g = mix(0.34, orm.g, COLOR.r);
		float ridge = smoothstep(0.12,0.42,length(normal.xy-0.5))*near;
		float polished = smoothstep(0.47,0.9,orm.b);
		float old = (1.0-orm.r)*near;
		paint *= 1.0 - old*0.34;
		paint += vec3(0.095,0.082,0.07)*ridge*polished;
		orm.g = clamp(orm.g+old*0.08-0.14*ridge, mix(0.42,0.225,polished),0.89);
		normal.xy = mix(vec2(0.5),normal.xy,1.0+0.22*near);
	}
	ALBEDO = paint;
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	NORMAL_MAP = normal;
	AO = orm.r;
	if (energy > 0.0) {
		vec3 iris = texture(glow, UV).rgb * bulb * energy;
		// Keep the blades and the central pupil readable inside Tully's light.
		EMISSION = iris / (1.0 + 0.21*max(iris.r,max(iris.g,iris.b)));
	}
}
