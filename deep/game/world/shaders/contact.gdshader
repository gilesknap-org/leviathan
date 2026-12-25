shader_type spatial;
// The shade round the foot of a thing that stands on the floor. The levels' gloom is light from nowhere, which no lamp's shadow and no
// ambient occlusion takes away, so furniture seemed to hover in it. A flat box round the foot darkens whatever is seen through it, by how
// near that is to the foot. Built by contact.gd: UV middle of the foot, UV2 its half size, vertex red how dark, green whether the foot is round,
// blue whether it stands on four thin legs at the corners of that size, each with a small dark shade of its own.
render_mode unshaded, blend_mix, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float reach = 0.42;
uniform float height = 0.34;

varying flat mat4 into;
varying flat vec4 foot;
varying flat vec3 dark;

void vertex() {
	into = inverse(MODEL_MATRIX);
	foot = vec4(UV, UV2);
	dark = COLOR.rgb;
	// Knocked over or on a slope: its foot is not where the box is. And the box must cast no shadow of its own
	if (IN_SHADOW_PASS || normalize(MODEL_MATRIX[1].xyz).y < 0.985) VERTEX = vec3(0.0);
}

void fragment() {
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	vec3 seen = (INV_VIEW_MATRIX * vec4(at.xyz / at.w, 1.0)).xyz;
	vec3 p = (into * vec4(seen, 1.0)).xyz;
	float up = abs(normalize(cross(dFdx(seen), dFdy(seen))).y);
	float square = length(max(abs(p.xz - foot.xy) - foot.zw, 0.0)), round_ = (length((p.xz - foot.xy) / foot.zw) - 1.0) * min(foot.z, foot.w);
	float d = max(mix(square, round_, dark.y), 0.0) / reach;
	float k = pow(clamp(1.0 - d, 0.0, 1.0), 2.4) * (1.0 - smoothstep(0.0, height, p.y)) * smoothstep(-0.16, -0.03, p.y);
	float leg = length(abs(p.xz - foot.xy) - foot.zw) / 0.13;
	k = max(k * dark.x, dark.z * exp(-leg * leg * 3.0) * (1.0 - smoothstep(0.0, 0.05, p.y)) * smoothstep(-0.16, -0.03, p.y));
	k *= mix(0.30, 1.0, smoothstep(0.4, 0.8, up)) * (1.0 - smoothstep(26.0, 40.0, -at.z / at.w));
	ALBEDO = vec3(0.0);  // not blend_mul: the light in a shaft of mist would then show the box
	ALPHA = k;
}
