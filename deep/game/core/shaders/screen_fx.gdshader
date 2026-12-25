shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float hurt = 0.0;
uniform vec2 side = vec2(0.0, -1.0);
uniform float heal = 0.0;
uniform float acid = 0.0;
uniform float low = 0.0;
uniform float rush = 0.0;
uniform float still = 0.0;

// Without sin(): its rounding differs between cards and shows as blocks.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3) * 0.3 + noise(p * 5.1) * 0.15; }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p * vec2(0.88, 1.0));
	// Split and pull the image a little when struck, or while dashing.
	float pull = (hurt * 0.006 + rush * 0.005) * (1.0 - still);
	vec3 c;
	c.r = texture(screen, uv - p * pull * r).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv + p * pull * r).b;
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	float beat = 0.5 + 0.5 * sin(TIME * mix(4.0, 9.0, low));
	c = mix(c, vec3(grey) * vec3(1.0, 0.9, 0.88), low * 0.72);
	// Blood at the edges: thickest on the side the blow came from.
	float veins = fbm(p * 3.4 + 7.0);
	float towards = clamp(dot(normalize(p + 0.0001), side) * 0.5 + 0.5, 0.0, 1.0);
	float edge = smoothstep(0.55, 1.35, r + (veins - 0.5) * 0.7);
	float wet = edge * clamp(hurt * mix(0.45, 1.25, towards) + low * (0.55 + 0.18 * beat), 0.0, 1.0);
	vec3 blood = mix(vec3(0.34, 0.012, 0.014), vec3(0.07, 0.0, 0.002), veins);
	c = mix(c, blood, wet * 0.86);
	c *= 1.0 - low * 0.55 * smoothstep(0.5, 1.5, r);
	c = mix(c, vec3(0.45, 0.62, 0.05), acid * 0.55 * smoothstep(0.65, 1.4, r + (veins - 0.5) * 0.8));
	c += vec3(1.0, 0.62, 0.22) * heal * heal * 0.22 * smoothstep(0.3, 1.3, r);
	COLOR = vec4(c, 1.0);
}
