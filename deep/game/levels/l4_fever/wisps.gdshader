shader_type spatial;
// Threads of mist that show the wind. Each quad finds its own place from its random colour and how far the air has travelled.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float flow = 0.0;
uniform float travel = 0.0;
uniform vec3 column = vec3(5.5, 14.0, 17.0);
uniform vec4 ring = vec4(20.0, 34.0, 8.0, 22.0);
uniform float rise = 9.0;
uniform float ring_speed = 13.0;
varying float fade;

void vertex() {
	vec3 at, dir;
	float seed = COLOR.a, keen = abs(flow);
	if (UV2.x > 0.5) {
		float tall = column.y + column.z, y = fract(COLOR.b + travel * rise * (0.8 + 0.5 * seed) / tall) * tall;
		float a = COLOR.r * 6.2832 + y * 0.10, r = sqrt(COLOR.g) * column.x * (1.0 + 0.9 * smoothstep(column.y + 9.0, tall, y));
		at = vec3(cos(a) * r, y - column.y, sin(a) * r);
		dir = normalize(vec3(-sin(a) * 0.12, 1.0, cos(a) * 0.12));
		fade = smoothstep(0.0, 3.0, y) * smoothstep(tall, tall - 5.0, y);
	} else {
		float r = mix(ring.x + 1.5, ring.y - 1.5, COLOR.g);
		float a = COLOR.r * 6.2832 + travel * ring_speed * (0.8 + 0.5 * seed) / r;
		at = vec3(cos(a) * r, mix(ring.z + 0.6, ring.w, pow(COLOR.b, 1.7)) + sin(a * 5.0 + seed * 9.0) * 0.4, sin(a) * r);
		dir = vec3(-sin(a), 0.0, cos(a));
		fade = 1.0;
	}
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = normalize(cross(dir, eye - at));
	float gap = distance(eye, at);
	VERTEX = at + dir * (UV.y - 0.5) * mix(0.6, 3.4, keen) * (0.6 + seed) + side * (UV.x - 0.5) * (0.035 + 0.0016 * gap);
	fade *= keen * smoothstep(0.8, 3.0, gap) * smoothstep(60.0, 30.0, gap);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0), along = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = vec3(0.55, 0.68, 0.95) * across * along * fade * 0.16;
}
