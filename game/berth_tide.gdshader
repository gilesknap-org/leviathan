shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	vec2 q = p*vec2(.11,.36);
	float a = texture(grain,q+vec2(.031,.014)*TIME).r;
	float b = texture(grain,q*1.76-vec2(.023,.034)*TIME).r;
	float c = texture(grain,q*3.71 + .07*a).r;
	float gloss = a*.021+b*.008+c*.003;
	vec3 n = NORMAL;
	vec3 grad_a = cross(dFdy(VERTEX),n);
	vec3 grad_b = cross(n,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),grad_a);
	NORMAL = normalize(max(abs(det),.000001)*n-sign(det)*(grad_a*dFdx(gloss)+grad_b*dFdy(gloss)));
	float pools = smoothstep(.28,.77,a*b+.49*c);
	float foam = pow(1.-smoothstep(.0,.13,abs(a+.46*b-.66)),2.);
	float bank = smoothstep(.12,1.1,-p.y);
	float amber = pow(max(0.,cos(p.x*2.8+3.7*b+1.3*c)),6.);
	vec3 teal = mix(vec3(.002,.043,.079),vec3(.028,.52,.56),pools);
	ALBEDO = teal;
	EMISSION = teal*.29+vec3(.026,.31,.43)*foam*(.23+pools);
	EMISSION += vec3(.94,.41,.082)*amber*(.08+.74*bank);
	METALLIC = .36;
	ROUGHNESS = .24+.27*c;
}
