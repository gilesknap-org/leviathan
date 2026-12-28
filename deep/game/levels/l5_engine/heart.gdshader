shader_type spatial;
// Her heart, the vessels and what grows on them.
// Vertex colour: R sickness, G raised vessel, B thin places where light shows, A openness.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/shaders/biplanar.gdshaderinc"
global uniform vec3 gloom;
global uniform float breath;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrh_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float age = 99.0;		// seconds since the last beat
uniform float life = 1.0;		// 0 stopped, 1 beating
uniform float healed = 0.0;		// 0 as found, 1 well
uniform float light = 1.0;		// how much shows through
uniform float gone = 0.0;		// 0 there, 1 withered away
uniform float bare = 0.0;		// metres round bare_at from which it has let go
uniform vec3 bare_at = vec3(0.0);
uniform float top = 999.0;		// nothing above this height
uniform float squeeze = 0.42;	// metres the walls draw in on a beat
uniform float hand = 0.0;		// warmth under a touch
uniform vec3 hand_at = vec3(0.0);
// The case the Brood Mother sleeps in, as it gives way (cutscenes/l5_wake.gd): it swells about tear_at, splits where tear_way points and folds back.
uniform float swell = 0.0;		// metres outwards
uniform float tear = 0.0;		// 0 whole, 1 open from top to bottom
uniform float strain = 0.0;		// how hard the light presses through its cracks
uniform vec3 tear_at = vec3(0.0);
uniform vec2 tear_way = vec2(1.0, 0.0);
varying vec3 wpos;
varying vec3 wnormal;
varying vec2 seam;				// metres round from the split, and how far it is open here

float beat(float t) { return clamp(exp(-pow((t - 0.14) / 0.13, 2.0)) + 0.6 * exp(-pow((t - 0.52) / 0.18, 2.0)), 0.0, 1.0); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// The top is where people walk: it keeps still. The squeeze runs down to the apex.
	float r = length(wpos.xz);
	float low = smoothstep(30.0, 22.0, wpos.y) * smoothstep(20.0, 13.0, r);
	float late = clamp((28.0 - wpos.y) / 30.0, 0.0, 1.0) * 0.16;
	VERTEX -= NORMAL * low * (beat(age - late) * squeeze * (1.0 - 0.8 * COLOR.r) * life - 0.05 * sin(TIME * 0.7 + wpos.y * 0.2) * life);
	VERTEX += NORMAL * COLOR.g * 0.05 * beat(age - late - 0.12) * life;
	seam = vec2(9.0, 0.0);
	if (swell + tear + strain > 0.0) {
		vec2 off = wpos.xz - tear_at.xz;
		float far_ = max(length(off), 0.01), h = clamp((wpos.y - tear_at.y) / 7.3, 0.0, 1.0);
		float a = atan(tear_way.x * off.y - tear_way.y * off.x, dot(tear_way, off));
		float apart = smoothstep(0.0, 0.62, tear - (h - 0.4) * (h - 0.4) * 2.6);
		float near = apart * exp(-a * a / 1.1), b = a + sign(a) * near * 0.6;
		vec2 way = vec2(tear_way.x * cos(b) - tear_way.y * sin(b), tear_way.x * sin(b) + tear_way.y * cos(b));
		way *= far_ + swell * smoothstep(1.0, 0.55, h) * (0.45 + 0.55 * smoothstep(0.0, 0.4, h)) + near * 0.9;
		VERTEX.xz += way - off;
		seam = vec2(a * far_, apart);
	}
}

void fragment() {
	vec3 n = normalize(wnormal);
	Planes pl = planes(wpos, n, dFdx(wpos), dFdy(wpos));
	vec4 far = sample_noise(noise, pl, 0.031), mid = sample_noise(noise, pl, 0.13);
	if (gone > 0.0 && mid.x * 0.6 + far.y * 0.5 < gone * 1.25 - 0.1) { discard; }
	if (wpos.y + (mid.x - 0.5) * 3.0 + (far.y - 0.5) * 3.0 > top) { discard; }
	float rim = distance(wpos, bare_at) + (mid.x - 0.5) * 1.6 - bare;
	if (bare > 0.0 && rim < 0.0) { discard; }
	float ragged = abs(seam.x) + (mid.x - 0.5) * 1.1 + (far.y - 0.5) * 0.5;
	if (seam.y > 0.0 && (abs(seam.x) < min(seam.y * 1.5, 0.22) || ragged < seam.y * 0.42)) { discard; }
	vec2 rh, bh;
	vec3 wn = sample_nrh(nrh_map, pl, 0.34, n, 1.35, rh);
	vec3 wide = sample_nrh(nrh_map, pl, 0.085, n, 1.5, bh);
	wn = normalize(wn + (wide - n) * 0.9);
	vec3 tex = sample_color(albedo_map, pl, 0.34).rgb;
	float grain = dot(tex, vec3(0.4, 0.4, 0.2));
	float sick = clamp(COLOR.r * (1.0 - healed), 0.0, 1.0), ves = COLOR.g, open = COLOR.a;

	// Muscle: wine nearly black in the folds; old fat, ivory, where the vessels run
	vec3 muscle = mix(vec3(0.050, 0.006, 0.010), vec3(0.34, 0.050, 0.050), smoothstep(0.15, 0.75, grain * 1.3 + bh.y * 0.35 - 0.1));
	float fat = smoothstep(0.56, 0.72, far.x * 0.7 + bh.y * 0.35 + 0.10 * smoothstep(18.0, 27.0, wpos.y));
	vec3 c = mix(muscle, vec3(0.46, 0.29, 0.20) * (0.45 + grain), fat * 0.62);
	c = mix(c, vec3(0.20, 0.018, 0.040) * (0.6 + grain), ves * 0.85);
	// Scars: pale and tight, most of them old
	float ridge = 1.0 - abs(far.z * 2.0 - 1.0), scar = smoothstep(0.90, 1.0, ridge + (mid.y - 0.5) * 0.10) * smoothstep(0.35, 0.6, mid.x) * (1.0 - ves);
	c = mix(c, vec3(0.48, 0.30, 0.27), scar * 0.55);
	c = mix(c, c * vec3(1.25, 0.95, 0.98) + vec3(0.05, 0.012, 0.018), healed);
	float rough = mix(mix(0.42, 0.22, bh.y), 0.6, scar);

	// Light under the skin: slow sheets behind the surface, and a front that runs down with the beat
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 deep = wpos - eye * 1.1;
	Planes d1 = planes(deep + vec3(0.0, TIME * 0.25, 0.0), n, dFdx(wpos), dFdy(wpos));
	Planes d2 = planes(wpos - eye * 0.45 - vec3(0.0, TIME * 0.4, TIME * 0.1), n, dFdx(wpos), dFdy(wpos));
	float sheet = smoothstep(0.42, 0.80, sample_noise(noise, d1, 0.040).x * 0.62 + sample_noise(noise, d2, 0.11).y * 0.42);
	float along = 31.0 - wpos.y, front = exp(-pow((along - max(age, 0.0) * 26.0) / 6.5, 2.0)) * exp(-age * 0.55);
	float glow = beat(age) * 0.55 + front * 1.15 + 0.10 + 0.05 * sin(TIME * 0.5 + wpos.x * 0.2);
	float facing = clamp(dot(wn, eye), 0.0, 1.0);
	float through = (0.25 + 0.75 * COLOR.b) * sheet * (0.35 + 0.65 * facing) * mix(1.0, 0.25, fat) * (1.0 - 0.85 * sick);
	through += ves * 0.30 * (front + 0.10) + scar * 0.25 * front;
	float hot = clamp(through * (0.5 + glow), 0.0, 1.0);
	vec3 ember = mix(vec3(0.42, 0.012, 0.010), vec3(1.0, 0.20, 0.035), smoothstep(0.05, 0.6, hot)); ember = mix(ember, vec3(1.0, 0.62, 0.26), smoothstep(0.55, 1.0, hot));
	vec3 well = mix(vec3(0.62, 0.05, 0.12), vec3(1.0, 0.42, 0.34), smoothstep(0.05, 0.5, hot)); well = mix(well, vec3(1.0, 0.90, 0.78), smoothstep(0.45, 1.0, hot)); well = mix(well, vec3(0.35, 0.62, 1.0), 0.45 * smoothstep(0.62, 0.8, mid.w) * COLOR.b);
	vec3 emit = mix(ember, well, healed) * through * glow * light * mix(4.2, 5.5, healed) * life;

	// Sickness: old clotted amber. Red-brown and nearly black in the mass, honey where it is thin, alight only in its cracks
	if (sick > 0.01) {
		float t = smoothstep(0.25, 0.75, sick + (rh.y - 0.5) * 0.35);
		float lumps = clamp(grain * 0.9 + (bh.y - 0.5) * 0.7, 0.0, 1.0);
		c = mix(c, mix(vec3(0.016, 0.004, 0.002), vec3(0.150, 0.036, 0.009), lumps * lumps * 1.3), t);
		// Metres to the nearest crack. The noise is blurred first, so that there are few and they run long; the grain frays them
		float px = max(length(fwidth(wpos)) * 0.7, 0.0015);
		Planes blur = planes(wpos + (rh.xyx - 0.5) * 0.05, n, max(abs(dFdx(wpos)), vec3(0.09)), max(abs(dFdy(wpos)), vec3(0.09)));
		vec4 slow = sample_noise(noise, blur, 0.21);
		float crack = abs(slow.x - 0.5) * px / max(fwidth(slow.x), px * 0.12);
		float open_ = smoothstep(0.46, 0.60, slow.w * 0.6 + far.w * 0.4) * t;
		float wide_ = max(0.011 * (0.3 + 1.4 * rh.y) * open_, 0.6 * px);
		float core = exp(-crack * crack / (wide_ * wide_)) * min(1.0, 0.014 * open_ / wide_) * open_;
		float halo = exp(-crack / 0.05) * open_;
		float thin = pow(1.0 - facing, 3.0) * (0.3 + 0.7 * lumps) * t;
		c = mix(c, vec3(0.26, 0.060, 0.010), clamp(halo * 0.35 + thin * 0.5, 0.0, 1.0));
		emit += (vec3(0.50, 0.070, 0.008) * (halo * 0.30 + thin * 0.14) + vec3(1.0, 0.40, 0.08) * core * 1.6) * (0.30 + 0.9 * beat(age - 0.25) * life + strain) * 1.5 * (1.0 - gone);
		rough = mix(rough, mix(0.12, 0.34, rh.y), t * 0.85);
	}
	if (strain > 0.0) {
		float hot_edge = exp(-max(ragged - seam.y * 0.42, 0.0) / 0.13) * (0.12 + seam.y);
		if (gone > 0.0) { hot_edge = max(hot_edge, smoothstep(0.07, 0.0, mid.x * 0.6 + far.y * 0.5 - gone * 1.25 + 0.1)); }
		emit += mix(vec3(0.9, 0.12, 0.01), vec3(1.0, 0.52, 0.14), hot_edge) * hot_edge * strain * 2.2;
	}
	if (bare > 0.0) { emit += vec3(1.0, 0.36, 0.08) * smoothstep(0.35, 0.0, rim) * 0.7 * life; }
	if (hand > 0.0) {
		float d = distance(wpos, hand_at);
		emit += vec3(1.0, 0.50, 0.28) * hand * exp(-d * d * 0.35) * (0.6 + 0.6 * rh.y) * 1.8;
	}
	float shade = mix(0.25, 1.0, smoothstep(0.05, 0.9, open));
	ALBEDO = c * shade; ROUGHNESS = clamp(rough + (rh.x - 0.5) * 0.25, 0.08, 1.0); SPECULAR = 0.55;
	SSS_STRENGTH = 0.5 * (1.0 - sick); AO = shade;
	EMISSION = gloom * c * shade + emit * mix(0.5, 1.0, shade);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
