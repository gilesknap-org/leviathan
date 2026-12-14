shader_type spatial;
render_mode cull_disabled, unshaded;
varying vec3 p;

void vertex() {
	p = VERTEX;
	float beat = TIME*3.4 + 1.6*MODEL_MATRIX[3].y - 4.6*p.x;
	float tail = smoothstep(.04,.87,-p.x);
	VERTEX.z += .19*tail*sin(beat);
	VERTEX.y += .064*tail*cos(beat);
	VERTEX.y += .38*abs(p.z)*sin(beat*.61)*smoothstep(.17,.34,abs(p.z));
}

void fragment() {
	float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float ray = pow(.5+.5*sin(42.*UV.y+UV.x*7.),5.);
	vec3 silver = vec3(.046,.47,.67);
	vec3 blue = vec3(.012,.076,.19);
	vec3 skin = mix(silver,blue,smoothstep(-.074,.16,p.y));
	float stripe = exp(-1220.*pow(abs(p.y-.074-.031*sin(p.x*8.)),2.));
	float spots = smoothstep(.41,.83,cos(61.*p.x));
	float eye = distance(p.xy,vec2(.36,.072));
	skin += vec3(1.,.68,.23)*stripe*spots;
	skin = mix(skin,vec3(.004,.013,.029),1.-smoothstep(.021,.026,eye));
	skin += vec3(.96,.76,.39)*(1.-smoothstep(.027,.032,eye))*smoothstep(.018,.024,eye);
	if (UV.x>1.) skin = mix(blue,silver,.4*ray+.4*UV.y);
	ALBEDO = skin+vec3(.18,.66,.88)*rim;
}
