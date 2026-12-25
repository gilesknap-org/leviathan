// The sea's edge on anything that stands in it. WorldFx fills these in: x0, z0, x1, z1 of the water and its height, far below everything where there is none.
global uniform vec4 shore_box;
global uniform float shore_height;

// 1 in and beside the sea, 0 from 14 m inland
float shore_near(vec3 p) {
	vec2 inside = min(p.xz - shore_box.xy, shore_box.zw - p.xz);
	return smoothstep(-14.0, -2.0, min(inside.x, inside.y));
}

// Drowned black below, a green-black skirt of weed, a pale crust of salt and barnacles, then dry stone. Returns how wet the line keeps it.
float tide_line(vec3 p, float shore, float ragged, float grit, float crusty, inout vec3 albedo) {
	float up = p.y - shore_height + (ragged - 0.5) * 0.9 + (grit - 0.5) * 0.35;
	float weed = smoothstep(0.75, 0.15, up) * shore;
	float crust = smoothstep(0.35, 0.75, up) * smoothstep(1.5, 0.9, up) * smoothstep(0.50, 0.66, grit * 0.6 + ragged * 0.4) * shore * crusty;
	albedo = mix(albedo, vec3(0.020, 0.026, 0.017) * (0.6 + grit), weed * mix(0.10, 0.82, crusty));
	// Sand the last wave has left is dark
	albedo *= mix(1.0, mix(0.50, 1.0, smoothstep(0.05, 0.95, up)), shore * (1.0 - crusty));
	albedo = mix(albedo, vec3(0.30, 0.29, 0.26) * (0.5 + 0.7 * grit), crust * 0.45);
	return smoothstep(2.6, 0.7, up) * shore;
}
