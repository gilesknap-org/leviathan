shader_type spatial;
// Things that grow where she is well: dark wet skin that carries light to its tips. Vertex colour: R how near the tip.
render_mode diffuse_burley, specular_schlick_ggx;
global uniform vec3 gloom;
global uniform float pulse;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 base : source_color = vec3(0.10, 0.20, 0.20);
uniform vec3 light : source_color = vec3(0.2, 0.9, 0.75);
uniform float energy = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// It leans on the air a little, more at the tips
	VERTEX.xz += vec2(sin(TIME * 0.7 + wpos.x * 0.6 + wpos.y), cos(TIME * 0.55 + wpos.z * 0.6)) * 0.035 * COLOR.r;
}

void fragment() {
	float tip = COLOR.r, spot = texture(noise, wpos.xy * 0.9 + wpos.z * 0.7).x;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 skin = mix(base * mix(0.25, 1.1, spot), light * 0.40 + base * 0.4, tip * 0.6);
	// Light runs out along it, slowly, one after another
	float run = 0.55 + 0.45 * sin(TIME * 0.9 - wpos.y * 1.4 + wpos.x * 0.35 + wpos.z * 0.2);
	ALBEDO = skin; ROUGHNESS = mix(0.45, 0.2, spot); SPECULAR = 0.5; SSS_STRENGTH = 0.4;
	EMISSION = gloom * skin * (0.4 + 0.6 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0)) + light * energy * (0.012 + 0.07 * rim * (0.3 + tip) + tip * tip * tip * (0.25 + 0.75 * run) + 0.10 * pulse * tip);
}
