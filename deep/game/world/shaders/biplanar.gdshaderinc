// Projects a texture along the two axes a surface faces most: close to triplanar for two thirds of the cost.
struct Planes {
	vec2 uv_a; vec2 uv_b;
	vec2 dxa; vec2 dya; vec2 dxb; vec2 dyb;
	ivec3 a; ivec3 b;
	float wa; float wb;
};

vec2 plane_uv(vec3 p, int axis) {
	return axis == 0 ? vec2(p.z, -p.y) : (axis == 1 ? p.xz : vec2(p.x, -p.y));
}

Planes planes(vec3 p, vec3 n, vec3 dx, vec3 dy) {
	Planes o;
	vec3 m = abs(n);
	int ma = (m.x > m.y && m.x > m.z) ? 0 : (m.y > m.z ? 1 : 2);
	int mi = (m.x < m.y && m.x < m.z) ? 0 : (m.y < m.z ? 1 : 2);
	int me = 3 - ma - mi;
	o.uv_a = plane_uv(p, ma); o.dxa = plane_uv(dx, ma); o.dya = plane_uv(dy, ma);
	o.uv_b = plane_uv(p, me); o.dxb = plane_uv(dx, me); o.dyb = plane_uv(dy, me);
	o.a = ivec3(ma); o.b = ivec3(me);
	vec2 w = clamp((vec2(m[ma], m[me]) - 0.5773) / (1.0 - 0.5773), 0.0, 1.0);
	w = pow(w, vec2(0.75)) + vec2(1e-4, 0.0);
	o.wb = w.y / (w.x + w.y);
	// A second plane that hardly shows is not worth reading
	o.wb = max(o.wb - 0.12, 0.0) / 0.76 * (o.wb < 0.5 ? 1.0 : 0.0) + (o.wb < 0.5 ? 0.0 : 0.5); o.wa = 1.0 - o.wb;
	return o;
}

// Godot insists that every sampler passed to one function has the same hints, hence two of these.
vec4 sample_color(sampler2D t, Planes o, float s) {
	vec4 c = textureGrad(t, o.uv_a * s, o.dxa * s, o.dya * s) * o.wa;
	if (o.wb > 0.02) c += textureGrad(t, o.uv_b * s, o.dxb * s, o.dyb * s) * o.wb;
	return c;
}

vec4 sample_noise(sampler2D t, Planes o, float s) {
	vec4 c = textureGrad(t, o.uv_a * s, o.dxa * s, o.dya * s) * o.wa;
	if (o.wb > 0.02) c += textureGrad(t, o.uv_b * s, o.dxb * s, o.dyb * s) * o.wb;
	return c;
}

// Only the broad shapes of a noise map: its small octaves are left out by reading a coarser level.
vec4 sample_soft(sampler2D t, Planes o, float s, float lod) {
	vec4 c = textureLod(t, o.uv_a * s, lod) * o.wa;
	if (o.wb > 0.02) c += textureLod(t, o.uv_b * s, lod) * o.wb;
	return c;
}

// Tangent normal of one plane turned into world space around n.
vec3 plane_normal(vec2 t, int axis, vec3 n) {
	vec3 d = axis == 0 ? vec3(0.0, t.y, t.x) : (axis == 1 ? vec3(t.x, 0.0, -t.y) : vec3(t.x, t.y, 0.0));
	return normalize(n + d);
}

// Packed map: normal xy, roughness, height. Returns the world normal, writes the rest.
vec3 sample_nrh(sampler2D t, Planes o, float s, vec3 n, float strength, out vec2 rough_height) {
	vec4 a = textureGrad(t, o.uv_a * s, o.dxa * s, o.dya * s);
	vec3 r = plane_normal((a.xy * 2.0 - 1.0) * strength, o.a.x, n) * o.wa;
	rough_height = a.zw * o.wa;
	if (o.wb > 0.02) {
		vec4 b = textureGrad(t, o.uv_b * s, o.dxb * s, o.dyb * s);
		r += plane_normal((b.xy * 2.0 - 1.0) * strength, o.b.x, n) * o.wb;
		rough_height += b.zw * o.wb;
	} else {
		rough_height /= o.wa;
	}
	return normalize(r);
}
