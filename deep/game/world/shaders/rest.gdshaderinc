// What moves takes its pattern along: it is laid by the place in the world where the thing stood when RestPaint.hold (world/rest_paint.gd)
// was told of it, so it looks as it always did standing still. Everything else lies where it is, and rest_turn is 0.
// 4 and 5: the lamps, dials and rims that share a mesh with these have the numbers below.
instance uniform vec4 rest_turn : instance_index(4) = vec4(0.0);
instance uniform vec3 rest_at : instance_index(5) = vec3(0.0);

bool moves() { return rest_turn != vec4(0.0); }

vec3 turned_by(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

vec3 rest_place(vec3 at, mat4 model) {
	if (!moves()) return (model * vec4(at, 1.0)).xyz;
	return rest_at + turned_by(rest_turn, at * vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz)));
}

vec3 rest_normal(vec3 n, mat3 model_normal) { return moves() ? turned_by(rest_turn, n) : normalize(model_normal * n); }

// From how it lay at rest to how it lies now, and back. Only for what moves().
vec3 rest_to_now(vec3 v, mat3 model_normal) { return normalize(model_normal * turned_by(vec4(-rest_turn.xyz, rest_turn.w), v)); }
vec3 now_to_rest(vec3 v, mat3 model_normal) { return normalize(turned_by(rest_turn, v * model_normal)); }
