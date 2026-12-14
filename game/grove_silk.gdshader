shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform float wind = 0.;
uniform float scale = 1.;
varying float light;

void vertex() {
	float wave = VERTEX.x*.87+VERTEX.z*.53+TIME*1.17;
	VERTEX.xz += vec2(.68*sin(wave),.43*cos(wave*.61))*wind*UV.y*UV.y;
	VERTEX.y += .38*sin(wave+UV.y*3.)*wind*UV.y;
	light = .5+.5*sin(wave*.52);
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float u = abs(UV.x);
	float t = UV.y;
	float fleck = texture(grain,UV*vec2(.26,.74)*scale).r;
	float dust = texture(grain,UV*vec2(1.4,3.9)*scale).r;
	float rib = 1.-smoothstep(.004,.036+fwidth(u),u);
	float fold = (t-.22*u+.061*u*u+.019*fleck)*69.;
	float fibre = .5+.5*cos(fold);
	float vein = pow(fibre,9.)*(1.-smoothstep(.6,2.6,fwidth(fold)));
	float edge = smoothstep(.83,1.,u);
	float fuzz = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 tip = mix(tint.rgb,vec3(1.,.61,.13),.26*t*t);
	vec3 hue = mix(tint.rgb*vec3(.27,.088,.24),tip,smoothstep(.0,.87,t));
	hue *= .46+.61*fleck+.4*dust+.17*fibre;
	ALBEDO = hue;
	ROUGHNESS = .39+.28*dust;
	EMISSION = hue*(.12+.54*light+.43*fuzz);
	EMISSION += tip*(.37*edge+.7*rib+.22*vein)*(.23+t);
	EMISSION += vec3(1.,.64,.24)*(.28*fuzz+.17*edge+smoothstep(.76,.85,dust))*(.1+t*t);
}
