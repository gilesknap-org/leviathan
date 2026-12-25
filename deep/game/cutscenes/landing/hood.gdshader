shader_type canvas_item;
// The black of a hood that the lens flies into from behind and looks out of. Never the whole picture: down the right side
// a strip of the lit wheelhouse stays in sight all the way, and that is what carries the eye over.
uniform float closing : hint_range(0.0, 1.0) = 0.0;   // the dark in the hood's lee grows until only the strip is left
uniform float opening : hint_range(0.0, 1.0) = 0.0;   // from that strip the hem draws away to the left and out of sight
uniform float strip = 0.19;                           // of the picture's width
uniform float wide = 1.78;

void fragment() {
	vec2 at = vec2((1.0 - UV.x) * wide, UV.y - 0.47);   // from the strip across
	float clear = strip * wide, black;
	if (opening <= 0.0) {
		// The shadow of the hood comes in from the far side, wide and soft at first
		float shut = closing * closing * (3.0 - 2.0 * closing), soft = mix(1.1, 0.07, shut);
		float edge = mix(wide + 1.1, clear, shut) + at.y * at.y * 0.25;
		black = smoothstep(edge - soft, edge, at.x);
	} else {
		// The hem hangs in shallow folds
		float grown = opening * opening * (3.0 - 2.0 * opening);
		float hem = clear + grown * (wide * 1.45 + 0.1) - at.y * at.y * mix(-0.25, 1.1, min(opening * 3.0, 1.0));
		hem += 0.012 * sin(at.y * 21.0 + 0.6) + 0.006 * sin(at.y * 47.0);
		black = smoothstep(hem - 0.07 - 0.14 * grown, hem, at.x);
	}
	COLOR = vec4(0.004, 0.003, 0.002, black);
}
