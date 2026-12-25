// Bare stone from three scans, for any shader that has planes() (biplanar.gdshaderinc) and nothing named cliff_, wall_, grain_ or band_ of its own.
// WorldMaterials.rock() fills the maps.
uniform sampler2D cliff_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cliff_scale = 0.085;
uniform float wall_scale = 0.30;
uniform vec3 wall_tint : source_color = vec3(0.80, 0.82, 0.84);
uniform vec3 band_tint : source_color = vec3(0.92, 0.84, 0.74);

// One rock at three sizes: a whole cliff twelve metres across, its cracked face, and grain under the nose.
// macro, mid: the noise at 0.021 and 0.17. away: metres from the eye. wn: normal in world space. rh: roughness and height.
vec3 stone_face(Planes pl, vec3 n, vec4 macro, vec4 mid, float away, float strength, out vec3 wn, out vec2 rh) {
	vec2 ch;
	vec3 cn = sample_nrh(cliff_nrh, pl, cliff_scale, n, strength * 1.25, ch);
	vec3 cliff = sample_color(cliff_albedo, pl, cliff_scale).rgb;
	Planes pm = pl;
	pm.uv_a += (macro.zw - 0.5) * 0.35; pm.uv_b += (macro.zw - 0.5) * 0.35;
	wn = sample_nrh(wall_nrh, pm, wall_scale, n, strength, rh);
	vec3 face = sample_color(wall_albedo, pm, wall_scale).rgb;
	wn = normalize(wn + (cn - n) * 0.9);
	vec3 tone = cliff / max(dot(cliff, vec3(0.333)), 0.02);
	vec3 albedo = face * mix(vec3(1.0), tone, 0.75) * mix(0.55, 1.30, smoothstep(0.05, 0.75, ch.y)) * mix(0.72, 1.18, smoothstep(0.1, 0.8, rh.y));
	albedo *= mix(wall_tint, band_tint, smoothstep(0.38, 0.66, macro.y * 0.7 + mid.z * 0.3)) * mix(0.80, 1.22, macro.x);
	if (away < 8.0) {
		vec2 gh;
		vec3 fine = sample_nrh(grain_nrh, pl, 1.7, n, 1.0, gh);
		float close = smoothstep(8.0, 3.0, away);
		wn = normalize(wn + (fine - n) * 0.8 * close);
		albedo *= mix(1.0, 0.72 + 0.56 * gh.y, close);
	}
	return albedo;
}
