shader_type spatial;
render_mode cull_disabled;
uniform bool ribbon = false;
uniform vec3 dye : source_color;

void vertex() {
	float t = UV.y;
	vec3 p = MODEL_MATRIX[3].xyz;
	float gust = p.x*.76+p.z*.18-TIME*3.;
	if (ribbon) {
		VERTEX.x = t;
		VERTEX.y = (UV.x-.5)*(1.-.48*t) + t*(.42*sin(gust+10.*t)+.2*cos(gust*1.73+18.*t));
		VERTEX.z = t*.05*cos(gust+13.*t);
	} else {
		VERTEX.x = (UV.x-.5)*sin(3.14159*t);
		VERTEX.y = t;
		VERTEX.z = abs(VERTEX.x)*.38+t*t*(.32*sin(gust)+.19*sin(gust*1.48));
	}
}

void fragment() {
	float u = abs(UV.x-.5);
	float t = UV.y;
	float seam = ribbon ? smoothstep(.395,.41,u) : 1.-smoothstep(.007,.026,u);
	float barb = ribbon ? float(fract(t*52.)<.42 && u>.33 && u<.35) :
		.35*pow(abs(cos((t-.36*u)*28.)),16.);
	vec3 c = mix(dye*.35,dye*1.44,t)+vec3(.81,.33,.06)*(seam+.42*barb);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c;
	EMISSION = c*(ribbon ? .19 : .09+.14*t);
	ROUGHNESS = .67;
}
