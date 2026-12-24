shader_type spatial;
// world/shaders/water.gdshader with a darker, stiller mirror that knows about the waterfall of light: threads are see-through,
// so no screen or probe reflection would show them; the fall is found by tracing the reflected ray to its axis.
// Still or slow water: depth tint, two ripple layers, foam at the edge, caustics on the bed, rain rings. Also brine and acid.
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
global uniform float pulse;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D caustics : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.10, 0.20, 0.20);
uniform vec3 deep : source_color = vec3(0.008, 0.025, 0.03);
uniform float clarity = 1.6;
uniform float ripple = 0.35;
uniform float ripple_scale = 0.35;
uniform vec2 flow = vec2(0.02, 0.012);
uniform float refraction = 0.035;
uniform vec3 foam_color : source_color = vec3(0.55, 0.62, 0.60);
uniform float foam = 0.6;
uniform float foam_width = 0.28;
uniform float caustic_energy = 0.8;
uniform float rain = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform float swell = 0.0;
uniform sampler2D noise : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 fall_blue : source_color = vec3(0.12, 0.55, 1.0);
uniform vec3 fall_green : source_color = vec3(0.12, 1.0, 0.75);
uniform vec3 fall_axis = vec3(0.0, 47.0, 0.0);	// x, top, z
uniform float fall_radius = 3.1;
uniform float fall_energy = 0.0;
varying vec3 wpos;

// The fall seen along a ray: strands across, beads down.
vec3 fall_light(vec3 from, vec3 ray) {
	vec2 to = fall_axis.xz - from.xz;
	float flat_ = max(dot(ray.xz, ray.xz), 1e-4);
	float t = dot(to, ray.xz) / flat_;
	if (t <= 0.0) return vec3(0.0);
	vec3 p = from + ray * t;
	vec2 off = p.xz - fall_axis.xz;
	float d = length(off) / fall_radius;
	if (d > 1.6 || p.y > fall_axis.y) return vec3(0.0);
	float side = dot(off, normalize(vec2(-ray.z, ray.x)));
	float strand = texture(noise, vec2(side * 0.35, p.y * 0.006)).x * texture(noise, vec2(side * 0.9 + 0.4, p.y * 0.01)).y;
	float bead = 0.6 + 0.8 * texture(noise, vec2(side * 0.8, p.y * 0.05 + TIME * 0.03)).z;
	return mix(fall_blue, fall_green, 0.42 + 0.12 * sin(side * 2.0)) * smoothstep(1.5, 0.2, d) * (0.25 + strand * 2.2) * bead * smoothstep(-1.0, 1.0, p.y - from.y);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (swell > 0.0) {
		VERTEX.y += swell * (sin(w.x * 0.21 + TIME * 0.9) * 0.5 + sin(w.z * 0.27 - TIME * 0.7 + w.x * 0.1) * 0.5 + 0.25 * sin(w.x * 0.7 + w.z * 0.6 + TIME * 1.7));
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 ring(vec2 p, float t) {
	vec2 cell = floor(p); vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5);
	float age = fract(t + h.x); vec2 d = fract(p) - 0.3 - 0.4 * h; float r = length(d);
	return normalize(d + 1e-4) * sin((r - age * 0.45) * 60.0) * smoothstep(0.09, 0.0, abs(r - age * 0.45)) * (1.0 - age);
}

void fragment() {
	vec2 p = wpos.xz * ripple_scale;
	vec2 a = texture(ripples, p + flow * TIME).xy - 0.5, b = texture(ripples, p * 2.3 - flow.yx * TIME * 1.7 + 0.37).xy - 0.5;
	vec2 slope = (a + b * 0.7) * ripple * (1.0 + 0.8 * pulse);
	if (rain > 0.0) slope += (ring(wpos.xz * 1.7, TIME * 1.3) + ring(wpos.xz * 2.9 + 7.3, TIME * 1.7)) * rain * 0.35;
	vec3 wn = normalize(vec3(slope.x, 1.0, slope.y));
	if (!FRONT_FACING) wn = -wn;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	vec2 uv = SCREEN_UV + slope * refraction * 2.0;
	float raw = texture(depth_map, uv).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0); v.xyz /= v.w;
	if (v.z > VERTEX.z) { uv = SCREEN_UV; raw = texture(depth_map, uv).r; v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0); v.xyz /= v.w; }
	vec3 bed = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	float thick = max(VERTEX.z - v.z, 0.0), under = max(wpos.y - bed.y, 0.0);
	float fade = exp(-thick * clarity);
	vec3 behind = textureLod(screen, uv, 0.0).rgb;
	float light = texture(caustics, bed.xz * 0.35 + vec2(TIME * 0.02, 0.0)).r * texture(caustics, bed.xz * 0.27 - vec2(0.0, TIME * 0.025)).r;
	behind += behind * light * caustic_energy * 9.0 * smoothstep(0.02, 0.4, under) * exp(-under * 0.6);
	vec3 body = mix(deep, shallow, exp(-under * clarity * 0.8));
	float shore = smoothstep(foam_width, 0.0, under + (texture(ripples, p * 3.0 + flow * TIME * 3.0).z - 0.5) * foam_width) * foam;
	float froth = shore * smoothstep(0.35, 0.75, texture(ripples, p * 5.0 - flow * TIME * 2.0).z + shore * 0.35);
	ALBEDO = mix(body * (1.0 - fade), foam_color * 0.5, froth);
	EMISSION = behind * mix(vec3(1.0), shallow * 4.0, 1.0 - exp(-thick * 0.8)) * fade * (1.0 - froth) + glow * glow_energy * (0.4 + 0.6 * (1.0 - fade)) * (0.8 + 0.4 * pulse);
	if (fall_energy > 0.0 && FRONT_FACING) {
		vec3 look = normalize(wpos - CAMERA_POSITION_WORLD);
		vec3 calm = normalize(vec3(slope.x * 0.55, 1.0, slope.y * 0.55));
		float fres = 0.10 + 0.90 * pow(1.0 - clamp(dot(-look, calm), 0.0, 1.0), 3.0);
		EMISSION += fall_light(wpos, reflect(look, calm)) * fall_energy * fres * (1.0 - froth) * (1.0 + 0.25 * pulse);
	}
	ROUGHNESS = mix(0.04, 0.7, froth); SPECULAR = 0.5; METALLIC = 0.0;
	if (!FRONT_FACING) {
		// From below: the bright round window overhead, and round it a shimmering mirror of the depths
		vec3 look = normalize(wpos - CAMERA_POSITION_WORLD);
		float window = smoothstep(0.52, 0.72, look.y + (slope.x + slope.y) * 0.5);
		float shimmer = texture(caustics, wpos.xz * 0.22 + slope * 0.25 + vec2(TIME * 0.015, 0.0)).r;
		vec3 above = textureLod(screen, SCREEN_UV + slope * 0.09, 1.0).rgb * 1.5 + vec3(0.01, 0.05, 0.06);
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(0.012, 0.075, 0.10) + vec3(0.06, 0.34, 0.38) * shimmer, above + vec3(0.05, 0.16, 0.17) * shimmer, window);
		ROUGHNESS = 1.0; SPECULAR = 0.0;
	}
}
