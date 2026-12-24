shader_type spatial;
// A lid, folding back as `open` goes 0 to 1. UV.x across -1..1, UV.y 0 at the lash line to 1 where it meets the wall.
// COLOR.r is +1 for the upper lid, 0 for the lower.
render_mode cull_disabled, diffuse_burley;
global uniform float pulse;
global uniform float breath;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float open = 0.0;
uniform float radius = 24.0;
uniform float wake = 0.0;
varying vec2 st;
varying float fold;

vec3 lid(vec2 uv, float side, out float crease) {
	float across = uv.x * 1.32;	// radians each way
	float u = clamp(abs(uv.x) * 1.09, 0.0, 1.0);
	float gap = sqrt(max(1.0 - pow(u, 2.2), 0.0));
	float rim = side * open * gap * (side > 0.0 ? 0.70 : 0.50) + 0.05 * sin(uv.x * 4.0) * (1.0 - open) - 0.05 - side * 0.05 * smoothstep(0.08, 0.0, open);
	float squeeze = open * gap;
	// Seen from the front: from the lash line out to a wide arch, so that both lids' folds run round the eye and into the wall
	vec2 lash = vec2(sin(across) * cos(rim), sin(rim)) * 0.985, arch = vec2(sin(uv.x * 1.5708), side * cos(uv.x * 1.5708)) * 1.75;
	vec2 p = mix(lash, arch, uv.y);
	crease = sin(pow(uv.y, 0.8) * (34.0 + 10.0 * squeeze) + texture(noise, vec2(uv.x * 0.5, uv.y * 0.2)).x * 6.0);
	float d2 = dot(p, p), dome = sqrt(max(1.0 - d2, 0.0)), wall = 0.42 - 0.16 * (sqrt(d2) - 1.0);
	float mixed = clamp(0.5 + 0.5 * (dome - wall) / 0.32, 0.0, 1.0);
	float h = (mix(wall, dome, mixed) + 0.32 * mixed * (1.0 - mixed)) * radius;
	h += 0.25 + 0.85 * exp(-pow((uv.y - 0.035) * 13.0, 2.0)) * (0.6 + 0.7 * squeeze) * (0.35 + 0.65 * gap) + crease * (0.16 + 0.30 * squeeze) * smoothstep(0.0, 0.07, uv.y);
	h += (texture(noise, p * 0.45).y - 0.5) * 1.6 * smoothstep(0.0, 0.3, uv.y) + 0.05 * breath;
	h = max(h, dome * radius + 0.45) - 1.1 * smoothstep(0.02, 0.0, uv.y);
	return vec3(p * radius, -h);
}

void vertex() {
	float side = COLOR.r > 0.5 ? 1.0 : -1.0, c, junk;
	vec3 p = lid(UV, side, c);
	vec3 px = lid(UV + vec2(0.008, 0.0), side, junk), py = lid(UV + vec2(0.0, 0.006), side, junk);
	vec3 n = normalize(cross(px - p, py - p));
	NORMAL = n.z > 0.0 ? -n : n;
	VERTEX = p; st = UV; fold = c;
}

void fragment() {
	vec3 t = texture(skin, vec2(st.x * 5.0, st.y * 3.5)).rgb;
	float n = texture(noise, st * vec2(2.0, 1.3)).x, rim = exp(-st.y * 40.0);
	float vein = pow(1.0 - abs(textureLod(noise, st * vec2(1.6, 1.4) + 0.2, 3.0).x * 2.0 - 1.0), 16.0);
	ALBEDO = mix(vec3(0.20, 0.24, 0.26), vec3(0.52, 0.55, 0.54), n) * (0.6 + 1.4 * t.g) * (0.6 + 0.4 * fold);
	EMISSION = vec3(0.04, 0.42, 0.62) * vein * (0.10 + 0.25 * wake) * (0.7 + 0.6 * pulse) + vec3(1.0, 0.45, 0.12) * rim * wake * 0.45;
	ROUGHNESS = 0.32 + 0.3 * n; SPECULAR = 0.5;
	SSS_STRENGTH = 0.25;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
