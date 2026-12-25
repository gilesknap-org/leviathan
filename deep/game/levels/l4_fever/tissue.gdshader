shader_type spatial;
// The walls. Vertex colour: R wet, G living (0 is cut and burnt), B infected, A up to 0.72 openness, above that how proud an edge stands.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "fever.gdshaderinc"
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D tissue : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.13;
uniform float relief = 1.0;
uniform vec3 ivory : source_color = vec3(0.68, 0.58, 0.50);
uniform vec3 rose : source_color = vec3(0.46, 0.17, 0.20);
uniform vec3 deep : source_color = vec3(0.15, 0.045, 0.095);
uniform vec3 blood_line : source_color = vec3(0.10, 0.05, 0.16);
uniform float glow = 0.95;
uniform float breathe = 0.10;
varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float wall = COLOR.g * smoothstep(0.75, 0.35, wnormal.y);
	float phase = sin(dot(wpos, vec3(0.11, 0.07, 0.09)));
	VERTEX += NORMAL * wall * breathe * (breath * (0.8 + 0.2 * phase) + pulse * 0.3);
}

void fragment() {
	vec3 n = normalize(wnormal);
	vec3 dx = dFdx(wpos), dy = dFdy(wpos);
	Planes pl = planes(wpos, n, dx, dy);
	vec4 macro = sample_noise(noise, pl, 0.017), mid = sample_noise(noise, pl, 0.11);
	// Bend the vessels so that their tiling never shows
	vec2 warp = (macro.xy - 0.5) * 0.40 + (mid.zw - 0.5) * 0.04;
	Planes w = pl; w.uv_a += warp / scale * 0.12; w.uv_b += warp / scale * 0.12;
	vec2 rh; vec3 wn = sample_nrh(tissue, w, scale, n, relief, rh);
	vec2 rh2; vec3 fine = sample_nrh(tissue, w, scale * 3.7, n, relief * 0.55, rh2);
	wn = normalize(wn + (fine - n) * 0.6);
	vec4 v = sample_noise(veins, w, scale), v2 = sample_noise(veins, w, scale * 3.7);
	float open = min(COLOR.a / 0.72, 1.0), edge = max(COLOR.a - 0.72, 0.0) / 0.28;
	float ground = smoothstep(0.55, 0.85, n.y);
	float facing = clamp(dot(wn, normalize(CAMERA_POSITION_WORLD - wpos)), 0.0, 1.0);

	vec2 ill = sickness(wpos, smoothstep(0.25, 0.65, COLOR.b + (mid.x - 0.5) * 0.7), mid.y);
	float sick = ill.x, live = smoothstep(0.3, 0.7, COLOR.g + (mid.z - 0.5) * 0.4);

	// Values first: plum hollows, wine swellings, and ivory only where cartilage stands proud
	float place = smoothstep(0.38, 0.62, macro.z);                // changes over a dozen metres: smooth muscle or cobbled
	float swell = mix(v.b * 0.30 + mid.x * 0.45, v.b * 0.6 + v2.b * 0.35, place * 0.8);
	swell = mix(swell, 0.40 + 0.25 * mid.x, ground * 0.8);
	vec3 c = mix(deep, rose, smoothstep(0.25, 0.95, swell) * mix(0.45, 1.0, macro.x));
	float cartilage = max(edge, smoothstep(0.60, 0.72, macro.y * 0.75 + mid.w * 0.25) * smoothstep(0.35, 0.8, swell) * 0.55 * (1.0 - ground));
	// Where a light stands behind the skin: placed by dress.py, brightest in the middle, gone at its reach
	float behind = lantern(wpos + (vec3(mid.x, mid.y, mid.z) - 0.5) * 3.4) * open * mix(1.0, 0.25, ground);
	// One large vessel here and there; fine capillaries only where the light shows them; nothing underfoot
	float net = clamp(v.r * 0.55 * smoothstep(0.40, 0.60, mid.w) + v2.g * 0.45 * behind, 0.0, 1.0) * (1.0 - ground);
	c = mix(c, blood_line, net * 0.85);
	c = mix(c, ivory * mix(0.75, 1.1, rh.y), cartilage * 0.85);
	c *= mix(1.0, 0.85, ground);
	float film = COLOR.r * (0.5 + 0.5 * mid.y);
	float rough = mix(mix(rh.x, 0.32, 0.4), 0.14, film * 0.8);
	rough = mix(rough, mix(0.08, 0.36, smoothstep(0.38, 0.62, mid.y)), ground);      // standing wet, dry between
	// Vessels and cartilage stand dark in front of it; the skin is thickest at the folds
	float skin = behind * (1.0 - 0.88 * v.r) * (1.0 - 0.45 * v2.g) * (0.80 + 0.20 * v.b) * (1.0 - 0.75 * cartilage) * (0.35 + 0.65 * facing);
	vec3 through = inner_light(wpos, 0.5);
	vec3 e = mix(through * through * 0.55, through * vec3(1.0, 1.35, 1.25), behind * behind) * skin * glow * (0.85 + 0.30 * breath + 0.22 * pulse);
	// The beat runs along the great vessels
	float run = fract((wpos.x + wpos.y * 0.7 + wpos.z) * 0.035 - TIME / 9.0);
	e += through * v.r * pow(run, 9.0) * 0.5 * open * (1.0 - ground);

	if (sick > 0.01) {
		// Black-violet skin; the amber sits on it in crusts that burn from inside, not in lines all over
		float crust = smoothstep(0.54, 0.68, mid.x * 0.6 + macro.x * 0.25 + rh.y * 0.2 - 0.03), core = smoothstep(0.70, 0.86, mid.x * 0.6 + macro.x * 0.25 + rh.y * 0.2 - 0.03);
		vec3 bad = mix(vec3(0.024, 0.011, 0.028), vec3(0.130, 0.066, 0.098), swell) * (0.6 + 0.8 * mid.w) * mix(1.0, 0.75, ground);
		bad = mix(bad, vec3(0.30, 0.135, 0.035), crust * 0.8);
		float cracks = pow(clamp(1.0 - v2.b, 0.0, 1.0), 6.0) * crust + pow(clamp(1.0 - v.b, 0.0, 1.0), 8.0) * smoothstep(0.56, 0.70, macro.y) * 0.5;
		vec3 fire = HOT * (cracks * 1.7 + core * 1.1 * facing + crust * 0.10) * (0.7 + 0.6 * pulse) * open * (1.0 - 0.7 * ground);
		c = mix(c, bad, sick); e = mix(e, fire, sick); rough = mix(rough, mix(0.13, 0.34, crust), sick);
	}
	if (live < 0.99) {
		float raw = smoothstep(0.52, 0.70, mid.y * 0.5 + macro.x * 0.5);
		vec3 burnt = mix(vec3(0.045, 0.026, 0.022), vec3(0.13, 0.075, 0.06), rh2.y) + vec3(0.10, 0.10, 0.09) * edge;
		burnt = mix(burnt, vec3(0.34, 0.045, 0.04) * (0.5 + swell), raw);
		c = mix(burnt, c, live); e *= live; rough = mix(mix(0.62, 0.2, raw), rough, live);
	}
	e += CURE * ill.y * (0.6 + 1.6 * v.g + swell);
	c *= mix(0.35, 1.0, smoothstep(0.1, 0.9, open));

	ALBEDO = c; ROUGHNESS = clamp(rough, 0.05, 1.0); SPECULAR = 0.55;
	SSS_STRENGTH = 0.45 * live * (1.0 - sick);
	float top = clamp(dot(wn, vec3(0.38, 0.82, 0.43)) * 0.5 + 0.5, 0.0, 1.0), back = pow(clamp(1.0 - facing, 0.0, 1.0), 3.0);
	e += gloom * open * open * (c * (0.25 + 1.5 * top * top) + mix(vec3(0.11, 0.07, 0.10), vec3(0.06, 0.03, 0.11), sick) * back);
	EMISSION = e;
	AO = open * mix(0.7, 1.0, rh.y); AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
