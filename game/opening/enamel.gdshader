shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 paint : source_color;
uniform bool pilot;
uniform bool lens;
uniform bool panel;

void fragment() {
	vec3 base = pilot ? COLOR.rgb : paint;
	float patina = texture(grain,UV*vec2(4.,2.)).r;
	float fleck = texture(grain,UV*vec2(19.,13.)).r;
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float seam = 0.;
	if(panel) {
		float band = abs(fract(UV.y*8.+.5)-.5);
		float join = abs(fract(UV.x*16.+.5)-.5);
		seam = (1.-smoothstep(.003,.019,min(band,join)))*.54;
		base *= 1.-seam;
		base = mix(base,vec3(.71,.20,.035),1.-smoothstep(.014,.02,abs(UV.y-.43)));
	}
	ALBEDO = base*(.54+.64*patina+.21*fleck);
	ROUGHNESS = .24+.24*fleck+.15*seam;
	METALLIC = pilot ? .28 : .44;
	SPECULAR = .27;
	EMISSION = vec3(.035,.11,.125)*edge;
	if(pilot) EMISSION += base*(1.-COLOR.a)*1.55;
	if(lens){
		// Curved visor reflecting the canopy, its mullions and the console below.
		vec3 d = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec2 p = d.xy/(.45+abs(d.z));
		float horizon = p.y+.21*p.x+.13;
		float bars = smoothstep(.018,.045,abs(fract(p.x*1.34+.5)-.5));
		float sky = smoothstep(-.05,.07,horizon)*(1.-smoothstep(.09,.55,horizon));
		float strip = exp(-75.*abs(horizon+.18))*(.55+.45*sin(p.x*84.));
		EMISSION += vec3(.78,.32,.085)*sky*bars+vec3(.06,.55,.48)*strip;
		EMISSION += vec3(.04,.17,.23)*smoothstep(.09,.74,p.y);
		ROUGHNESS = .22;
		SPECULAR = .12;
	}
}
