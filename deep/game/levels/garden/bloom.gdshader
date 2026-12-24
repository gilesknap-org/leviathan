shader_type spatial;
// Petals, veils, lamps and stalks. Vertex colour: R rib (thick, dark), G how freely it moves, B tone, A lit from within.
// The colour comes from the place, moved a little by the plant's own number, or from `lamp` where that is set.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://world/shaders/biplanar.gdshaderinc"
#include "garden.gdshaderinc"
uniform sampler2D veins : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 skin : source_color = vec3(0.85, 0.72, 0.70);
uniform vec3 dense : source_color = vec3(0.34, 0.16, 0.24);
uniform vec3 lamp : source_color = vec3(0.0);
uniform float own = 0.65;           // how much of the skin takes the colour of the place
uniform float stray = 0.5;          // how far a plant may stray from it
uniform float energy = 1.0;
uniform float scale = 0.4;
uniform float swell = 0.10;
uniform float flutter = 0.04;
instance uniform float folded = 0.0;
instance uniform float struck = 0.0;
varying vec3 wpos;
varying vec3 wnormal;
varying vec3 tint;
varying float plant;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	plant = fract(sin(dot(floor(root * 4.0), vec3(12.99, 7.23, 37.71))) * 43758.5);
	vec3 away = vec3(sin(plant * 40.0), 0.4, cos(plant * 40.0)) * 13.0 * stray * plant;
	tint = dot(lamp, vec3(1.0)) > 0.01 ? lamp : hue(wpos + away + (COLOR.b - 0.5) * 5.0 * stray);
	// One plant in three is a stranger here, in a colour from somewhere else: no glade is of one hue only
	float guest = fract(plant * 17.31);
	if (dot(lamp, vec3(1.0)) < 0.01 && guest > 0.64) tint = mix(tint, HUE[int(guest * 1000.0) % GLADES], 0.85);
	float wave = sin(TIME * 0.9 + wpos.x * 0.9 + wpos.y * 0.6 + plant * 6.0) + 0.5 * sin(TIME * 1.7 + wpos.z * 1.3);
	VERTEX += NORMAL * COLOR.g * (swell * breath + flutter * wave + 0.03 * pulse);
	// Folding: everything loose draws in to the stalk
	VERTEX.xz *= 1.0 - 0.82 * folded * COLOR.g;
	VERTEX.y += 0.25 * folded * COLOR.g * length(VERTEX.xz);
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL + vec3(0.0, 1e-4, 0.0));
}

void fragment() {
	vec3 n = normalize(wnormal).yxz, at = wpos.yxz;
	Planes pl = planes(at, n, dFdx(at), dFdy(at));
	vec4 cloud = sample_noise(noise, pl, 0.09), v = sample_noise(veins, pl, scale), v2 = sample_noise(veins, pl, scale * 2.9);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0), rib = COLOR.r;
	float net = clamp(v.r * 0.8 + v2.g * 0.28, 0.0, 1.0);
	vec3 base = mix(skin, tint, own) * mix(0.75, 1.12, COLOR.b);
	vec3 c = mix(base, dense * mix(vec3(1.0), tint * 1.6, 0.5), clamp(net * 0.55 + rib * 0.55, 0.0, 1.0)) * mix(0.75, 1.0, v.b);
	float thin = (0.35 + 0.65 * pow(facing, 1.5)) * (1.0 - 0.6 * net) * (1.0 - 0.9 * rib) * mix(0.7, 1.0, cloud.z);
	vec3 glow_ = mix(tint * tint, mix(tint, vec3(1.0, 0.92, 0.84), 0.20), thin) * (0.06 + thin) * COLOR.a * energy;
	glow_ *= 0.85 + 0.25 * breath * COLOR.g + 0.22 * pulse + 0.10 * sin(TIME * 0.6 + plant * 20.0);
	// Colour gathers at the rim, as on a jellyfish
	glow_ += tint * pow(1.0 - facing, 3.0) * 0.35 * min(energy, 1.0) * COLOR.a;
	glow_ += tint * (ringing(wpos) * 1.8 + struck * 2.2 * COLOR.a) * (1.0 - 0.7 * rib);
	glow_ = min(max(glow_, vec3(0.0)), vec3(6.0));
	ALBEDO = c; ROUGHNESS = mix(0.42, 0.22, cloud.w); SPECULAR = 0.5;
	SSS_STRENGTH = 0.35;
	BACKLIGHT = tint * 0.35 * (1.0 - rib);
	EMISSION = glow_ + gloom * c * 0.9;
}
