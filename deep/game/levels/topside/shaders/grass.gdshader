shader_type spatial;
// Blades, tussocks and flowers, planted by the ground picture. Each instance keeps only its place in the tile (its
// origin) and a random number (INSTANCE_CUSTOM.x); the height, the lean and whether it grows at all come from here.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, world_vertex_coords;
#include "swell.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 root : source_color = vec3(0.24, 0.34, 0.09);
uniform vec3 tip_a : source_color = vec3(0.40, 0.58, 0.14);
uniform vec3 tip_b : source_color = vec3(0.80, 0.74, 0.32);
uniform vec3 bloom : source_color = vec3(0.85, 0.35, 0.55);
// 0 grass, 1 a flower: takes the bloom colour above the stalk and grows in drifts
uniform float flower = 0.0;
uniform float drift = 0.55;
uniform float drift_scale = 0.021;
uniform vec2 shift = vec2(0.0);
uniform float channel = 0.0;
uniform float tall = 1.0;
uniform float near = 0.0;
uniform float far = 40.0;
uniform float fade = 8.0;
uniform vec3 wind_dir = vec3(0.85, 0.0, 0.5);
uniform float gale = 1.0;
// Whoever is wading through it: xyz and radius
uniform vec4 feet[4];
varying vec3 tint;
varying float height;
varying float bend_light;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float pick = INSTANCE_CUSTOM.x;
	vec4 m = textureLod(ground_m, ground_uv(at.xz), 0.0);
	vec4 patches = textureLod(noise, at.xz * drift_scale, 0.0);
	vec4 clump = textureLod(noise, at.xz * 0.11, 0.0);
	vec4 beds = textureLod(noise, at.xz * drift_scale + shift, 0.0);
	float bed = mix(beds.y, beds.z, channel) * 0.7 + clump.w * 0.3;
	float want = m.r * mix(smoothstep(0.24, 0.5, clump.y) * 0.5 + 0.5, smoothstep(drift, drift + 0.10, bed), flower);
	float d = distance(at, CAMERA_POSITION_WORLD);
	// Each instance leaves at its own distance, so that a tier thins out instead of ending
	float here = smoothstep(far + fade * (pick - 0.5) * 2.0, far + fade * (pick - 0.5) * 2.0 - 3.0, d) * smoothstep(near + fade * (pick - 0.5) * 2.0 - 3.0, near + fade * (pick - 0.5) * 2.0, d);
	if (near <= 0.0) here = smoothstep(far + fade * (pick - 0.5) * 2.0, far + fade * (pick - 0.5) * 2.0 - 3.0, d);
	float grow = step(pick * 0.92 + 0.04, want) * here;
	if (grow < 0.01) {
		VERTEX = at;
	} else {
		float size = tall * mix(0.62, 1.35, patches.x) * mix(0.75, 1.25, INSTANCE_CUSTOM.y) * smoothstep(0.0, 0.35, want) * grow;
		float girth = mix(1.0, size, mix(0.45, 1.0, flower));
		vec3 v = (VERTEX - at) * vec3(girth, size, girth);
		vec3 w = v;
		height = UV.y;
		float h2 = height * height * v.y / max(height, 0.05);
		// Gusts: broad fronts that run up the hill, a flutter on top
		vec2 g = at.xz * 0.012 - wind_dir.xz * TIME * 0.055;
		float wave = textureLod(noise, g, 0.0).x * 0.6 + textureLod(noise, g * 2.7, 0.0).y * 0.4;
		float push = (0.12 + 1.15 * smoothstep(0.34, 0.68, wave)) * gale;
		float flutter = sin(TIME * (5.0 + 3.0 * pick) + pick * 40.0 + at.x * 1.7) * 0.09 * (0.4 + push);
		vec3 lean = wind_dir * push * 0.55 + vec3(flutter, 0.0, flutter * 0.6);
		for (int i = 0; i < 4; i++) {
			vec3 off = at - feet[i].xyz;
			float r = feet[i].w;
			if (r > 0.0 && abs(off.y) < 3.0) lean += normalize(vec3(off.x, 0.0, off.z) + 0.001) * smoothstep(r, r * 0.25, length(off.xz)) * 1.5;
		}
		w += lean * h2 * 0.9;
		w.y -= dot(lean, lean) * h2 * 0.22;
		vec3 ground = vec3(at.x, ground_height(at.xz) - 0.03, at.z);
		ground.y += swell(at.xz, CAMERA_POSITION_WORLD);
		VERTEX = ground + w;
		bend_light = smoothstep(0.35, 0.65, wave);
		vec3 a = mix(tip_a, tip_b, smoothstep(0.32, 0.72, patches.x * 0.6 + clump.z * 0.4 + (INSTANCE_CUSTOM.z - 0.5) * 0.5));
		tint = mix(a, bloom * (0.8 + 0.4 * INSTANCE_CUSTOM.z), flower * COLOR.r);
		// Lit as the hillside is lit, not each blade by itself
		NORMAL = normalize(NORMAL * mix(0.45, 1.6, flower * COLOR.r) + vec3(0.0, 1.0, 0.0));
	}
}

void fragment() {
	vec3 c = mix(root, tint, smoothstep(0.0, 0.6, height)) * mix(0.86, 1.18, bend_light * height);
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25 * height;
	// Low sun comes through the blades
	BACKLIGHT = c * vec3(1.05, 1.0, 0.55) * height * 0.95;
	AO = mix(0.6, 1.0, height); AO_LIGHT_AFFECT = 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
