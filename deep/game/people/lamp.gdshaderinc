// PlayerView places the near spot beside the hands in camera space. Only
// compress light from this direction, so coloured side lights keep their range.
varying vec3 to_lamp;
varying float dielectric;

float fifth(float x) {
	return x*x*x*x*x;
}

void light() {
	vec3 incident = ATTENUATION * LIGHT_COLOR / PI;
	float nl = max(0.0, dot(NORMAL, LIGHT));
	float nv = max(0.0001, dot(NORMAL, VIEW));
	vec3 half_direction = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, half_direction), 0.0);
	float lh = max(dot(LIGHT, half_direction), 0.0);
	float a = max(0.003, ROUGHNESS * ROUGHNESS);
	float a2 = a*a;
	float denominator = 1.0 - nh*nh + a2*nh*nh;
	float distribution = a2 / (denominator * denominator);
	float masking = 0.5 / max(0.00001, mix(2.0*nl*nv, nl+nv, a));
	vec3 spec = mix(vec3(dielectric), ALBEDO, METALLIC);
	spec += (1.0 - spec) * fifth(1.0 - lh);
	float edge = 2.0 * ROUGHNESS * lh*lh - 0.5;
	float diffuse = (1.0 + edge * fifth(1.0-nl)) * (1.0 + edge * fifth(1.0-nv));
	if (!LIGHT_IS_DIRECTIONAL && dot(LIGHT, to_lamp) > 0.99994) {
		float gain = max(incident.r, max(incident.g, incident.b));
		float room = dot(ALBEDO * DIFFUSE_LIGHT, vec3(0.30, 0.59, 0.11));
		float headroom = mix(1.55, 0.87, smoothstep(0.12, 0.43, ALBEDO.r));
		headroom *= 1.0 - 0.92 * smoothstep(0.35, 0.92, room);
		float shoulder = smoothstep(0.33, 1.22, room) * smoothstep(0.18, 0.8, gain * nl);
		DIFFUSE_LIGHT *= 1.0 - 0.53 * shoulder;
		SPECULAR_LIGHT *= 1.0 - 0.53 * shoulder;
		float above = max(gain - 0.08, 0.0);
		incident *= (gain - above + above / (1.0 + above / headroom)) / max(gain, 0.00001);
	}
	DIFFUSE_LIGHT += incident * (nl * diffuse);
	SPECULAR_LIGHT += incident * spec * (1.19 * SPECULAR_AMOUNT * nl * distribution * masking);
}
