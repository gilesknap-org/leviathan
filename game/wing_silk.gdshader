shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

// One continuous pleated skin. The dark cast on the cliff is a second
// impression of the same surface, including the cutouts between primaries.
uniform bool shadow = false;
uniform float fill = 0.;
uniform float recoil = 0.;
uniform float beating = 0.;

void vertex() {
	float u = abs(VERTEX.x);
	float v = UV.y;
	float fan = u * 9. - .46 * v;
	float phase = 2.15 * TIME - 3. * u;
	float chord = sqrt(max(0.,1.-u*u)) * (.91+.31*sin(3.14*u));
	float flute = pow(.5+.5*cos(6.283*fan), 3.);
	VERTEX.y = .21 + 1.27*u*u + .41*sin(u*5.8)
		+ chord * (.6 - 1.61*v + .08*flute - .52*flute*v*v)
		+ .18*u*sin(phase) + .08*v*sin(phase*2.+v*5.)
		+ u*u*(beating*sin(phase*2.) - recoil);
	VERTEX.z = 1.22*v*chord + .73*u*u - .63*fill*sin(3.14*v)
		+ .22*v*sin(phase+v*3.);
}

float thread(float p) {
	float w = max(.003,fwidth(p));
	return (1.-smoothstep(.01,.012+w,abs(fract(p+.5)-.5)))*min(1.,.07/w);
}

void fragment() {
	float u = abs(UV.x*2.-1.);
	float v = UV.y;
	float fan = u*9.-.46*v;
	float rib = thread(fan);
	float silk = thread(fan*8.+.2*sin(v*9.+u*13.));
	float cross = thread(v*22.+.63*sin(fan*6.283));
	float rim = 1.-smoothstep(.012,.038,min(v,1.-v));
	float pulse = pow(.5+.5*cos(15.*u+4.*v+TIME*3.),6.);
	float pearl = thread(fan*2.)*thread(12.*v-1.2*sin(u*6.));
	float fringe = smoothstep(.12,.96,u);
	float blush = 1.-smoothstep(.0,.52,abs(v-.42)+.16*sin(13.*u+4.*v));
	vec3 ink = mix(vec3(.016,.008,.054),vec3(.011,.22,.36),fringe);
	vec3 vein = vec3(.18,1.54,1.46);
	vec3 fire = vec3(1.86,.46,.12);
	vec3 c = ink + fire*blush*(.2+.24*fill) + vein*(silk*.19+cross*.073);
	c += mix(fire,vein,fringe)*rib*(.52+pulse*1.9)+vein*(rim+pearl*2.);
	float opacity = .54+.2*blush+.21*fill+.25*silk+rim+rib;
	if (shadow) {
		vec3 edge = mix(vec3(2.,.45,.1),vec3(.54,2.1,1.55),fill);
		c = vec3(.016,.023,.07)+edge*(rim+rib*.22+.34*pulse*fill);
		opacity = .87;
	}
	ALBEDO = c;
	ALPHA = min(1.,opacity);
}
