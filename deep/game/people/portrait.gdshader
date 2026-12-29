shader_type spatial;

uniform sampler2D pigment : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;

void fragment() {
	vec3 paint = texture(pigment, UV).rgb * tint.rgb;
	vec3 orm = texture(surface, UV).rgb;
	ALBEDO = paint * mix(0.46, 0.95, orm.r);
	NORMAL_MAP = texture(relief, UV).rgb;
	ROUGHNESS = clamp(rough * orm.g + 0.11, 0.21, 0.86);
	AO = orm.r;
	SPECULAR = 0.27;
}

// Roll off strong direct light before bloom erases the face. Scale all three
// channels together to keep the colour of the lamp and the actor's complexion.
void light() {
	vec3 incident = ATTENUATION * LIGHT_COLOR / PI;
	float peak = max(incident.r, max(incident.g, incident.b));
	// A grazing light and a dark complexion have much more headroom.
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	float shoulder = mix(0.18, 1.36, smoothstep(0.10, 0.32, ALBEDO.r));
	vec3 light_in = incident / (1.0 + shoulder * peak * (0.55 + 0.45 * facing));
	float nl = dot(NORMAL, LIGHT);
	vec3 wrap = vec3(0.15, 0.075, 0.045);
	vec3 diffuse = max((nl + wrap) / (1.0 + wrap), vec3(0.0));
	DIFFUSE_LIGHT += light_in * diffuse;
	float nh = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float sheen = pow(nh, mix(125.0, 12.0, ROUGHNESS));
	SPECULAR_LIGHT += light_in * sheen * (1.0 - ROUGHNESS) * 0.105 * max(0.0, nl);
}
