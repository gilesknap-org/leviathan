shader_type spatial;
// Walls and ground of the Garden: the Fever's tissue as it ought to be. Vertex colour as there: R wet, G living (0 cut and burnt),
// B infected, A up to 0.72 openness, above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "garden.gdshaderinc"
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D tissue : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.13;
uniform vec3 ivory : source_color = vec3(0.93, 0.84, 0.74);
uniform float glow = 1.0;
uniform float breathe = 0.10;
varying vec3 wpos;
varying vec3 wnormal;
varying vec3 tint;
varying vec3 other;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = hue(wpos);
	other = hue(wpos + vec3(17.0, 9.0, -19.0));
	float wall = COLOR.g * smoothstep(0.75, 0.35, wnormal.y);
	VERTEX += NORMAL * wall * breathe * (breath * (0.8 + 0.2 * sin(dot(wpos, vec3(0.11, 0.07, 0.09)))) + pulse * 0.3);
}

void fragment() {
	vec3 n = normalize(wnormal);
	Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos));
	vec4 macro = sample_noise(noise, pl, 0.017), mid = sample_noise(noise, pl, 0.11);
	vec2 warp = (macro.xy - 0.5) * 0.40 + (mid.zw - 0.5) * 0.04;
	Planes w = pl; w.uv_a += warp / scale * 0.12; w.uv_b += warp / scale * 0.12;
	float ground = smoothstep(0.55, 0.85, n.y);
	vec2 rh; vec3 wn = sample_nrh(tissue, w, scale, n, mix(1.0, 0.45, ground), rh);
	vec2 rh2; vec3 fine = sample_nrh(tissue, w, scale * 3.7, n, 0.45, rh2);
	wn = normalize(wn + (fine - n) * 0.6);
	vec4 v = sample_noise(veins, w, scale), v2 = sample_noise(veins, w, scale * 3.7);
	float open = min(COLOR.a / 0.72, 1.0), edge = max(COLOR.a - 0.72, 0.0) / 0.28;
	float facing = clamp(dot(wn, normalize(CAMERA_POSITION_WORLD - wpos)), 0.0, 1.0);
	vec2 mend = whole(wpos, mid.y);
	float live = max(smoothstep(0.3, 0.7, COLOR.g + (mid.z - 0.5) * 0.4), mend.x);

	// Two neighbouring colours in broad clouds, and ivory where cartilage stands proud
	float cloud = smoothstep(0.40, 0.62, macro.y * 0.7 + mid.x * 0.3);
	vec3 bloom = mix(tint, other, cloud * 0.8);
	float swell = mix(v.b * 0.6 + v2.b * 0.35, 0.45 + 0.3 * mid.x, ground * 0.7);
	vec3 shade = mix(vec3(0.20, 0.10, 0.17), bloom * 0.35, 0.55), skin = mix(vec3(0.60, 0.42, 0.46), bloom, 0.42);
	vec3 c = mix(shade, skin, smoothstep(0.15, 0.95, swell) * mix(0.65, 1.0, macro.x));
	float cartilage = max(edge, smoothstep(0.56, 0.70, macro.y * 0.75 + mid.w * 0.25) * smoothstep(0.35, 0.8, swell) * 0.7 * (1.0 - ground));
	c = mix(c, ivory * mix(0.75, 1.05, rh.y), cartilage * 0.85);
	// Underfoot: a nap like velvet, pale where many feet have gone, freckled with tiny cups
	float worn = smoothstep(0.55, 0.72, mid.y * 0.6 + macro.z * 0.4), cups = smoothstep(0.62, 0.80, v2.b) * smoothstep(0.45, 0.6, mid.w);
	vec3 nap = mix(mix(bloom * 0.42, bloom * 0.80, rh2.y), ivory * mix(vec3(0.72), bloom, 0.25), worn * 0.45) + bloom * cups * 0.35;
	c = mix(c, nap, ground * 0.85);
	float net = clamp(v.r * 0.7 * smoothstep(0.38, 0.6, mid.w) + v2.g * 0.30, 0.0, 1.0) * (1.0 - 0.75 * ground);

	// Light from inside: everywhere a little, stronger in broad patches, and running along the vessels with the beat
	float patch_ = smoothstep(0.42, 0.66, macro.z * 0.65 + mid.z * 0.35);
	float thin = (0.30 + 0.70 * facing) * (0.35 + 0.65 * v.b) * (1.0 - 0.7 * cartilage);
	vec3 e = mix(bloom * bloom, bloom, 0.45) * (0.10 + 0.55 * patch_) * thin * mix(1.0, 0.30, ground);
	float run = fract((wpos.x + wpos.y * 0.7 + wpos.z) * 0.035 - TIME / 9.0);
	e += mix(bloom, vec3(1.0, 0.86, 0.66), 0.35) * net * (0.16 + 0.85 * pow(run, 7.0));
	e += bloom * cups * ground * 0.28;
	e *= glow * (0.85 + 0.25 * breath + 0.20 * pulse) * mix(0.55, 1.0, open);

	float rough = mix(mix(rh.x, 0.40, 0.4), 0.16, COLOR.r * 0.6);
	rough = mix(rough, mix(0.22, 0.72, smoothstep(0.30, 0.55, mid.y)), ground);
	if (live < 0.99) {
		// Cut by the drill: scorched, still raw in places
		float raw = smoothstep(0.52, 0.70, mid.y * 0.5 + macro.x * 0.5);
		vec3 burnt = mix(vec3(0.07, 0.045, 0.045), vec3(0.20, 0.13, 0.12), rh2.y) + vec3(0.10, 0.10, 0.09) * edge;
		burnt = mix(burnt, vec3(0.46, 0.09, 0.09) * (0.5 + swell), raw);
		c = mix(burnt, c, live); e = mix(vec3(0.20, 0.022, 0.018) * raw * (0.5 + pulse), e, live); rough = mix(mix(0.62, 0.2, raw), rough, live);
	}
	e += bloom * ringing(wpos) * 1.6 + mix(bloom, vec3(1.0), 0.5) * mend.y * 2.2;

	ALBEDO = c * mix(0.55, 1.0, smoothstep(0.1, 0.9, open)); ROUGHNESS = clamp(rough, 0.05, 1.0); SPECULAR = 0.5;
	SSS_STRENGTH = 0.4 * live;
	float top = clamp(dot(wn, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0), back = pow(clamp(1.0 - facing, 0.0, 1.0), 3.0);
	e += gloom * open * (c * (0.30 + 1.3 * top * top) + other * 0.22 * back);
	EMISSION = min(max(e, vec3(0.0)), vec3(6.0));
	AO = open * mix(0.75, 1.0, rh.y); AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
