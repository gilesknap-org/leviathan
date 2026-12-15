shader_type sky;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float descent;
uniform float clock;

float stars(vec2 p) {
	vec2 id = floor(p);
	float seed = fract(sin(dot(id,vec2(17.59,73.37)))*4293.);
	return smoothstep(.942,1.,seed)*exp(-length(fract(p)-vec2(.5))*20.);
}

void sky() {
	vec3 d = EYEDIR;
	vec2 p = d.xy/max(.25,abs(d.z));
	float dust = texture(cloud,d.xy*.49+.29*d.z).r;
	vec3 c = vec3(.002,.006,.019)+vec3(.02,.048,.082)*pow(dust,2.);
	c += vec3(.6,.81,1.)*(stars(p*54.)*3.+stars(p*126.)*.85);
	float band = abs(d.y-.19*d.x-.24+.064*dust);
	float filaments = texture(cloud,p*.25+vec2(.03,dust*.16)).r;
	c += mix(vec3(.015,.11,.16),vec3(.19,.095,.19),dust)*exp(-band*9.)*pow(filaments,1.8);
	vec3 axis = normalize(vec3(-.56,-.87,-1.));
	vec3 light = normalize(vec3(.86,.38,-.12));
	float r = .627+descent*.36;
	float dist = dot(axis,d);
	float h = dist*dist-1.+r*r;
	if(dist>0.) {
		c += vec3(.96,.38,.13)*exp(-abs(h)*48.)*.65;
		if(h>0.) {
			vec3 n = normalize(d*(dist-sqrt(h))-axis);
			float lat = n.y+.24*n.x;
			vec2 storm = vec2(n.x-.18,lat-.58);
			float vortex = exp(-24.*dot(storm,storm));
			lat += .26*vortex*sin(storm.x*15.+vortex*3.);
			vec2 uv = vec2(n.x*.23+clock*.0006,lat*.29);
			float curl = texture(cloud,uv).r;
			float veins = texture(cloud,uv*vec2(2.,8.)+.13*curl).r;
			float bands = texture(cloud,uv*vec2(.9,6.)+.05*curl+.018*veins).r;
			vec3 rock = mix(vec3(.035,.062,.125),vec3(.59,.15,.064),smoothstep(.25,.6,bands));
			rock = mix(rock,vec3(1.,.68,.32),smoothstep(.49,.8,bands+.17*veins));
			float day = smoothstep(-.24,.91,dot(n,light));
			c = rock*(.014+.76*day);
			c += vec3(.013,.045,.084)*(1.-day)*(.42+.85*veins);
			c *= .69+.42*texture(cloud,uv*vec2(7.,54.)+.27*bands).r;
			c += vec3(1.,.48,.14)*pow(1.-max(0.,dot(n,-d)),4.)*1.65;
		}
	}
	float sun = distance(d,normalize(vec3(.50,.19,-1.)));
	c += vec3(1.,.56,.28)*(.13/(.042+sun*6.)+6.*exp(-sun*70.));
	vec2 moon = (p-vec2(.412,.132))/.052;
	if(dot(moon,moon)<1. && d.z<0. && h<0.){
		vec3 normal = vec3(moon,sqrt(1.-dot(moon,moon)));
		float phase = max(0.,dot(normal,normalize(vec3(-.86,.36,-.38))));
		float mineral = texture(cloud,.27*moon).r;
		c = vec3(.006,.019,.031)+vec3(.76,.52,.21)*phase*(.43+mineral);
		c += vec3(.16,.41,.52)*pow(1.-normal.z,3.);
	}
	vec2 streak = d.xy*.45/(.35+abs(d.z))+vec2(clock*.011,clock*.043);
	float mist = texture(cloud,streak).r+.38*texture(cloud,streak*3.1).r;
	c = mix(c,vec3(.32,.082,.043)+vec3(.97,.49,.16)*mist,smoothstep(.42,1.,descent));
	COLOR = c;
}
