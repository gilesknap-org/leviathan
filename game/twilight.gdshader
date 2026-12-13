shader_type sky;

// Strata of wind-stretched cloud between the islands and the ringed primary.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float cloud(vec2 p) {
	float n = 0.;
	float a = .54;
	for (int i=0; i<5; i++) {
		n += field(p)*a;
		p = mat2(vec2(1.8,1.1),vec2(-1.1,1.8))*p+13.1;
		a *= .5;
	}
	return n;
}
void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y,0.);
	vec3 horizon = vec3(.82,.28,.146);
	vec3 c = mix(horizon,vec3(.005,.039,.087),smoothstep(.0,.32,h));
	c = mix(c,vec3(.003,.008,.032),smoothstep(.31,.95,h));
	vec3 axis = normalize(vec3(.54,.34,-1.));
	vec3 east = normalize(cross(axis,vec3(0.,1.,0.)));
	vec3 up = cross(east,axis);
	vec2 p = vec2(dot(d,east),dot(d,up))/.162;
	p = mat2(vec2(.949,-.315),vec2(.315,.949))*p;
	float r = length(p);
	if (dot(d,axis)>0.) {
		c += vec3(.67,.24,.09)*exp(-1.42*r);
		if (r<1.) {
			vec3 n = vec3(p,sqrt(max(0.,1.-r*r)));
			float v = p.y + .031*cloud(p*vec2(5.,15.));
			float bands = .5+.24*sin(v*27.)+.15*sin(v*61.)+.1*sin(v*157.);
			float daylight = smoothstep(-.12,.72,dot(n,normalize(vec3(.85,.45,.4))));
			vec3 globe = mix(vec3(.32,.111,.113),vec3(1.86,.94,.37),bands);
			globe = mix(globe*.06,globe*.94,daylight);
			c = globe+vec3(1.1,.63,.35)*pow(r,9.)+vec3(.016,.028,.06);
		}
		// Composite the near arc across the globe and hide the far arc behind it.
		float radius = length(vec2(p.x,p.y*4.8));
		if (radius>1.23 && radius<2.16 && (p.y<0. || r>1.)) {
			float streak = .65+.18*sin(radius*84.)+.09*sin(radius*303.);
			float gap = smoothstep(.009,.03,abs(radius-1.78));
			c = mix(c,vec3(1.55,.93,.47),streak*gap*.79);
		}
		c += vec3(1.,.5,.23)*.15*exp(-abs(1.-r)*22.);
	}
	vec2 q = d.xz / (h+.044) * vec2(.78,1.4);
	float vapor = cloud(q*1.78+vec2(7.,19.));
	vapor += .095*(cloud(q*8.)-.5);
	float thin = smoothstep(.48,.76,vapor)*exp(-h*5.);
	vec3 mist = mix(vec3(.09,.084,.17),vec3(1.94,1.09,.58),smoothstep(.49,.62,vapor));
	c = mix(c,mist,thin*.35*smoothstep(.01,.12,h));
	c = mix(c,horizon,.73*exp(-h*14.));
	// Tiny ice crystals in the upper reaches of the atmosphere.
	vec2 cell = d.xz/max(.1,d.y)*119.;
	float star = smoothstep(.988,1.,hash(floor(cell)));
	c += vec3(.52,.83,1.)*star*smoothstep(.24,.62,h)*(1.-smoothstep(.01,.21,length(fract(cell)-.5)));
	COLOR = c * .68;
}
