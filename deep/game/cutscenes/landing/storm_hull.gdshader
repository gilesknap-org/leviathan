shader_type spatial;
// The Nellie's hull in this weather: her own paint, soaked and dark, with plates and welds on the inside of the bulwarks and
// water always running down them, more of it after each sea.
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float slosh = 0.0;                  // how much sea is running off her just now, 0 to 1
uniform float graze = 0.0;                  // 1: as the lens comes down over her transom, her own lamps lie along its wet edge
uniform float seen = 0.0;                   // 1: from another boat, which sees her plates and her paint
varying vec3 boat;
varying vec3 out_of;
void vertex() {
	boat = (to_boat * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((to_boat * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float running(vec2 p) {
	return texture(noise, vec2(p.x * 0.9 + p.y * 0.05, p.y * 0.16 + clock * 0.23)).x * 0.6 + texture(noise, vec2(p.x * 2.3, p.y * 0.35 + clock * 0.47)).y * 0.4;
}
void fragment() {
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 paint = texture(color_map, UV).rgb;
	// Inside the bulwarks: normals that look inboard or aft, above the deck
	float inside = smoothstep(0.1, 0.5, max(-out_of.x * sign(boat.x), out_of.z)) * step(boat.z, -3.0) * smoothstep(1.35, 1.6, boat.y);
	float girth = abs(boat.x) + boat.z * 0.9 + 9.0;    // from the stem aft along her side
	vec2 p = vec2(girth * sign(boat.x), boat.y);
	float seam = girth / 0.92, k = fract(seam) - 0.5;
	float w = fwidth(seam) + 0.012;
	float weld = smoothstep(w * 1.6, w * 0.4, abs(k)) * inside;
	// Her outside is plated as well, in three strakes, and somebody has had to weld it more than once
	float outer = seen * (1.0 - inside) * smoothstep(0.75, 0.35, abs(out_of.y));
	float row = boat.y * 1.45 + 0.05 * boat.z, joint = abs(fract(row) - 0.5) / (fwidth(row) + 0.02);
	float butt = girth / 1.9 + 0.5 * floor(row - 0.5), upright = abs(fract(butt) - 0.5) / (fwidth(butt) + 0.010);
	float seams = max(smoothstep(1.0, 0.3, joint), smoothstep(1.0, 0.3, upright)) * outer;
	float sheet = fract(sin(floor(butt + 0.5) * 41.3 + floor(row - 0.5) * 17.7) * 437.5);
	float strake = smoothstep(0.022, 0.008, abs(boat.y - 2.16 - 0.022 * (-boat.z - 4.0))) * inside;
	float plate = fract(sin(floor(seam + 0.5) * 78.2 + sign(boat.x) * 3.1) * 437.5);
	// Water: how it lies and which way it leans
	const float e = 0.012;
	float h = running(p);
	vec2 lean = vec2(running(p + vec2(e, 0.0)) - h, running(p + vec2(0.0, e)) - h) / e;
	// Down what stands, aft over what lies
	vec2 drains = abs(out_of.y) > 0.6 ? vec2(boat.x * 0.9, boat.z * 0.5 - clock * 0.4) : vec2(p.x * 1.5, p.y * 0.55 + clock * 0.75);
	float lace = texture(foam_map, drains).r * 0.6 + texture(foam_map, drains * 2.1 + 0.3).r * 0.4;
	float film = smoothstep(0.42 - slosh * 0.2, 0.62 - slosh * 0.2, h);
	film *= 1.0 - 0.8 * smoothstep(0.5, 0.9, abs(out_of.y));   // it runs on what stands up, and lies still on the rail
	float white = smoothstep(1.12 - slosh * 0.50, 1.42 - slosh * 0.42, lace * 0.7 + h * 0.75) * step(0.02, slosh) * max(inside, smoothstep(0.7, 0.9, out_of.y));
	vec3 m = texture(normal_map, UV).xyz; m.xy = m.xy * 2.0 - 1.0; m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
	vec3 n = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), along = normalize(cross(up, n) + 1e-4);
	n = normalize(n - (along * lean.x * 0.07 + up * lean.y * 0.20) * film * mix(0.4 - 0.29 * seen, 1.0, inside) + up * (weld * k * 6.0 + strake * 0.5));
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, wv = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 r = reflect(-wv, wn);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(wn, wv), 0.0, 1.0), 5.0);
	vec3 above = sky_glow(vec3(0.0, 1.0, 0.0));
	// The sky low down is the brightest thing there is, and a film of water that leans a little finds it
	float sheen = film * smoothstep(-0.05, 0.55, wn.y + lean.y * 0.05);
	vec3 col = sky_glow(r) * f * 0.6 + above * (sheen * 0.42 + 0.10 * weld + 0.16 * strake) * max(inside, 0.15);
	// The rail and the deck lie open to the sky
	float open = smoothstep(0.55, 0.95, out_of.y) * step(boat.z, -3.0);
	col += above * open * (0.30 + 0.55 * smoothstep(0.35, 0.65, texture(noise, boat.xz * 0.8 + clock * 0.02).x));
	// Water that runs aft along the rail holds the light of the low sky, most of it as the bow drops after a sea
	float rail = open * smoothstep(1.70, 1.95, boat.y);
	float runs = smoothstep(0.40, 0.66, texture(noise, vec2(0.3 * sign(boat.x) + boat.x * 0.4, boat.z * 0.21 - clock * 0.42)).x);
	col += (sky_glow(r) * 0.45 + above * 0.7) * rail * runs * (0.35 + 2.2 * slosh);
	col += LANTERN * in_beam((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * sheen * 0.10 * inside;
	col += above * vec3(0.75, 0.82, 0.84) * white * 0.6;
	// Rust weeps from the seams, and the wet takes the light of the low sky at a slant
	float weep = outer * smoothstep(0.52, 0.80, texture(noise, vec2(girth * 1.7, boat.y * 0.22 + 0.3)).x * 0.75 + 0.35 * smoothstep(0.55, 0.0, fract(0.5 - row)));
	paint = mix(paint, vec3(0.16, 0.060, 0.022), weep * 0.55) * mix(1.0, (0.90 + 0.2 * sheet) * (1.0 - 0.28 * seams), outer);
	col += outer * (sky_glow(r) * f * 0.55 + above * (film * 0.10 + 0.05 * pow(1.0 - clamp(dot(wn, wv), 0.0, 1.0), 3.0)));
	paint *= mix(1.0, 3.3, outer);
	// The two deck lamps in the water on top of her transom, for who comes over it from astern
	float sill = graze * smoothstep(6.80, 6.92, boat.z) * smoothstep(1.70, 1.79, boat.y);
	vec3 to_eye = normalize((to_boat * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - boat);
	vec3 wet = normalize(out_of + vec3(lean.x * 0.05, 0.0, lean.y * 0.05));
	float glint = 0.0;
	for (int i = 0; i < 2; i++) {
		vec3 lamp = normalize(vec3(i == 0 ? -0.95 : 1.15, 3.6, 0.1) - boat);
		glint += pow(max(dot(wet, normalize(lamp + to_eye)), 0.0), 16.0);
	}
	float beads = smoothstep(0.40, 0.62, texture(noise, vec2(boat.x * 0.55 + clock * 0.03, boat.z * 1.3)).x);
	col += vec3(1.0, 0.72, 0.40) * glint * sill * (0.25 + 1.2 * beads) * 1.2;
	// and the stern lamp down the wet plates below it
	vec3 off = vec3(1.85, 2.9, 7.35) - boat;
	float near_it = graze * smoothstep(0.5, 0.9, out_of.z) * smoothstep(6.95, 7.05, boat.z) / (0.35 + dot(off, off));
	float reach = smoothstep(1.7, 0.1, 1.84 - boat.y + 1.1 * texture(noise, vec2(boat.x * 0.83, 0.37)).y);
	float trickle = smoothstep(0.50, 0.78, texture(noise, vec2(boat.x * 4.3 + 0.06 * boat.y, boat.y * 0.31 + clock * 0.27)).x * 0.65 + texture(noise, vec2(boat.x * 1.3, boat.y * 0.9 + clock * 0.4)).y * 0.35);
	col += vec3(1.0, 0.80, 0.52) * near_it * (0.008 + 0.06 * trickle * reach + 0.015 * seams);
	ALBEDO = mix(paint * vec3(0.135, 0.155, 0.165) * mix(1.0, 0.80 + 0.35 * plate, inside) * (1.0 - 0.45 * weld), vec3(0.20, 0.23, 0.24), white);
	ROUGHNESS = mix(mix(0.45, mix(0.34, 0.20, inside), film), 0.7, white);
	METALLIC = orm.b * 0.5; SPECULAR = 0.5; AO = orm.r;
	EMISSION = col;
	NORMAL = n;
}
