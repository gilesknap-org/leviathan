shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "eye.gdshaderinc"
uniform mat3 turn = mat3(1.0);	// world to eye
uniform vec3 centre;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 d = normalize(turn * (world - centre)), ray = normalize(turn * (world - CAMERA_POSITION_WORLD));
	float gloss;
	vec3 c = eye_light(d, ray, gloss);
	vec2 wave = texture(fibres, world.xy * 0.05 + TIME * 0.003).xy - 0.5;
	NORMAL = normalize(NORMAL + vec3(wave * 0.05, 0.0));
	ALBEDO = c * 0.12;
	EMISSION = c;
	ROUGHNESS = gloss + 0.03;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0; CLEARCOAT_ROUGHNESS = 0.02;
}
