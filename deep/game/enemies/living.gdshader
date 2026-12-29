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
uniform sampler2D twill : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D living : hint_default_black, filter_linear_mipmap_anisotropic;
uniform bool mapped = false;
uniform bool workwear = false;
uniform bool garment_dye = false;
uniform float detail = 1.0;
uniform float pulse_amount = 0.12;
uniform int count = 0;
uniform vec4 centres[12];
uniform float born[12];
uniform float clock;
varying vec3 posed;

void vertex() {
	posed = VERTEX;
}

#ifdef MINER_LAMP
#include "res://people/lamp.gdshaderinc"
uniform sampler2D mineral_tile : repeat_enable, filter_linear_mipmap_anisotropic;
#endif

void fragment() {
#ifdef MINER_LAMP
	float lamp_mask = 0.0;
#endif
	vec3 pigment = texture(base_map, UV).rgb;
	vec3 base = pigment * tint.rgb;
	if (garment_dye) {
		// Vertex alpha holds the fraction of the original canvas dye to keep.
		// Retain the luminance of worn folds when the cloth changes colour.
		float luma = dot(pigment, vec3(0.34, 0.54, 0.12));
		base = mix(vec3(luma * 1.24) * tint.rgb, base, COLOR.a) * COLOR.rgb;
	}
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
#ifdef MINER_LAMP
	// Over-dye a common canvas. A second multiplication by the dark
	// original fabric used to swallow the printed colour at a distance.
	vec4 surface_mask = texture(living, UV);
	vec3 material = surface_mask.rgb;
	float ribbon = step(0.9648, UV.x);
	float value = dot(COLOR.rgb, vec3(0.30, 0.56, 0.14));
	if (workwear) {
		float coverage = material.b * (1.0 - smoothstep(0.12, 0.54, max(material.r, material.g)));
		float density = dot(pigment, vec3(0.30, 0.56, 0.14));
		vec3 suit_hue = COLOR.rgb / max(0.14, value);
		vec3 chalk = mix(suit_hue, vec3(1.08, 1.01, 0.84), 0.021);
		float canvas_weight = smoothstep(0.33, 0.78, coverage);
		float lift = smoothstep(0.0, 0.84, value);
		float wear = (0.033 + 0.837 * pow(max(0.0, density), 0.65)) * (0.985 + 0.12 * lift);
		// The new dye takes poorly in old oil, underarms and hems.
		float stain = smoothstep(0.08, 0.66, COLOR.a) * (1.0 - step(0.998, COLOR.a));
		wear *= 1.0 - 0.54 * stain * (1.0 - ribbon);
		// Exposed canvas between stains catches the lamp.
		wear *= 1.0 + 0.145 * smoothstep(0.93, 1.0, surface_mask.a);
		vec3 faded = min(vec3(0.94), chalk * wear);
		// The unused fourth channel of the cloth mask carries the clean
		// fraction. Creases break up oily marks without an extra sample.
		float soot = clamp((1.0 - surface_mask.a) * (1.53 - 0.49 * packed.r - 0.31 * density), 0.0, 1.0);
		soot = clamp(soot + soot * (1.0 - soot) * dot(bump.xy - 0.5, vec2(1.07, 0.8)), 0.0, 1.0);
		// A hand-wiped thigh keeps a long stain, with fewer deep flecks.
		soot *= mix(0.33, 1.0, smoothstep(0.0, 0.039, COLOR.a));
		vec3 oil = vec3(0.032, 0.018, 0.011) * (0.38 + density);
		faded = mix(faded, oil, soot * 0.95);
		base = mix(base, faded, canvas_weight);
		base = mix(base, min(vec3(0.89), base * 1.30 + vec3(0.032, 0.023, 0.016)), ribbon * (1.0 - canvas_weight));
		AO = mix(AO, 1.0, 0.09 * canvas_weight);
	} else {
		// A little dust on the shell, with the deeper colour left in
		// wet recesses. Preserve the lips and luminous target.
		float dry = 1.0 - material.g;
		float ash = dry * (1.0 - smoothstep(0.001, 0.05, dot(EMISSION, vec3(1.0))));
		float face = max(material.r, 1.0 - COLOR.a);
		vec3 crust = vec3(0.006, 0.004, 0.003) + face * vec3(0.024, 0.021, 0.018);
		base = mix(base, min(vec3(0.8), base * (1.05 + 0.55 * face) + crust), ash);
	}
#endif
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
#ifdef MINER_LAMP
			mask = material;
#else
			mask = texture(living, UV).rgb;
#endif
		} else {
			// Older atlases. Distinguish red tissue from yellow paint, and
			// pale mineral deposits from the dark casing catching the lamp.
			float red = smoothstep(0.015, 0.095, base.r - max(base.b, base.g * 1.5));
			float pale = smoothstep(0.2, 0.52, min(base.r, base.g));
			float fabric = workwear ? smoothstep(0.46, 0.64, ROUGHNESS) : 0.0;
			float film = 1.0 - smoothstep(0.21, 0.44, ROUGHNESS);
			mask = vec3(red * (1.0 - fabric), film, mix(0.5 * pale, 1.0, fabric));
		}
		float tissue = (1.0 - METALLIC) * close;
		float skin = mask.r * tissue;
		float wetness = mask.g * tissue;
		float solid = (1.0 - mask.r) * tissue;
		float bone = (1.0 - abs(mask.b * 2.0 - 1.0)) * solid;
		float cloth = smoothstep(0.55, 0.95, mask.b) * solid;
		float shell = solid * (1.0 - smoothstep(0.0, 0.5, mask.b));
#ifdef MINER_LAMP
		// Only pale webbing and skin need the shared glare curve.
		// Cloth and cuticle receive the full direct light.
		float binding = max(step(0.875, UV.y), step(0.50, UV.y) * step(UV.y, 0.625));
		float trim = workwear ? ribbon * binding * smoothstep(0.26, 0.52, value) : 0.0;
		lamp_mask = max(skin, trim) * (1.0 - smoothstep(1.25, 1.5, length(VERTEX)));
#endif
		// The miners share one small tile. Mip filtering resolves the
		// yarns before the near fade removes the residual diagonal beat.
		if (cloth > 0.01) {
			if (workwear) {
				float weave = cloth * (1.0 - smoothstep(0.93, 2.1, length(VERTEX)));
				if (weave > 0.0) {
					vec3 yarn = texture(twill, UV * 84.0).rgb - 0.5;
					NORMAL_MAP.xy += yarn.xy * weave * 0.62;
					ALBEDO *= 1.0 + yarn.z * weave * 1.28;
				}
			} else {
				vec2 thread = UV * 570.0;
				vec2 resolve = 1.0 - smoothstep(vec2(0.15), vec2(0.46), fwidth(thread));
				vec2 weave = sin(thread * 6.283185) * resolve;
				NORMAL_MAP.xy += weave * cloth * 0.048;
				ALBEDO *= 1.0 + 0.038 * cloth * (weave.x + weave.y);
			}
		}
		ROUGHNESS = mix(ROUGHNESS, 0.62 + 0.32 * packed.g, cloth);
		ROUGHNESS = mix(ROUGHNESS, 0.32 + 0.4 * packed.g, bone);
		ROUGHNESS = mix(ROUGHNESS, 0.22 + 0.6 * packed.g, shell * 0.68);
		SPECULAR -= 0.23 * cloth + 0.085 * bone;
		BACKLIGHT = base * (ichor ? vec3(0.39, 0.72, 0.8) : vec3(0.85, 0.32, 0.2)) * skin;
		CLEARCOAT = 0.64 * wetness;
		CLEARCOAT_ROUGHNESS = 0.085 + 0.19 * packed.g;
		if (garment_dye) {
			float dry_skin = skin * (1.0 - smoothstep(0.1, 0.5, mask.g));
			SPECULAR = mix(SPECULAR, 0.23, dry_skin);
			ROUGHNESS = mix(ROUGHNESS, 0.74 + 0.1 * (packed.g - 0.5), dry_skin);
			CLEARCOAT *= (1.0 - dry_skin) * (1.0 - cloth);
			BACKLIGHT *= 1.0 - 0.68 * dry_skin;
		}
		EMISSION *= 1.0 + pulse_amount * close * (0.5 + 0.5 * sin(TIME * 5.3));
	}

#ifdef MINER_LAMP
	// Only the two exposed trades have secondary UVs. Their components
	// carry the dose and a downward grain independent of the atlas seams.
	if (max(UV2.x, UV2.y) > 0.001 && dot(EMISSION, vec3(1.0)) < 0.01) {
		vec3 sample_ore = texture(mineral_tile, UV * 5.0).rgb;
		bool sea = UV2.y < 0.0;
		float deposit = max(UV2.x, UV2.y);
		float flakes = sample_ore.b;
		float fold = 1.0 - smoothstep(0.39, 0.91, packed.r);
		float coat;
		if (sea) {
			// One stretched sample follows the cloth down from the buckle.
			// A second, much finer scale breaks the tide line into grains.
			vec2 trail = vec2(-UV2.y * 13.5 + 0.063 * flakes, dot(UV, vec2(2.6, 3.24)));
			float runnel = texture(mineral_tile, trail).b;
			vec3 grain = texture(mineral_tile, UV * 26.0).rgb;
			float grit = grain.b - 0.61;
			float brine = deposit + 0.49 * (flakes - 0.63) + 0.17 * (runnel - 0.63);
			brine += fold * 0.09 + grit * 0.38;
			float damp = smoothstep(0.1, 0.51, deposit);
			float rim = 1.0 - smoothstep(0.02, 0.2, abs(brine - 0.4));
			float iron = smoothstep(0.36, 0.70, 1.0 - runnel) * 0.41 * damp;
			float crystal = smoothstep(0.88, 0.99, grain.b) * smoothstep(0.65, 0.87, flakes);
			coat = smoothstep(0.30, 0.93, brine) * (0.77 + 0.22 * grain.b);
			coat *= smoothstep(0.03, 0.4, deposit);
			vec3 salt = mix(vec3(0.225, 0.202, 0.143), vec3(0.12, 0.062, 0.021), iron);
			vec3 canvas = ALBEDO * (1.0 - 0.27 * damp - 0.34 * rim);
			ALBEDO = mix(canvas, salt * (0.58 + 0.46 * flakes + 0.48 * grit), coat);
			NORMAL_MAP.xy += ((sample_ore.rg - 0.5) * 0.27 + (grain.rg - 0.5) * 0.69) * coat;
			ROUGHNESS = mix(mix(ROUGHNESS, 0.45, damp), 0.78 - 0.65 * crystal, coat);
			METALLIC *= 1.0 - coat;
			CLEARCOAT = mix(max(CLEARCOAT, 0.17 * rim * damp), 0.49 * crystal, coat);
			CLEARCOAT_ROUGHNESS = mix(CLEARCOAT_ROUGHNESS, 0.12, crystal);
		} else {
			// The crushed cuticle holds a bright edge, the miner's suit
			// retains its own dye and weave under a layer of grey dust.
			float lip = smoothstep(0.63, 0.94, deposit);
			float hard = workwear ? 0.0 : lip;
			float dust = smoothstep(0.03, 0.75, deposit) * (0.29 + 0.22 * flakes + 0.37 * fold);
			float metal = smoothstep(0.34, 0.76, flakes + 0.41 * deposit);
			coat = mix(dust, metal, hard);
			float dye = dot(ALBEDO, vec3(0.3, 0.53, 0.17));
			vec3 powder = vec3(0.127, 0.135, 0.14) * (0.52 + 0.51 * flakes) + dye * 0.55;
			vec3 ore = vec3(0.39, 0.38, 0.35) * (0.21 + 1.11 * flakes);
			ALBEDO = mix(ALBEDO, mix(powder, ore, hard), coat);
			NORMAL_MAP.xy += (sample_ore.rg - 0.5) * 0.29 * hard;
			ROUGHNESS = mix(ROUGHNESS, mix(0.83, 0.49 - 0.24 * flakes, hard), coat);
			METALLIC = mix(METALLIC, 0.46 * hard, coat);
			CLEARCOAT = mix(CLEARCOAT, 0.28 * hard, coat);
		}
		BACKLIGHT *= 1.0 - coat;
		lamp_mask = max(lamp_mask, coat);
	}
#endif
	if (count > 0 && close > 0.0) {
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
		damage *= close;
		heat *= close;
		vec3 blood = ichor ? vec3(0.03, 0.135, 0.15) : vec3(0.087, 0.005, 0.003);
		float torn = smoothstep(0.34, 0.53, damage);
		float rim = torn * (1.0 - smoothstep(0.56, 0.73, damage));
		float pit = smoothstep(0.76, 1.0, damage - grain * 0.55);
		vec3 cut = blood * (0.56 + wet * 0.52 + rim * 0.96) * (1.0 - 0.57 * pit);
		ALBEDO = mix(ALBEDO, cut, damage * 0.6 + 0.32 * torn);
		ALBEDO = mix(ALBEDO, vec3(0.014, 0.009, 0.006) + base * 0.09, heat);
		ROUGHNESS = mix(ROUGHNESS, 0.69 - wet * 0.55, damage);
		ROUGHNESS = mix(ROUGHNESS, 0.92, heat);
		METALLIC *= 1.0 - max(torn, heat);
		CLEARCOAT = mix(CLEARCOAT, 0.54 * wet, max(damage, heat));
		BACKLIGHT *= 1.0 - heat;
	}
#ifdef MINER_LAMP
	// Same lamp and soft shoulder as the human cast. Zero direction leaves
	// this pixel outside the beam test in the shared lighting function.
	to_lamp = step(0.3, lamp_mask) * normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
#endif
}
