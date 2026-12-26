// The artist's living surfaces: their own UVs and maps. Vertex colour: G grime and occlusion, B how thin the tissue is.
global uniform vec3 gloom;
global uniform float pulse;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float translucency = 0.8;
uniform vec3 blood : source_color = vec3(0.75, 0.16, 0.09);
uniform float swell = 0.006;
varying vec3 wpos;

// Godot takes whatever names TIME in vertex() itself for moving, and draws all shadows near it in every picture
float now() {
	return TIME;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * swell * (0.6 * sin(now() * 0.9 + wpos.x * 1.7 + wpos.z * 1.3) + pulse);
}

void tissue(vec2 uv, vec4 v, out vec3 base, out vec3 orm, out float thin) {
	orm = texture(orm_map, uv).rgb;
	thin = clamp(v.b, 0.0, 1.0) * translucency;
	base = texture(albedo_map, uv).rgb * mix(0.8, 1.16, texture(noise, wpos.xz * 0.11 + wpos.y * 0.07).x);
	base *= mix(vec3(1.0), vec3(0.35, 0.22, 0.2), clamp(v.g, 0.0, 1.0) * 0.8);
}
