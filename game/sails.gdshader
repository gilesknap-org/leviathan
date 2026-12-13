shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform float beat;
void vertex() {
	float u = UV.x;
	float v = UV.y;
	float phase = beat - u*2.45 - v*1.45 - VERTEX.z*.24;
	VERTEX.y += u*(.38+2.13*sin(phase))+.16*v*u*sin(phase*3.+v*8.);
	VERTEX.z += u*.36*cos(phase);
}
float thread(float p) {
	float d = abs(fract(p+.5)-.5);
	float w = clamp(fwidth(p),.006,.5);
	return (1.-smoothstep(.014,.014+w,d))*min(1.,.066/w);
}
void fragment() {
	float u = UV.x;
	float v = UV.y;
	float cord = u*(1.-.17*v)+.028*sin(4.*v+u*6.);
	float vein = thread(cord*19.) + .28*thread(cord*95.);
	float fringe = smoothstep(.959,1.,v)+1.-smoothstep(.0,.028,v);
	float wave = pow(.5+.5*cos(13.*u+v*3.-beat*2.),5.);
	float gleam = thread(v*9.+sin(13.*u)*.44)*thread(cord*39.);
	float eye = length((UV-vec2(.64,.42))*vec2(1.75,1.));
	float gold = (1.-smoothstep(.018,.045,abs(eye-.137))) + 1.-smoothstep(.04,.068,eye);
	vec3 ink = mix(vec3(.002,.009,.039),vec3(.018,.24,.32),smoothstep(.1,.93,u));
	vec3 light = vec3(.018,2.81,2.35)*(fringe+vein*(.33+wave)+gleam*2.);
	ALBEDO = mix(ink + light,vec3(2.4,.41,.048),gold);
	ALPHA = clamp(.68-.51*v+fringe+gold+vein*.60,.19,1.);
}
