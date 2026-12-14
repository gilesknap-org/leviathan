shader_type spatial;
render_mode cull_disabled;
instance uniform float phase = 0.;
instance uniform vec4 tint : source_color = vec4(1.);
void vertex(){
	float flex = UV.x;
	float sweep = phase - 2.2*flex - .72*UV.y;
	VERTEX.y += .68*flex*sin(sweep);
	VERTEX.x *= 1.-.27*flex*abs(sin(sweep));
	NORMAL.x += sign(VERTEX.x)*flex*cos(sweep);
}
void fragment(){
	if (dot(NORMAL,VIEW)<0.) NORMAL = -NORMAL;
	float comb = .5+.5*cos(26.*UV.y+9.*UV.x);
	vec3 col = mix(COLOR.rgb,tint.rgb,UV.x*(.78-.4*comb));
	ALBEDO = col;
	EMISSION = col*(1.-COLOR.a)*1.65 + tint.rgb*UV.x*(.09+.32*comb);
	ROUGHNESS = .27;
}
