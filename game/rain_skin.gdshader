shader_type spatial;
render_mode cull_disabled;
uniform int limb;
uniform float spring;
uniform float bend;
uniform vec2 lifts;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 rest;

float rise(float d) {
	if (limb == 1) return 2.8*spring*smoothstep(-1.,7.,d);
	if (limb == 2) return 2.8*spring + (4.2*spring-2.)*smoothstep(10.,20.,d);
	float t = limb == 3 ? lifts.x : lifts.y;
	if (limb == 5) return 5.-5.*smoothstep(28.,38.7,d);
	return 5.+(10.*t-5.)*smoothstep(28.,40.,d);
}

void vertex() {
	rest = VERTEX;
	if (limb > 0) {
		float d = -VERTEX.z;
		VERTEX.y += rise(d);
		NORMAL.z += NORMAL.y*(rise(d+.05)-rise(d-.05))*10.;
		if (limb == 2) {
			VERTEX.x += bend*3.5*(1.-smoothstep(10.,20.,d));
			VERTEX.y += spring*1.91*smoothstep(.1,.54,rest.y);
			VERTEX.y -= 2.*(1.-spring)*smoothstep(10.,16.,d);
		}
	}
}

void fragment() {
	vec2 uv = vec2(rest.x+rest.y*.71,rest.z+rest.y*.36);
	float v = texture(grain,uv*vec2(.32,.065)).r;
	float lines = texture(grain,uv*vec2(1.2,.17)).r;
	vec3 dye = COLOR.rgb * (.54+.68*v+.28*lines);
	ALBEDO = dye;
	ROUGHNESS = .41+.42*lines;
	NORMAL *= FRONT_FACING ? 1. : -1.;
	float g = COLOR.a*4.;
	if (g > 3.8) {
		float wet = limb == 2 ? spring : (limb == 3 ? lifts.x : lifts.y);
		g = .06 + wet*(.74+1.95*pow(.5+.5*cos(rest.z*1.6+TIME*4.),5.));
		ALBEDO *= .18+wet*.82;
	}
	EMISSION = dye*g*.65;
	RIM = .26;
	RIM_TINT = .74;
}
