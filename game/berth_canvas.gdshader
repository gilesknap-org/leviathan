shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool replay;

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float warp = texture(grain,UV*vec2(1.7,.24)).r;
	float weft = texture(grain,UV*vec2(.24,1.72)).r;
	float seam = min(min(UV.x,1.-UV.x),UV.y);
	float trim = 1.-smoothstep(.027,.039,seam);
	float stripe = 1.-smoothstep(.021,.035,abs(UV.y-.31));
	float stamp = length((UV-vec2(.44,.54))*vec2(.64,1.));
	float emblem = 1.-smoothstep(.009,.014,abs(stamp-.102));
	vec3 cloth = vec3(.86,.063,.012)*(.44+.53*warp+.34*weft);
	vec3 linen = mix(cloth,vec3(1.,.69,.28),max(max(emblem,trim),stripe));
	ALBEDO = linen;
	EMISSION = linen * (replay ? 1.45 : .21);
	ROUGHNESS = .69;
}
