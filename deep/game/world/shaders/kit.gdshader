shader_type spatial;
// The artist's station pieces: their own UVs (1 UV = 2 m) and maps, worn, soiled and wetted by vertex colour and by where they stand.
// Vertex colour: R edge wear, G grime and occlusion, B wetness, A where water has run (fittings.py: 0 to 0.9). At 1 chance decides.
render_mode diffuse_burley, specular_schlick_ggx;
#include "age.gdshaderinc"
#include "rest.gdshaderinc"
global uniform vec3 gloom;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// Painted steel takes nothing from the maps, whose chips repeat on every panel: `paint` over real sprayed enamel instead
uniform bool painted = false;
uniform vec3 paint : source_color = vec3(0.5);
uniform sampler2D enamel_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brightness = 1.0;
// The maps tile and nothing in them must line up with the shape: each piece takes them from another place
uniform bool adrift = false;
uniform float wear : hint_range(0.0, 2.0) = 1.0;
uniform float grime : hint_range(0.0, 2.0) = 1.0;
uniform float streaks : hint_range(0.0, 2.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec3 bare_color : source_color = vec3(0.40, 0.385, 0.365);

varying vec3 wpos;
varying vec3 wnormal;
varying flat float own;
varying flat vec2 shift;

void vertex() {
	wpos = rest_place(VERTEX, MODEL_MATRIX);
	wnormal = rest_normal(NORMAL, MODEL_NORMAL_MATRIX);
	// Each piece was painted on its own day
	own = fract(sin(dot(floor((moves() ? rest_at : MODEL_MATRIX[3].xyz) * 2.0 + 0.5), vec3(12.99, 78.23, 37.72))) * 43758.5);
	// and wears its own part of the maps, some of them mirrored, or every bay would show the same stain in the same place
	shift = vec2(own * 7.13, own * 3.37);
}

void fragment() {
	vec3 n = normalize(wnormal), m = abs(n);
	vec2 p = m.y > max(m.x, m.z) ? wpos.xz : vec2(m.x > m.z ? wpos.z : wpos.x, -wpos.y);
	vec4 macro = texture(noise, p * 0.083, 2.0);  // broad and smooth: its own pixels are 5 cm wide here
	vec4 age = texture(wear_map, p * vec2(own > 0.5 ? 0.36 : -0.36, 0.36) + shift);
	vec3 base, t; float rough, metal, hollow = 1.0;
	if (painted) {
		vec4 e = texture(enamel_nrh, p * 0.55);
		base = paint * mix(0.90, 1.08, own) * mix(0.86, 1.10, e.a);
		rough = 0.36 + 0.30 * e.b + 0.10 * (macro.y - 0.5); metal = 0.0; t = vec3(0.5 + (e.xy - 0.5) * 0.8, 1.0);
	} else {
		vec2 uv = adrift ? UV + shift : UV;
		vec3 orm = texture(orm_map, uv).rgb;
		base = texture(albedo_map, uv).rgb * brightness * mix(0.92, 1.06, own);
		rough = orm.g * mix(0.85, 1.18, macro.y); metal = orm.b; hollow = orm.r; t = texture(normal_map, uv).xyz;
	}
	base *= mix(0.84, 1.12, macro.x);

	// Paint: lost at the edges, and in patches where damp got in
	float damp = smoothstep(0.60, 0.88, macro.z);
	bool told = COLOR.a < 0.95;
	float ran = told ? COLOR.a : 0.0;
	vec2 bare = chipped(age.r, clamp(COLOR.r * 0.34 * wear + (painted ? wear * (told ? 0.17 * ran * ran : 0.004 + 0.075 * damp) : 0.0), 0.0, 0.8));
	float rusty = smoothstep(0.30, 0.62, macro.w * 0.55 + age.g * 0.45);
	base = mix(base, base * 0.55 + vec3(0.20, 0.19, 0.17), bare.y * 0.55);
	base = mix(base, mix(bare_color, vec3(0.17, 0.070, 0.030) * (0.6 + 0.8 * age.a), rusty * 0.9), bare.x);
	metal = mix(metal, 0.85 * (1.0 - rusty), bare.x); rough = mix(rough, mix(0.40, 0.88, rusty), bare.x);
	// Scratches catch the light
	rough = clamp(rough + (age.a - 0.5) * 0.22, 0.05, 1.0);

	// Rust runs, then dirt: in the corners first, down the walls, by hands at waist height
	float wall = 1.0 - smoothstep(0.35, 0.7, m.y);
	base = mix(base, base * vec3(0.62, 0.36, 0.20), smoothstep(0.15, 0.8, age.b) * wall * streaks * (told ? 0.06 : 0.25 + 0.65 * damp));
	// A run is made of threads: noise drawn out down the wall
	float thread = textureLod(noise, vec2((p.x + own) * 0.9, wpos.y * 0.025 + own), 1.0).y * 0.65 + textureLod(noise, vec2((p.x - own) * 2.7, wpos.y * 0.05), 1.0).x * 0.35;
	base = mix(base, base * vec3(0.46, 0.235, 0.10), smoothstep(0.20, 0.62, ran * (0.15 + 1.5 * thread)) * wall * streaks * 0.9);
	float share = clamp(COLOR.g * 0.80 + 0.05 + 0.20 * (macro.y - 0.35), 0.0, 1.0) * grime;
	float dirt = smoothstep(1.0 - share - 0.30, 1.0 - share + 0.40, age.g) * min(share * 2.0, 1.0);
	base *= mix(vec3(1.0), vec3(0.34, 0.285, 0.225), min(dirt, 0.92));
	rough = mix(rough, 0.90, dirt * 0.6); metal *= 1.0 - dirt * 0.5;
	// Dust on what faces up
	float dust = smoothstep(0.75, 0.95, n.y) * (0.30 + 0.35 * age.g) * grime * (1.0 - min(COLOR.b + wetness, 1.0)) * 0.5;
	base = mix(base, vec3(0.19, 0.175, 0.150), dust * 0.6); rough = mix(rough, 0.95, dust);

	float wet = clamp((COLOR.b + wetness + macro.x * 0.65 + age.g * 0.35 - 0.62) * 2.2, 0.0, 1.0) * step(0.02, COLOR.b + wetness);
	rough *= 1.0 - 0.82 * wet; base *= mix(1.0, 0.52, wet);

	ALBEDO = base; METALLIC = metal; ROUGHNESS = max(rough, 0.05);
	NORMAL_MAP = t;
	NORMAL_MAP_DEPTH = 1.0 - 0.8 * wet * smoothstep(0.7, 0.9, n.y);
	float open = 1.0 - 0.60 * clamp(COLOR.g, 0.0, 1.0);
	EMISSION = gloom * 0.7 * base * (1.0 - metal * 0.3) * (0.62 + 0.52 * n.y) * open * hollow;
	AO = hollow * open; AO_LIGHT_AFFECT = 0.35;
}
