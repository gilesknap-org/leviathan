shader_type spatial;
// Threads knitted into something that carries: a shallow dish of rings and spokes, looser towards the rim.
// UV: x round 0..1, y 0 in the middle to 1 at the rim. CisternThreads' colours.
render_mode cull_disabled, shadows_disabled;
global uniform float pulse;
uniform vec3 blue : source_color = vec3(0.05, 0.42, 1.0);
uniform vec3 green : source_color = vec3(0.10, 1.0, 0.62);
uniform float mix_in = 0.5;
uniform float knit = 1.0;	// 0: come undone, 1: whole
uniform float afraid = 0.0;	// light has found it

void fragment() {
	float r = UV.y;
	float a = UV.x * 6.283185;
	float turn = r * 3.1;
	float spokes = 26.0;
	float s = max(pow(abs(cos((a + turn) * spokes * 0.5)), 10.0), pow(abs(cos((a - turn) * spokes * 0.5)), 10.0));
	float rings = pow(abs(cos(r * 3.14159 * 9.0 + sin(a * 7.0) * 0.5)), 8.0);
	float net = max(s * smoothstep(0.05, 0.3, r), rings);
	float rim = smoothstep(0.9, 0.97, r);
	float body = max(net, rim);
	// Coming undone, it goes from the middle outwards; the thinnest places are the first
	if (body < mix(1.05, 0.10 - 0.12 * (1.0 - r), knit)) discard;
	vec3 c = mix(blue, green, mix_in);
	ALBEDO = mix(vec3(0.05, 0.09, 0.10), c * 0.4, body);
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
	EMISSION = mix(c * (0.10 + body * (0.55 + 0.15 * pulse) + rim * 0.9), vec3(1.0, 0.75, 0.5) * body * 1.6, afraid * 0.7);
}
