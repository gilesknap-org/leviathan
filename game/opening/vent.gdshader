shader_type spatial;
render_mode cull_disabled, unshaded;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float pulse;
varying vec3 local;

void vertex() {
	local = VERTEX;
	float wave = sin(local.y * 3.0 + pulse * 2.2);
	VERTEX.xz *= 1.0 + .095 * wave * smoothstep(0., 1., -local.y);
}

void fragment() {
	float d = max(0., -local.y);
	vec2 st = vec2(UV.x*4.,d*.21);
	float f = texture(grain,st).r;
	float n = texture(grain,st*vec2(4.,1.)+f*.42).r;
	float ribs = .5+.5*cos(d*11.+f*4.+3.*sin(UV.x*18.85+d*.82));
	float light = pow(ribs,8.)*(.3+.7*n);
	float vein = pow(.5+.5*cos(UV.x*100.531+d*1.4+f*5.),16.);
	float surge = pow(.5+.5*sin(d*2.7-pulse*3.2),5.);
	vec3 shell = mix(vec3(.018,.028,.068),vec3(.26,.046,.04),n)*(.38+ribs);
	shell += vec3(.98,.38,.09)*light*(.46+.8*surge);
	shell += vec3(.06,.92,.84)*vein*(.22+surge)*(.4+n);
	ALBEDO = shell + vec3(.06,.72,.68)*smoothstep(6.,14.,d)*2.;
}
