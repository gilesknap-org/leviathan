shader_type spatial;
// Bulbs, neon, lava. `lit` per instance dims or flashes; `chase` sends light running along.
render_mode blend_mix, cull_back;
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 4.0;
instance uniform float lit = 1.0;
instance uniform float chase = 0.0;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float run = mix(1.0, 0.25 + 0.75 * step(0.5, fract((wpos.x + wpos.y + wpos.z) * 0.8 - TIME * 1.4)), chase);
	ALBEDO = mix(tint * 0.35, tint, 0.3);
	EMISSION = tint * energy * lit * run;
	ROUGHNESS = 0.25;
}
