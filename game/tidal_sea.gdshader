shader_type spatial;
render_mode unshaded;

// Low swell moves the waterline. The upper bands are analytic slopes so that
// the close ripples do not need a finer mesh or a full-screen refraction pass.
varying vec3 water_pos;
varying vec2 swell_slope;

void swell(vec2 k, float amplitude, float phase, inout vec3 point, inout vec2 slope) {
	float angle = dot(k, point.xz) + phase;
	point.y += amplitude * sin(angle);
	slope += k * amplitude * cos(angle);
}

void vertex() {
	water_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	swell_slope = vec2(0.);
	swell(vec2(.18,.56), .21, TIME*1.43, water_pos, swell_slope);
	swell(vec2(-.62,.34), .105, TIME*1.81, water_pos, swell_slope);
	swell(vec2(.74,.92), .055, -TIME*2.46, water_pos, swell_slope);
	VERTEX.y += water_pos.y - MODEL_MATRIX[3].y;
}

float hash(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

// Value and both partial derivatives of the same patch. The derivatives make
// little bright ribbons on the leeward side of each wave.
vec3 patch_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f*f*f*(10.+f*(6.*f-15.));
	float a = hash(i);
	float b = hash(i+vec2(1.,0.));
	float c = hash(i+vec2(0.,1.));
	float d = hash(i+1.);
	float k = a-b-c+d;
	return vec3(a + dot(s,vec2(b-a,c-a)) + k*s.x*s.y,
		30.*f*f*(1.-f)*(1.-f)*(vec2(b-a,c-a) + k*s.yx));
}

void fragment() {
	vec2 p = water_pos.xz;
	float t = TIME;
	vec3 view = normalize(CAMERA_POSITION_WORLD - water_pos);
	float footprint = max(length(dFdx(p)),length(dFdy(p)));

	vec3 eddy = patch_noise(p*.37 + vec2(-.13,.22)*t);
	vec2 flow = p + .35*eddy.yz + .16*sin(p.yx*.92 + vec2(t,-t)*.52);
	vec3 ridges = patch_noise(flow*vec2(.84,2.7) + vec2(.24,1.15)*t);
	mat2 turn = mat2(vec2(.87,.49),vec2(-.49,.87));
	vec3 ripples = patch_noise((turn*flow)*vec2(2.8,6.3) + vec2(.78,-2.3)*t);
	vec3 flecks = patch_noise((p + .023*ridges.yz)*vec2(8.,18.) + vec2(-1.7,3.4)*t);
	float medium = 1.-smoothstep(.05,.48,footprint);
	float fine = 1.-smoothstep(.018,.12,footprint);
	vec2 slope = swell_slope + .055*eddy.yz;
	slope += ridges.yz * vec2(.073,.126) * (1.-smoothstep(.2,1.,footprint));
	slope += (ripples.yz * turn) * .086 * medium + flecks.yz * .061 * fine;
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 reflection = reflect(-view,n);
	float fresnel = pow(1.-clamp(dot(view,n),0.,1.),4.);

	// A dark body colour shows through in troughs. The lee of the deck is
	// sheltered while the swell beyond catches light through its thin crests.
	float crest = smoothstep(-.26,.38,water_pos.y + 1.65 + .25*(eddy.x-.5));
	vec2 quay = abs(p+vec2(0.,1.))-vec2(7.1,8.);
	float shore = length(max(quay,vec2(0.)));
	float open_water = smoothstep(.0,3.6,shore);
	vec3 deep = mix(vec3(.001,.025,.053),vec3(.003,.188,.192),crest);
	deep *= (.38+.62*open_water) * (.75+.48*ridges.x);
	float horizon = exp(-6.*abs(reflection.y));
	vec3 sky = mix(vec3(.025,.16,.25), vec3(.33,.55,.51),horizon);
	vec3 sun = normalize(vec3(.46,.34,-1.));
	float light = max(0.,dot(reflection,sun));
	sky += vec3(.86,.33,.105)*pow(light,12.) * (.2+.8*horizon);
	vec3 color = mix(deep,sky,.09+.67*fresnel);
	color += vec3(.007,.105,.073)*crest*crest*open_water;

	// A broad amber path under the primary breaks into discrete glitter.
	float fire = .45*pow(light,62.) + 3.4*pow(light,460.) + 8.*pow(light,1900.);
	color += vec3(1.,.56,.23)*fire*(.18+.82*open_water);
	float curl = ridges.x + medium*.42*(ripples.x-.5) + fine*.26*(flecks.x-.5);
	float lace = abs(shore-1.2 + .47*sin(1.56*t + p.x*.8) + eddy.x + .53*(curl-.5));
	float wash = (1.-smoothstep(.025,.6,lace))*smoothstep(.28,.72,curl);
	float breakers = smoothstep(.84,1.1,curl + .24*(crest-.66))*medium;
	float foam = clamp(wash+.87*breakers,0.,1.);
	// Air pockets stretch out into strands around the vanishing wash.
	if (foam > .001 && fine > .001) {
		vec2 uv = turn*p + .037*ripples.yz + vec2(-.04,.14)*t;
		float air = patch_noise(uv*vec2(19.,31.)).x;
		float edge = smoothstep(.26,.44,foam+.64*(flecks.x-.5)+.5*(air-.5));
		foam = mix(foam, (.29+.71*edge)*sqrt(foam)*(.68+.35*air), fine);
	}
	color = mix(color,vec3(.55,.95,.83),foam);
	ALBEDO = color;
}
