shader_type spatial;
#include "res://world/shaders/age.gdshaderinc"

// On the moving pieces UV holds roughness/metal, UV2 holds edge exposure/openness.
// Paint and oil move with the pressings. Casting indices match haldie_parts.gd.
instance uniform float casting = 0.0;
instance uniform float damage = 0.0;
varying vec3 point;
varying vec3 axis;
varying float charred;

void dent(inout vec3 p, inout vec3 n, inout float burn, vec3 center, float radius, float strength) {
	vec3 q = (p - center) / radius;
	float f = dot(q,q);
	float hollow = strength * exp(-3.0 * f);
	vec3 outwards = normalize(vec3(center.x, 0.0, center.z));
	p -= outwards * (0.055 * hollow);
	n = normalize(n - (q - dot(n,q) * n) * (0.33 / radius) * hollow);
	burn = max(burn, strength * (1.0 - smoothstep(0.0, 2.6, f)));
}

void vertex() {
	point = VERTEX;
	axis = NORMAL;
	charred = 0.0;
	if (damage > 0.0 && casting == 0.0) {
		dent(VERTEX, NORMAL, charred, vec3(-0.77,0.63,-0.58), 0.27, 1.0);
		dent(VERTEX, NORMAL, charred, vec3(0.91,1.46,-0.36), 0.29, step(0.8, damage));
		dent(VERTEX, NORMAL, charred, vec3(-0.67,1.38,0.7), 0.36, damage);
	} else if (damage > 0.0 && casting == 1.0) {
		// The outboard mounting bends. The tracking joint and the pupil stay independent.
		float bend = max(0.0, damage - 0.4) * 0.32;
		VERTEX.y -= (VERTEX.x + 0.32) * bend;
		NORMAL.x += NORMAL.y * bend;
		NORMAL = normalize(NORMAL);
		charred = (1.0 - smoothstep(0.05,0.38,distance(point,vec3(-0.195,0.19,-0.06)))) * (0.19 + 0.81*damage);
	} else if (damage > 0.0 && casting == 2.0) {
		dent(VERTEX, NORMAL, charred, vec3(-0.43,0.02,-0.9), 0.21, damage);
	} else if (damage > 0.0 && casting == 3.0) {
		charred = damage * (1.0 - smoothstep(0.1,0.72,point.y)) * (0.72+0.23*sin(point.x*9.0+point.z*4.0));
	}
}

void fragment() {
	vec3 weights = pow(abs(normalize(axis)), vec3(6.0));
	weights /= dot(weights,vec3(1.0));
	vec3 p = point * 0.54 + vec3(0.33,0.12,0.76);
	vec4 age = texture(wear_map,p.zy)*weights.x + texture(wear_map,p.xz)*weights.y + texture(wear_map,p.xy)*weights.z;
	float grime = 1.0 - UV2.y;
	float burn = smoothstep(0.12, 0.82, charred + (age.g - 0.5) * 0.5 * sqrt(charred));
	vec2 peel = chipped(age.r, UV2.x * (0.32 + 0.37*age.g) + burn * 0.37);
	float sun = smoothstep(0.28,1.55,point.y) * step(0.001,UV2.x);
	vec3 base = pow(COLOR.rgb,vec3(2.2));
	base = mix(base,vec3(1.0,0.87,0.54),0.18*sun);
	base = mix(base,vec3(0.82,0.58,0.29),peel.y*0.7);
	base = mix(base,mix(vec3(0.29,0.32,0.35),vec3(0.16,0.056,0.021),age.g),peel.x);
	base *= (1.03 - 0.12 * age.g) * (1.0 - grime * 0.65);
	base *= mix(vec3(1.0),vec3(0.49,0.26,0.13),age.b*(grime+UV2.x));
	ALBEDO = mix(base,vec3(0.022,0.016,0.014),burn*0.96);
	AO = UV2.y;
	METALLIC = mix(min(UV.y,1.0),0.79,peel.x)*(1.0-burn);
	ROUGHNESS = clamp(UV.x + (age.a-0.5)*0.22 + 0.1*sun + 0.36*burn + 0.13*peel.x,0.105,0.93);
	EMISSION = step(1.5,UV.y) * vec3(1.0,0.145,0.007) * 4.0;
}
