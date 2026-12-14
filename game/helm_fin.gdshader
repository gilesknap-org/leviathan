shader_type spatial;
render_mode cull_disabled;

// The leading spar bends first. The fine rays trail it by a quarter beat.
// u runs across the rays, v runs from the player's feet out to open water.
uniform float pull;
uniform float spread;
uniform float beat;

void vertex() {
	float u = UV.x;
	float v = UV.y;
	float lift = sin(3.14159 * clamp(beat*1.28 - .28*u, 0., 1.));
	float ripple = .22*sin(1.5*TIME - 7.*v - 3.*u);
	VERTEX.x += v*(pull*5. + (spread-.5)*u*15.);
	VERTEX.y += v*(ripple + lift*(4.-2.*u) + pull*(1.-u) + spread*u);
	VERTEX.z += v*(spread*u*5. + .55*sin(u*56.55));
}

void fragment() {
	float ray = UV.x*18.;
	float v = UV.y;
	float ridge = abs(fract(ray+.5)-.5);
	float shell = 1. - smoothstep(.015,.085,ridge);
	float ribs = sin(150.*v - ridge*7.);
	float edge = smoothstep(.95,1.,v) + 1.-smoothstep(.0,.055,UV.x);
	vec3 ink = mix(vec3(.008,.047,.13),vec3(.025,.39,.44),sin(v*3.14));
	ink += vec3(.01,.06,.08)*ribs;
	float pulse = exp(-abs(v-beat*1.5)*17.);
	vec3 light = mix(vec3(1.,.38,.075),vec3(.04,1.,.88),smoothstep(.02,.57,UV.x));
	float eye = length(vec2(ridge*2.,(v-.75-.09*sin(floor(ray)*1.8))*10.));
	float pearl = 1.-smoothstep(.13,.22,abs(eye-.55));
	ALBEDO = ink + shell*vec3(.23,.32,.26);
	EMISSION = ink*.39 + light*(shell*(.43+pulse*1.8)+.55*pearl+.73*edge+.4*pulse);
	ROUGHNESS = .67;
	SPECULAR = .08;
}
