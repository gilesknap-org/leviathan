shader_type spatial;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	vec4 v = fract(sin(dot(i,vec2(47.7,123.1))+vec4(0.,47.7,123.1,170.8))*13851.);
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y);
}

void fragment() {
	vec2 p = pos.xz;
	float burl = noise(p*.72) + .23*noise(p*2.1);
	vec2 d = p-vec2(sign(p.x)*4.3,0.);
	if (p.y < -7.) d = p+vec2(0.,14.);
	float ring = length(d);
	float cut = ring+.23*burl+.03*sin(4.*p.x+2.*p.y);
	float width = max(fwidth(cut),.001);
	float ray = atan(d.y,d.x)*3.8197;
	float split = abs(fract(ray+.07*burl)-.5)*ring;
	float joint = (1.-smoothstep(.006,.014+width,split)) * (1.-smoothstep(.03,.12,width));
	float grain = sin(cut*53.)*(1.-smoothstep(.02,.07,width));
	float pores = noise(p*67.)*(1.-smoothstep(.01,.04,width));
	float varnish = noise(p*6.)*.24+.38*burl+.09*grain+.12*pores;
	vec3 wood = mix(vec3(.022,.018,.033),vec3(.26,.103,.054),varnish);
	float trim = abs(fract(ring*.75)-.5);
	wood = mix(wood,vec3(.022,.093,.092),smoothstep(.456,.47,trim));
	ALBEDO = wood*(1.-.82*joint);
	ROUGHNESS = .66-.26*varnish;
	NORMAL = normalize(NORMAL+.06*vec3(grain,0.,pores));
}
