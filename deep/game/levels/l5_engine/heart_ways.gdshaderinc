// Where people walk through the heart: engine_heart_cut.gd sets it.
// Capsules: one end and the radius, the other end
uniform vec4 cut_from[20];
uniform vec3 cut_to[20];
uniform int cuts = 0;
// The deck's box
uniform vec3 box_lo = vec3(0.0);
uniform vec3 box_hi = vec3(0.0);

// Metres to the nearest opening; less than nothing inside one.
float to_way(vec3 wpos) {
	float d = 99.0;
	for (int i = 0; i < cuts; i++) {
		vec3 way = cut_to[i] - cut_from[i].xyz;
		float t = clamp(dot(wpos - cut_from[i].xyz, way) / dot(way, way), 0.0, 1.0);
		d = min(d, distance(wpos, cut_from[i].xyz + way * t) - cut_from[i].w);
	}
	vec3 past = max(box_lo - wpos, wpos - box_hi);
	d = min(d, max(past.x, max(past.y, past.z)));
	d += 0.12 * sin(wpos.x * 2.3 + wpos.y * 1.7) * sin(wpos.z * 2.9 + wpos.y);
	return d;
}
