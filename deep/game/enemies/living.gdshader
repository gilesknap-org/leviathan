shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D glowing : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 radiance : source_color = vec3(0.0);
uniform vec3 pbr = vec3(1.0, 1.0, 0.0);
uniform float energy = 1.0;
uniform float normal_depth = 1.0;
uniform bool ichor = false;
uniform int count = 0;
uniform vec4 centres[12];
uniform float born[12];
uniform float clock;
varying vec3 posed;

void vertex() {
	posed = VERTEX;
}

void fragment() {
	vec3 base = texture(base_map, UV).rgb * tint.rgb;
	vec3 packed = texture(orm, UV).rgb;
	vec3 bump = texture(normal_map, UV).rgb;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = mix(1.0, packed.r, pbr.x);
	ROUGHNESS = packed.g * pbr.y;
	METALLIC = packed.b * pbr.z;
	EMISSION = texture(glowing, UV).rgb * radiance * energy;
	ALBEDO = base;

	if (count > 0) {
		// Sharper torn rim and a shallow wet edge. Distort in UV space so the ragged
		// edge follows the skin independently of the animation and world transform.
		float grain = dot(bump.xy - 0.5, vec2(0.54, 0.38)) + (packed.g - 0.5) * 0.22;
		float damage = 0.0;
		float heat = 0.0;
		float wet = 0.0;
		for (int i = 0; i < count; i++) {
			vec4 mark = centres[i];
			vec3 p = (posed - mark.xyz) / abs(mark.w);
			float d = dot(p, p) + grain;
			float amount = 1.0 - smoothstep(0.18, 1.0, d);
			if (mark.w < 0.0) {
				heat = max(heat, amount);
			} else {
				damage = max(damage, amount);
				wet = max(wet, amount * clamp(1.0 - (clock - born[i]), 0.0, 1.0));
			}
		}
		vec3 blood = ichor ? vec3(0.03, 0.135, 0.15) : vec3(0.145, 0.008, 0.004);
		float torn = smoothstep(0.34, 0.53, damage);
		float rim = torn * (1.0 - smoothstep(0.56, 0.73, damage));
		vec3 cut = blood * (0.42 + wet * 0.75 + rim * 1.15);
		ALBEDO = mix(ALBEDO, cut, damage * 0.68 + 0.29 * torn);
		ALBEDO = mix(ALBEDO, vec3(0.014, 0.009, 0.006) + base * 0.09, heat);
		ROUGHNESS = mix(ROUGHNESS, 0.69 - wet * 0.55, damage);
		ROUGHNESS = mix(ROUGHNESS, 0.92, heat);
		METALLIC *= 1.0 - max(torn, heat);
	}
}
