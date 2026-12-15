shader_type spatial;
render_mode unshaded;
uniform float clock;
uniform float signal_level;

// Phosphor glass. Distances are in units of the display height.
float line(float d, float width) {
	return 1. - smoothstep(width,width+max(fwidth(d),.001),abs(d));
}

void fragment(){
	vec2 p = (UV-.5)*vec2(2.65,1.);
	vec3 mint = vec3(.065,1.,.76);
	vec3 amber = vec3(1.,.42,.086);
	vec2 grid = abs(fract(p*10.+.5)-.5);
	vec3 c = vec3(.002,.018,.027) + mint*.043*line(min(grid.x,grid.y),.012);
	vec2 v = p-vec2(-.81,.0);
	float r = length(v);
	float angle = atan(v.y,v.x);
	float sweep = fract(angle/TAU-clock*.19);
	float scope = line(r-.375,.003)+.4*line(r-.247,.002)+.35*line(r-.12,.002);
	scope += .3*line(min(abs(v.x),abs(v.y)),.0015);
	scope += .72*line(r-.414,.018)*smoothstep(.83,.96,cos(angle*60.));
	c += mint*(scope*.64+.36*pow(1.-sweep,6.))*step(r,.44);
	vec2 contact = v-vec2(.13+.082*cos(clock*.46),-.14+.04*sin(clock*.93));
	c += amber*(exp(-64.*length(contact))*6.+line(length(contact)-.042,.002));
	float x = (p.x+.31)/1.48;
	if(x>0. && x<1.){
		float amp = .012;
		for(int i=0;i<3;i++){
			float d = x-(.18+.317*float(i));
			amp += (.08+.21*signal_level)*exp(-155.*d*d)*(1.-.19*float(i));
		}
		float phase = 144.*x + sin(37.*x-clock*4.) +clock*3.;
		float w = amp*(sin(phase)+.26*sin(phase*2.7));
		float beam = abs(p.y-w);
		c += mint*(line(beam,.003)*1.35+.44*exp(-47.*beam)+.24*line(p.y,.001));
		c += amber*line(abs(p.y)-.338,.011)*step(.4,fract(x*52.));
		c += mint*.71*line(abs(p.y)-.377,.002);
		c += amber*.68*line(x-fract(clock*.26),.001)*step(abs(p.y),.31);
	}
	c += vec3(.012,.043,.058)*smoothstep(.3,.5,-p.y);
	ALBEDO = c*(.94+.06*sin(p.y*640.));
}
