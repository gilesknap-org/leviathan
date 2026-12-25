shader_type spatial;
// The jetty from arm's length: boards gone grey, soaked black, with water standing on them that finds the low sky and the lamps.
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled, cull_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_nrh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// The lamp at the jetty's end: its light lies down the boards towards the lens, and her bow is where it leads
uniform vec3 lamp = vec3(-15.9, 7.4, 112.0);
uniform vec3 gold : source_color = vec3(1.0, 0.62, 0.24);
varying vec3 world;
varying vec3 face;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; face = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 p = world - origin, g = normalize(face) * (FRONT_FACING ? 1.0 : -1.0);
	float flat_ = smoothstep(0.55, 0.85, abs(g.y));
	// Boards lie across the jetty, piles stand: the grain goes the long way of both
	float board = floor((p.z - 90.0) / 0.36 + 0.5), h = fract(sin(board * 91.7) * 4371.3);
	vec2 round_ = vec2(atan(g.z, g.x) * 0.25, p.y * 0.55);
	vec2 lying = vec2(p.z * 1.3 + h * 7.0, p.x * 0.45 + h * 3.0);
	vec2 uv = flat_ > 0.5 ? lying : (abs(g.z) > 0.8 && p.y > 2.9 && p.y < 3.4 ? vec2(p.y * 1.3 + h, p.x * 0.45) : round_);
	// The texture's grain runs along its u
	uv = uv.yx;
	vec3 a = texture(wood, uv).rgb, m = texture(wood_nrh, uv).xyz;
	float grey = dot(a, vec3(0.33));
	// Grey even under an amber lamp, which would make any brown of it
	vec3 base = mix(vec3(grey), a, 0.08) * vec3(0.62, 0.86, 1.12) * (0.55 + 0.45 * h);
	// Water stands in the hollows; rain keeps it moving
	float pool = smoothstep(0.40, 0.56, texture(noise, p.xz * vec2(0.11, 0.37)).x * 0.75 + (1.0 - m.z) * 0.35) * flat_;
	float ring = texture(noise, p.xz * 1.9 + vec2(clock * 0.9, clock * 0.7)).x - texture(noise, p.xz * 2.3 - vec2(clock * 0.8, clock * 1.1)).y;
	vec3 n = normalize(g + vec3(m.x - 0.5, 0.0, m.y - 0.5) * mix(0.38, 0.06, pool) * flat_ + vec3(m.y - 0.5, 0.0, m.x - 0.5) * 0.8 * (1.0 - flat_) + vec3(ring, 0.0, -ring) * 0.09 * pool);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world), r = reflect(-v, n);
	r.y = abs(r.y);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	EMISSION = sky_glow(r) * f * mix(1.7, 3.0, pool) + sky_glow(vec3(0.0, 1.0, 0.0)) * base * 0.5;
	// Every board lies a little differently, so the streak breaks at each seam; ripples fray it where water stands
	vec3 to = normalize(lamp - p);
	float tip = (h - 0.5) * 0.09 + (texture(noise, p.xz * vec2(0.9, 0.23)).y - 0.5) * 0.10 + ring * 0.16 * (0.3 + pool);
	float aside = (r.x * to.z - r.z * to.x) / max(length(to.xz), 0.1) + tip, high = r.y - to.y;
	float seam = smoothstep(0.02, 0.09, abs(fract((p.z - 90.0) / 0.36) - 0.5) * 2.0);
	float wet = mix(0.34, 1.0, smoothstep(0.2, 0.7, pool + (0.5 - m.z) * 0.8));
	// Squares by hand: pow() of a negative number is no number on some cards
	float near = aside / 0.06, wide = aside / 0.15, steep = high / 0.5;
	EMISSION += gold * flat_ * seam * wet * (exp(-near * near) + 0.22 * exp(-wide * wide)) * exp(-steep * steep) * 1.25;
	ALBEDO = base * mix(mix(0.5, 0.085, flat_), 0.03, pool);
	ROUGHNESS = mix(mix(0.55, 0.34, flat_), 0.10, pool);
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
