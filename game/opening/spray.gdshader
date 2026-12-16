shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

// Carry the light at the foot of the shaft across the change of scenery.
void fragment() {
	vec2 p = (UV-.5)*vec2(1.7778,1.);
	float r = max(length(p),.001);
	vec2 ray = p/r;
	float t = TIME*.55;
	float foam = texture(grain,ray*.41 + vec2(.15*r-t,.07*r)).r;
	float dust = texture(grain,ray*1.3 + vec2(.08*r,.26*r-t)).r;
	float trail = pow(smoothstep(.27,.88,dust),4.);
	float body = smoothstep(.0,.94,r+.33*(foam-.5));
	vec3 light = mix(vec3(.88,1.,.93),vec3(.018,.24,.32),body);
	light += vec3(.10,.32,.24)*(foam-.4) + vec3(.68,.44,.20)*trail*body;
	COLOR = vec4(light, smoothstep(.0,1.,COLOR.a+COLOR.a*(1.-COLOR.a)*(.5-r)*2.));
}
