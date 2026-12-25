shader_type spatial;
// The thin wall: skin like paper with a lamp behind it, and in front of the lamp something very large that beats, slowly.
render_mode cull_disabled, diffuse_burley;
#include "garden.gdshaderinc"
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float open = 0.0;           // drawn back like a curtain, 0 to 1
varying vec2 at;                    // -1 to 1 over the opening

void vertex() {
	at = UV;
	float r = length(UV);
	VERTEX += NORMAL * (0.30 * breath + 0.35 * pulse) * (1.0 - r * r) * (1.0 - open);
}

void fragment() {
	float r = length(at), a = atan(at.y, at.x);
	float hole = open * (1.05 + 0.10 * sin(a * 7.0) + 0.06 * sin(a * 13.0));
	if (r < hole) discard;
	vec4 n = texture(noise, at * 0.6), v = texture(veins, at * 0.42), v2 = texture(veins, at * 1.3 + 0.3);
	// The heart behind it: a slow lopsided mass, larger on the beat, soft at the edge because it is far away
	float beat = pulse * 0.10 + breath * 0.02;
	vec2 q = (at - vec2(0.10, -0.04)) * mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94));
	q.x += 0.16 * q.y * q.y; q /= vec2(0.52, 0.70) * (1.0 + beat);
	float mass = length(q) + 0.10 * sin(atan(q.y, q.x) * 3.0 + 0.6);
	float shadow = smoothstep(1.25, 0.55, mass);
	vec2 k = at - vec2(-0.05, 0.62); shadow = max(shadow, 0.8 * smoothstep(0.24, 0.10, abs(k.x + 0.3 * k.y * k.y)) * smoothstep(-0.3, 0.1, k.y));      // the great vessel over it
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(1.0, 0.30, 0.18), smoothstep(0.1, 1.0, r));
	vec3 lit = warm * (1.25 + 0.9 * pulse) * (0.75 + 0.5 * n.x) * smoothstep(1.35, 0.35, r);
	lit = mix(lit, vec3(0.42, 0.035, 0.05) * (0.7 + 1.2 * pulse), shadow * 0.94);
	lit *= 1.0 - 0.62 * v.r - 0.28 * v2.g;
	float hem = smoothstep(0.10, 0.0, r - hole) * step(0.001, open);
	ALBEDO = mix(vec3(0.20, 0.10, 0.07), vec3(0.06, 0.015, 0.02), max(v.r, shadow)); ROUGHNESS = 0.35;     // it shines by what is behind it
	EMISSION = lit + warm * hem * 2.0 + gloom * 0.05;
	NORMAL = normalize(NORMAL + vec3((v.b - 0.5) * 0.5, (v2.b - 0.5) * 0.4, 0.0));
}
