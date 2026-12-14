shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	float speck = texture(grain,p*.41).r;
	float pool = texture(grain,p*.07).r;
	vec2 q = p*vec2(.086,.21);
	float a = texture(grain,q+vec2(.014,.02)*TIME).r;
	float b = texture(grain,q*.64-vec2(.022,.012)*TIME).r;
	float light = 1.-smoothstep(.016,.17,abs(a+.63*b-.85));
	float groove = smoothstep(.46,.493,abs(fract(p.x)-.5));
	float polish = .76+.24*cos(2.094*floor(p.x));
	vec3 rock = mix(vec3(.011,.026,.058),vec3(.057,.13,.16),speck*pool);
	ALBEDO = rock*polish*(1.-groove*.72);
	float shaft = exp(-.089*p.x*p.x)*smoothstep(1.6,4.2,p.y);
	EMISSION = vec3(.013,.12,.15)*shaft*(.24+.51*light)*pool*polish;
	EMISSION += vec3(.033,.12,.16)*groove*.18;
	ROUGHNESS = .24+.45*speck;
	METALLIC = .21;
}
