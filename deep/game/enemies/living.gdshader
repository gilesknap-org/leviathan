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
uniform sampler2D wounds : filter_linear_mipmap, repeat_disable;
uniform vec4 across[12];
uniform vec4 down_axis[12];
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
	float dye = dot(COLOR.rgb, vec3(0.30, 0.56, 0.14));
	if (workwear) {
		float coverage = material.b * (1.0 - smoothstep(0.12, 0.54, max(material.r, material.g)));
		float density = dot(pigment, vec3(0.30, 0.56, 0.14));
		vec3 suit_hue = COLOR.rgb / max(0.14, dye);
		vec3 chalk = mix(suit_hue, vec3(1.08, 1.01, 0.84), 0.021);
		float canvas_weight = smoothstep(0.33, 0.78, coverage);
		float lift = smoothstep(0.0, 0.84, dye);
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
	float skin = 0.0;
	float bone = 0.0;
	float cloth = 0.0;
	float shell = 0.0;
	if (close > 0.0) {
		vec3 mask;
		float amber = smoothstep(0.002, 0.085, EMISSION.r - EMISSION.b) * (1.0 - step(EMISSION.r, EMISSION.g));
		if (mapped) {
#ifdef MINER_LAMP
			mask = material;
#else
			mask = texture(living, UV).rgb;
#endif
			// A grazing ray traverses more wall on a luminous fluid sac.
			// Leave the reflected highlight and the suspended shadows intact.
			// Amber light has its own core below.
			float edge = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
			EMISSION *= 1.0 - 0.84 * edge * edge * mask.r * mask.g * (1.0 - amber) * close;
		} else {
			// In the old bakes dark chitin and bright muscle share a roughness
			// range. Use the undyed pigment, keeping the miner's tapes neutral.
			float red = smoothstep(0.04, 0.115, pigment.r - max(pigment.b, pigment.g * 1.4));
			float pale = smoothstep(0.17, 0.37, min(pigment.r, pigment.g));
			float fabric = workwear ? smoothstep(0.49, 0.63, ROUGHNESS) : 0.0;
			float muscle = red * smoothstep(0.055, 0.145, pigment.r);
			float fold = 1.0 - smoothstep(0.52, 0.94, AO);
			float fresh = 1.0 - smoothstep(0.17, 0.36, ROUGHNESS);
			float damp = fresh * mix(0.08, 1.0, fold) * (1.0 - fabric);
			mask = vec3(muscle * (1.0 - fabric), damp, mix(0.5 * pale, 1.0, fabric));
		}
		float tissue = (1.0 - METALLIC) * close;
		skin = mask.r * tissue;
		float wetness = mask.g * tissue;
		float solid = (1.0 - mask.r) * tissue;
		bone = (1.0 - abs(mask.b * 2.0 - 1.0)) * solid;
		cloth = smoothstep(0.55, 0.95, mask.b) * solid;
		shell = solid * (1.0 - smoothstep(0.0, 0.5, mask.b));
#ifdef MINER_LAMP
		// Only pale webbing and skin need the shared glare curve.
		// Cloth and cuticle receive the full direct light.
		float binding = max(step(0.875, UV.y), step(0.50, UV.y) * step(UV.y, 0.625));
		float trim = workwear ? ribbon * binding * smoothstep(0.26, 0.52, dye) : 0.0;
		lamp_mask = max(skin, trim) * (1.0 - smoothstep(1.25, 1.5, length(VERTEX)));
#endif
		vec2 yarn = UV * (garment_dye ? 570.0 : 338.0);
		vec2 footprint = fwidth(yarn);
		if (cloth > 0.01) {
			if (workwear) {
				// The miners share one small tile. Mip filtering resolves the
				// yarns before the near fade removes the residual diagonal beat.
				float weave = cloth * (1.0 - smoothstep(0.93, 2.1, length(VERTEX)));
				if (weave > 0.0) {
					vec3 fibre = texture(twill, UV * 84.0).rgb - 0.5;
					NORMAL_MAP.xy += fibre.xy * weave * 0.62;
					ALBEDO *= 1.0 + fibre.z * weave * 1.28;
				}
			} else {
				// Two crossing yarns, alternating which one catches the light. Remove
				// the pattern at grazing angles and before it can alias at distance.
				vec2 weave = sin(yarn * 6.283185) * (1.0 - smoothstep(vec2(0.20), vec2(0.46), footprint));
				if (garment_dye) {
					NORMAL_MAP.xy += weave * cloth * 0.048;
					ALBEDO *= 1.0 + 0.038 * cloth * (weave.x + weave.y);
				} else {
					float top = 0.5 + 0.5 * sin((yarn.x + yarn.y) * 3.141593);
					NORMAL_MAP.xy += weave * vec2(top, 1.0 - top) * cloth * 0.135;
					ALBEDO *= 1.0 + 0.16 * cloth * mix(weave.y, weave.x, top);
				}
			}
		}
		float red = smoothstep(0.015, 0.095, base.r - max(base.g, base.b) * 1.55);
		float value = dot(ALBEDO, vec3(0.29, 0.56, 0.15));
		ALBEDO = mix(ALBEDO, vec3(value * 0.90, value * 0.84, value * 0.75), red * (1.0 - amber) * (0.37 * skin + 0.21 * shell + 0.14 * cloth));
		// Broader scatter on flesh, tight wax on plate, no glossy top layer on canvas.
		ROUGHNESS = mix(ROUGHNESS, 0.49 + 0.21 * packed.g, skin);
		ROUGHNESS = mix(ROUGHNESS, 0.16 + 0.35 * packed.g, shell);
		ROUGHNESS = mix(ROUGHNESS, 0.43 + 0.39 * packed.g, bone);
		ROUGHNESS = mix(ROUGHNESS, 0.94 + 0.06 * packed.g, cloth);
		ROUGHNESS = mix(ROUGHNESS, 0.20, wetness);
		SPECULAR = 0.50 - 0.47 * cloth - 0.24 * bone - 0.23 * skin + 0.055 * shell;
		BACKLIGHT = ALBEDO * (ichor ? vec3(0.36, 0.73, 0.80) : vec3(0.71, 0.45, 0.30)) * skin;
		CLEARCOAT = wetness * (1.0 - cloth) * 0.68;
		CLEARCOAT_ROUGHNESS = 0.12;
		if (garment_dye) {
			float dry_skin = skin * (1.0 - smoothstep(0.1, 0.5, mask.g));
			SPECULAR = mix(SPECULAR, 0.23, dry_skin);
			ROUGHNESS = mix(ROUGHNESS, 0.74 + 0.1 * (packed.g - 0.5), dry_skin);
			CLEARCOAT *= 1.0 - dry_skin;
			BACKLIGHT *= 1.0 - 0.68 * dry_skin;
		}
		// Let light from below the membrane spread into the veins without
		// changing the footprint or the cool, travelling UV2 pulse.
		if (amber > 0.0) {
			vec3 diffuse_glow = textureLod(glowing, UV, 3.2).rgb * radiance * energy;
			float core = smoothstep(0.12, 0.86, abs(dot(NORMAL, VIEW)));
			float warm = amber * close;
			EMISSION = mix(EMISSION, mix(EMISSION, diffuse_glow, 0.54) * (0.34 + 1.25 * core), warm);
			ALBEDO *= 1.0 - warm * (0.60 - 0.28 * core);
			SPECULAR *= 1.0 - warm * 0.51;
			ROUGHNESS = mix(ROUGHNESS, 0.44, warm);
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
			float shade = dot(ALBEDO, vec3(0.3, 0.53, 0.17));
			vec3 powder = vec3(0.127, 0.135, 0.14) * (0.52 + 0.51 * flakes) + shade * 0.55;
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
#ifdef MINER_LAMP
	// Same lamp and soft shoulder as the human cast. Zero direction leaves
	// this pixel outside the beam test in the shared lighting function.
	to_lamp = step(0.3, lamp_mask) * normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
	dielectric = 0.04;
#endif
}
