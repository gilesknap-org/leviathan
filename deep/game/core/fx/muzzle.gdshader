shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D jets : filter_linear_mipmap, repeat_disable;
uniform float depth = 1.0;
instance uniform vec4 shot; // atlas index, roll, elapsed fraction, intensity
instance uniform bool wide = false;
instance uniform bool plasma = false;

varying vec2 tile;
varying vec2 gas;

void vertex() {
	// Face the lens. Bring only the first-person plume as close as the
	// view model. Both the origin and size move so the projection holds.
	VERTEX = depth * (MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0));
	tile = vec2(mod(shot.x, 4.0), floor(shot.x * 0.25));
	float a = (wide ? 2.36 + sin(shot.y) * 0.51 : shot.y) + 0.19 * shot.z;
	vec2 p = UV - 0.5;
	gas = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p / (0.83 + 0.22 * shot.z);
}

vec3 jet(vec2 p, vec2 cell) {
	return texture(jets, (cell + 0.5 + clamp(p, vec2(-0.49), vec2(0.49))) * 0.25).rgb;
}

void fragment() {
	vec3 heat = jet(gas, tile);
	// The side ports vent across the barrel. A second overlapping lobe
	// gives the twin barrels a thicker and less symmetrical front.
	vec2 port = (UV - 0.5) * vec2(1.0, 2.38);
	port.y += port.x * 0.4;
	vec2 p = wide ? vec2(gas.x + gas.y * 0.38, -gas.y + gas.x * 0.3) : port;
	vec3 extra = jet(p, mod(tile + vec2(1.0, 2.0), vec2(4.0)));
	heat += extra * (wide ? 0.89 : 0.51);
	float core = 1.0 - smoothstep(0.034, wide ? 0.181 : 0.13, length(gas) - heat.g * 0.023);
	float life = 1.0 - smoothstep(0.48, 1.0, shot.z);
	vec3 veil = plasma ? vec3(0.03, 0.23, 0.91) : vec3(1.38, 0.235, 0.019);
	vec3 flame = plasma ? vec3(0.20, 0.63, 1.0) : vec3(1.0, 0.63, 0.11);
	ALBEDO = veil * heat.r + flame * heat.g * (1.91 * life) + vec3(3.0 * (heat.b + core) * life);
	ALPHA = shot.w * life;
}
