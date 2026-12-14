shader_type spatial;
uniform float ground;

// Two intaglios on the facets of a ribbed glass. Read the top face by
// looking down into the glass, the bottom by looking up through it.
float line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}

float tent(vec2 p) {
	p.x = abs(p.x);
	float cloth = max(p.x+.71*p.y-.37,-p.y-.42);
	float door = -.52*p.y-p.x+.08;
	return min(max(cloth,door),line(p,vec2(.12,.59),vec2(.7,-.44))-.028);
}

float fish(vec2 p) {
	float body = length(p*vec2(1.,1.75))-.31;
	float tail = max(abs(p.y)+.78*(p.x+.24),-.5-p.x);
	float fin = line(p,vec2(-.13,.3),vec2(.07,.09))-.061;
	return max(min(min(tail,body),fin),.057-length(p-vec2(.16,.037)));
}

void fragment() {
	vec2 p = (UV-.5)*vec2(2.,-2.);
	if (length(p)>.995) discard;
	float upper = smoothstep(1.18,1.4,CAMERA_POSITION_WORLD.y-ground);
	float flock = min(fish(p),min(fish((p-vec2(.24,.43))*1.86),fish((p-vec2(-.15,-.45))*1.64)));
	float high = 1.-smoothstep(-.012,.012,tent(p));
	float low = 1.-smoothstep(-.012,.012,flock);
	float lens = .5+.5*sin(163.*p.y);
	vec3 ink = mix(vec3(.062,.53,.69),vec3(.63,.19,.04),upper);
	vec3 inlay = mix(vec3(.12,2.6,2.2)*low,vec3(2.6,1.37,.21)*high,upper);
	ALBEDO = ink*.19;
	EMISSION = (inlay+ink*(.11+.31*pow(length(p),6.)))*(.89+.11*lens);
	ROUGHNESS = .4;
}
