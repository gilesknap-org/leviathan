shader_type canvas_item;
// The black of a hood that the lens flies into from behind and looks out of. Never the whole picture: down the right side
// a strip of the lit wheelhouse stays in sight all the way, and that is what carries the eye over.
uniform float closing : hint_range(0.0, 1.0) = 0.0;   // the back of the hood grows until only the strip is left
uniform float opening : hint_range(0.0, 1.0) = 0.0;   // from that strip the hem draws away to the left and out of sight
uniform float strip = 0.11;                           // of the picture's width
uniform float wide = 1.78;

void fragment() {
	vec2 at = vec2((1.0 - UV.x) * wide, UV.y - 0.47);   // from the strip across
	float clear = strip * wide, black;
	if (opening <= 0.0) {
		// A round back, its middle ahead of us and a little to the left
		float reach = mix(0.0, 1.62, closing * closing);
		vec2 middle = vec2(mix(0.5 * wide, clear + 1.62, closing), 0.04);
		black = smoothstep(reach, reach - mix(0.16, 0.06, closing) , length((at - middle) * vec2(1.0, 0.82))) * smoothstep(0.0, 0.35, closing);
	} else {
		// The hem hangs in shallow folds
		float grown = opening * opening * (3.0 - 2.0 * opening);
		float hem = clear + grown * (wide * 1.45 + 0.1) - at.y * at.y * mix(-0.25, 1.1, min(opening * 3.0, 1.0));
		hem += 0.012 * sin(at.y * 21.0 + 0.6) + 0.006 * sin(at.y * 47.0);
		black = smoothstep(hem - 0.07 - 0.14 * grown, hem, at.x);
	}
	COLOR = vec4(0.004, 0.003, 0.002, black);
}
