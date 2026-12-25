shader_type spatial;
// Pilot lamps on a cable: a slow wave of light runs along them toward the breaker they belong to.
instance uniform vec3 colour : source_color = vec3(1.0);
instance uniform float lit = 0.0;
// Metres along the cable; below zero the lamp burns steadily.
instance uniform float along = -1.0;
void fragment() {
	float wave = along < 0.0 ? 1.0 : 0.45 + 1.1 * pow(1.0 - fract((TIME * 7.0 - along) / 22.0), 6.0);
	ALBEDO = mix(vec3(0.12), colour, 0.35); ROUGHNESS = 0.2;
	EMISSION = colour * colour * 2.2 * lit * wave;
}
