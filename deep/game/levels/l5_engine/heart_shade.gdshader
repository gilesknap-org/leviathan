shader_type spatial;
// The shadow of the sculptor's heart, with the same openings: engine_still.gd. The far side of her throws it, or it would lie on the lit side
// whenever she draws in.
render_mode cull_front;
#include "res://levels/l5_engine/heart_ways.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (to_way(wpos) < 0.0) { discard; }
}
