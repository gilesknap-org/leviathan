shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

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
uniform sampler2D living : hint_default_black, filter_linear_mipmap_anisotropic;
uniform bool mapped = false;
uniform bool workwear = false;
uniform float detail = 1.0;
uniform float pulse_amount = 0.12;
uniform int count = 0;
uniform vec4 centres[12];
uniform sampler2D wounds : filter_linear_mipmap, repeat_disable;
uniform vec4 across[12];
uniform vec4 down_axis[12];
uniform float born[12];
uniform float clock;
varying vec3 posed;

void vertex() {
	posed = VERTEX;
}

void fragment() {
	vec3 pigment = texture(base_map, UV).rgb;
	vec3 base = pigment * tint.rgb;
	if (workwear && !mapped) {
		// The old overall and both reflective strips share an atlas. Dye the
		// fabric without turning the silver tape brown under a warm lamp.
		float neutral = 1.0 - smoothstep(0.035, 0.18, abs(pigment.r - pigment.b));
		base = mix(base, pigment, neutral * smoothstep(0.08, 0.34, pigment.g));
	}
	vec3 packed = texture(orm, UV).rgb;
	vec3 bump = texture(normal_map, UV).rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = mix(1.0, packed.r, pbr.x);
	ROUGHNESS = packed.g * pbr.y;
	METALLIC = packed.b * pbr.z;
	EMISSION = texture(glowing, UV).rgb * radiance * energy;
	ALBEDO = base;

	// No extra screen-space pass. Warm transmitted light on flesh, a tight
	// specular layer on fluid and a much broader highlight on shell and fabric.
	float close = detail * (1.0 - smoothstep(8.0, 18.0, length(VERTEX)));
	BACKLIGHT = vec3(0.0);
	CLEARCOAT = 0.0;
	CLEARCOAT_ROUGHNESS = 0.16;
	SPECULAR = 0.5;
	if (close > 0.0) {
		vec3 mask;
		if (mapped) {
			mask = texture(living, UV).rgb;
		} else {
			// Older atlases. Distinguish red tissue from yellow paint, and
			// pale mineral deposits from the dark casing catching the lamp.
			float red = smoothstep(0.015, 0.095, base.r - max(base.b, base.g * 1.5));
			float pale = smoothstep(0.2, 0.52, min(base.r, base.g));
			float fabric = workwear ? smoothstep(0.46, 0.64, ROUGHNESS) : 0.0;
			float film = 1.0 - smoothstep(0.21, 0.44, ROUGHNESS);
			mask = vec3(red * (1.0 - fabric), film, mix(0.5 * pale, 1.0, fabric));
		}
		float dielectric = (1.0 - METALLIC) * close;
		float skin = mask.r * dielectric;
		float wetness = mask.g * dielectric;
		float solid = (1.0 - mask.r) * dielectric;
		float bone = (1.0 - abs(mask.b * 2.0 - 1.0)) * solid;
		float cloth = smoothstep(0.55, 0.95, mask.b) * solid;
		float shell = solid * (1.0 - smoothstep(0.0, 0.5, mask.b));
		// Redirect highlights along the weave. Fade out before a thread becomes
		// smaller than a screen pixel, including at grazing incidence.
		if (cloth > 0.01) {
			vec2 thread = UV * 570.0;
			vec2 resolve = 1.0 - smoothstep(vec2(0.15), vec2(0.46), fwidth(thread));
			vec2 weave = sin(thread * 6.283185) * resolve;
			NORMAL_MAP.xy += weave * cloth * 0.048;
			ALBEDO *= 1.0 + 0.038 * cloth * (weave.x + weave.y);
		}
		ROUGHNESS = mix(ROUGHNESS, 0.62 + 0.32 * packed.g, cloth);
		ROUGHNESS = mix(ROUGHNESS, 0.32 + 0.4 * packed.g, bone);
		ROUGHNESS = mix(ROUGHNESS, 0.22 + 0.6 * packed.g, shell * 0.68);
		SPECULAR -= 0.23 * cloth + 0.085 * bone;
		BACKLIGHT = base * (ichor ? vec3(0.39, 0.72, 0.8) : vec3(0.85, 0.32, 0.2)) * skin;
		CLEARCOAT = 0.64 * wetness;
		CLEARCOAT_ROUGHNESS = 0.085 + 0.19 * packed.g;
		EMISSION *= 1.0 + pulse_amount * close * (0.5 + 0.5 * sin(TIME * 5.3));
		if (count > 0) {
			// The basis is in posed mesh space. Reject distant marks before
			// fetching either projection axis or the shared linear atlas.
			vec3 dx = dFdx(posed);
			vec3 dy = dFdy(posed);
			float cut = 0.0;
			float lip = 0.0;
			float wet = 0.0;
			float thread = 0.0;
			float soot = 0.0;
			float charred = 0.0;
			float singe = 0.0;
			float embers = 0.0;
			for (int i = 0; i < count; i++) {
				vec3 offset = posed - centres[i].xyz;
				float d2 = dot(offset, offset);
				if (d2 > centres[i].w) { continue; }
				vec4 u = across[i];
				vec4 v = down_axis[i];
				float row = v.w;
				vec2 p = vec2(dot(offset, u.xyz), dot(offset, v.xyz));
				if (row == 0.0) { p.y -= 0.18; }
				if (max(abs(p.x), abs(p.y)) > 0.49) { continue; }
				if (row == 1.0 && shell + bone > 0.53) { row = 4.0; }
				vec2 scale = vec2(0.25, 0.2);
				vec2 xy = (p + 0.5 + vec2(u.w, row)) * scale;
				vec2 gx = vec2(dot(dx, u.xyz), dot(dx, v.xyz)) * scale;
				vec2 gy = vec2(dot(dy, u.xyz), dot(dy, v.xyz)) * scale;
				vec3 ink = textureGrad(wounds, xy, gx, gy).rgb;
				ink *= (1.0 - smoothstep(0.77, 1.0, d2 / centres[i].w)) * close;
				float age = max(0.0, clock - born[i]);
				if (row == 3.0) {
					charred = max(charred, ink.r);
					singe = max(singe, ink.g);
					embers = max(embers, ink.b * (1.0 - smoothstep(0.0, 0.14, age)));
				} else {
					cut = max(cut, ink.r);
					lip = max(lip, ink.g);
					float fluid = row == 2.0 ? 0.0 : ink.b;
					thread = max(thread, fluid);
					wet = max(wet, max(fluid, ink.r * 0.62) * max(0.0, 1.0 - age));
					if (row == 2.0) { soot = max(soot, ink.b); }
				}
			}
			vec3 blood = ichor ? vec3(0.092, 0.116, 0.092) : vec3(0.116, 0.006, 0.003);
			vec3 fibre = mix(vec3(0.40, 0.31, 0.17), vec3(0.41, 0.30, 0.16) + base * 0.20, cloth);
			vec3 torn = mix(fibre, blood * 1.34, skin);
			ALBEDO = mix(ALBEDO, vec3(0.010, 0.007, 0.005), soot);
			ALBEDO = mix(ALBEDO, blood * (0.5 + wet * 0.4), thread);
			ALBEDO = mix(ALBEDO, torn, lip * 0.96);
			ALBEDO = mix(ALBEDO, vec3(0.003, 0.0012, 0.0008) + blood * wet * 0.045, cut);
			ALBEDO = mix(ALBEDO, vec3(0.094, 0.030, 0.009), singe);
			ALBEDO = mix(ALBEDO, vec3(0.005, 0.004, 0.003), charred);
			float wear = max(max(lip, cut), max(thread, soot));
			float scorch = max(singe, charred);
			float broken = max(wear, scorch);
			ROUGHNESS = mix(mix(ROUGHNESS, 0.82 - wet * 0.67, wear), 0.98, scorch);
			METALLIC *= 1.0 - broken;
			SPECULAR = mix(SPECULAR, 0.07, max(scorch, lip));
			CLEARCOAT = mix(CLEARCOAT, 0.68 * wet * (1.0 - scorch), broken);
			BACKLIGHT *= 1.0 - broken;
			EMISSION += vec3(1.42, 0.16, 0.007) * embers;
		}
	}
}
