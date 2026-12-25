shader_type spatial;
// Turf, moss and dyed felt. Broad patches of two greens, then tufts, then blades, so there is something to see from
// across the room and from a hand's breadth away.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
global uniform vec3 gloom;

uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 low : source_color = vec3(0.1, 0.15, 0.06);
uniform vec3 high : source_color = vec3(0.35, 0.4, 0.2);
// Patches to the metre
uniform float scale = 0.42;
uniform float blades : hint_range(0.0, 1.0) = 1.0;

varying vec3 spos;
varying vec3 snormal;

void vertex() {
	spos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	snormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

Planes turned(Planes p, float a) {
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	p.uv_a = r * p.uv_a; p.uv_b = r * p.uv_b;
	p.dxa = r * p.dxa; p.dya = r * p.dya; p.dxb = r * p.dxb; p.dyb = r * p.dyb;
	return p;
}

void fragment() {
	vec3 n = normalize(snormal);
	Planes pl = planes(spos, n, dFdx(spos), dFdy(spos));
	vec4 patches = sample_noise(noise, pl, scale * 0.34);
	// Each size laid twice, turned against itself, or the picture's own weave shows as squares
	Planes tl = turned(pl, 0.62);
	Planes tr = turned(pl, 2.15);
	vec4 tufts = mix(sample_noise(noise, tl, scale * 2.6), sample_noise(noise, tr, scale * 1.7), smoothstep(0.35, 0.65, patches.w));
	vec4 fine = sample_noise(noise, tr, scale * 9.7) * 0.5 + sample_noise(noise, tl, scale * 6.1) * 0.5;
	fine = clamp((fine - 0.5) * 1.5 + 0.5, 0.0, 1.0);
	float t = smoothstep(0.3, 0.72, patches.x * 0.45 + tufts.y * 0.35 + fine.x * 0.2);
	vec3 base = mix(low, high, t);
	// Dry straw in places, and dark between the tufts
	base = mix(base, high * vec3(1.35, 1.12, 0.75), smoothstep(0.58, 0.8, patches.z * 0.7 + fine.y * 0.3) * 0.5);
	float deep = smoothstep(0.62, 0.3, tufts.x * 0.5 + fine.z * 0.5);
	base *= 1.0 - 0.5 * deep * blades;
	vec3 bend = vec3(fine.x - 0.5, 0.0, fine.y - 0.5) * 1.1 + vec3(tufts.x - 0.5, 0.0, tufts.y - 0.5) * 0.7;
	vec3 wn = normalize(n + (bend - n * dot(bend, n)) * blades);
	ALBEDO = base;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
	BACKLIGHT = base * 0.25 * blades;
	EMISSION = gloom * 0.7 * base * (0.75 + 0.35 * wn.y);
	AO = 1.0 - 0.45 * deep * blades; AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
