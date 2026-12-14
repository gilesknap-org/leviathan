shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

void fragment() {
	// UV is the offset from the heart of a pad. UV2.x is the runner's
	// signed cross-section, UV2.y distinguishes runners from pads.
	vec2 axis = UV2.y > .5 ? vec2(UV2.x, UV.x) : UV;
	float r = max(.001, length(axis));
	float dist = UV2.y > .5 ? abs(UV2.x) : r;
	float angle = atan(axis.y,axis.x + .00001);
	float rib = UV2.y > .5 ? axis.x : sin(8.*angle)*r*.125;
	float field = texture(grain,p*.094).r;
	float cell = texture(grain,p*.41 + .08*field).r;
	float pores = texture(grain,p*2.1).r;
	float vein = 1.-smoothstep(.012,.07+fwidth(rib),abs(rib));
	float branch = dist - .6*abs(rib) + .086*field + .047*cell;
	float pleat = sin(branch*38.);
	float thread = pow(max(0.,pleat),8.)*(1.-smoothstep(.02,.08,fwidth(branch)));
	float gold = smoothstep(.59,.8,cell)*smoothstep(.44,.69,field);
	float pool = texture(grain,.061*p + vec2(.008,-.003)*TIME).r;
	float dapple = smoothstep(.49,.66,pool+.12*field);
	float relief = .025*field+.006*cell+.001*pores+.009*vein+.002*thread;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	vec3 grad = a*dFdx(relief)+b*dFdy(relief);
	NORMAL = normalize(max(abs(det),.00000001)*NORMAL-sign(det)*grad);
	vec3 blue = vec3(.003,.026,.039);
	vec3 green = vec3(.019,.139,.104);
	vec3 skin = mix(blue,green,smoothstep(.01,.97,.74*field+.26*cell));
	skin *= .68+.44*pores+.41*vein+.16*thread;
	skin += vec3(.078,.046,.009)*gold;
	float shadow = UV2.y > .5 ? 1. : .48+.52*smoothstep(.64,1.46,r);
	ALBEDO = skin*(.57+.49*dapple)*shadow;
	EMISSION = skin*(.048+.25*dapple)+vec3(.017,.079,.052)*(vein+.25*thread);
	ROUGHNESS = .56+.36*pores;
	SPECULAR = .13;
}
