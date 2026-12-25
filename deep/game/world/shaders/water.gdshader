shader_type spatial;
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
varying vec3 wpos;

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

	// A film of water hardly bends what lies under it; from 40 cm on it does so in full
	vec4 straight = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	float film = clamp((wpos.y - (INV_VIEW_MATRIX * vec4(straight.xyz / straight.w, 1.0)).y) / 0.4, 0.0, 1.0);
	vec2 uv = SCREEN_UV + slope * refraction * 2.0 * film;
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
	// The wash runs up and drains away again; its foam is a thin veil that tears open as it goes, whole only right at the edge
	float wash = 0.5 + 0.5 * sin(TIME * 0.9 + wpos.x * 0.21 + wpos.z * 0.17);
	float reach = foam_width * mix(0.45, 1.0, wash);
	float shore = smoothstep(reach, 0.0, under + (texture(ripples, p * 2.1 + flow * TIME * 2.0).z - 0.5) * reach * 0.9);
	float net = texture(ripples, p * 14.0 - flow * TIME * 2.0).z * 0.5 + texture(ripples, p * 8.7 + flow.yx * TIME * 1.6 + 0.4).z * 0.5;
	float edge = shore * shore * shore * shore;
	float froth = foam * (0.75 * shore * smoothstep(0.78 - 0.26 * shore, 1.02 - 0.16 * shore, net) + 0.45 * edge) * mix(0.55, 1.0, wash);
	ALBEDO = mix(body * (1.0 - fade), foam_color * 0.5, froth);
	EMISSION = behind * mix(vec3(1.0), shallow * 4.0, 1.0 - exp(-thick * 0.8)) * fade * (1.0 - froth) + glow * glow_energy * (0.4 + 0.6 * (1.0 - fade)) * (0.8 + 0.4 * pulse);
	ROUGHNESS = mix(0.04, 0.7, froth); SPECULAR = 0.5; METALLIC = 0.0;
}
