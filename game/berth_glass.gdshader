shader_type spatial;
render_mode unshaded;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool lower;

void fragment() {
	vec2 p = (UV-.5)*vec2(2.,-2.);
	float r = length(p);
	if (r>1.) discard;
	float a = atan(p.y,p.x+.00001);
	float cut = abs(fract(a*(9./PI)+.5)-.5);
	float ripple = texture(grain,p*.54+vec2(.003,.013)*TIME).r;
	float cloud = texture(grain,p*.28-vec2(.004,.008)*TIME).r;
	float salt = texture(grain,p*3.5).r;
	float band = .5+.5*cos(48.*r+3.*cloud+1.3*sin(18.*a));
	float lead = 1.-smoothstep(.005,.018+fwidth(cut),cut);
	float wave = 1.-smoothstep(.0,.069,abs(ripple+.33*cloud-.68));
	// Deep colour near the projection, brighter water under the vault.
	float dusk = lower ? .099 : smoothstep(-.48,.49,p.y+.12*cloud);
	float lens = smoothstep(.38,.76,r);
	float facet = smoothstep(.16,.21,cut+.24*band);
	float halo = exp(-27.*abs(r-.84));
	vec3 glass = mix(vec3(.003,.024,.063),vec3(.008,.25,.41),lens);
	glass = mix(glass,vec3(.026,.63,.64),facet*.62*cloud);
	glass += vec3(.17,.34,.81)*smoothstep(.49,.83,salt)*band;
	glass += vec3(.13,.54,.49)*(.59*wave*wave+halo);
	glass *= (.37+cloud+.29*salt)*(1.-lead*.83);
	float shaft = texture(grain,vec2(.56*p.x+.27*p.y+.014*ripple,.05*p.y+.007*TIME)).r;
	glass += vec3(.16,.58,.83)*smoothstep(.47,.76,shaft)*(.31+.69*(1.-r));
	vec3 twilight = vec3(.003,.019,.041)*(.68+ripple+.27*band);
	ALBEDO = mix(twilight,glass,dusk*(.12+.88*smoothstep(.14,.65,r)));
}
