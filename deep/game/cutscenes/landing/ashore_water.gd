extends ColorRect
# Water slipping down the eye. The head of each run refracts more strongly than its thinning tail.
const WATER := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D picture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float age;

void fragment() {
	vec2 p = SCREEN_UV;
	float lane = floor(p.x * 13.0);
	float seed = fract(sin(lane * 42.51) * 172.38);
	float head = seed * 0.7 - 0.28 + pow(age * (0.29 + seed * 0.26), 1.8);
	float y = head - p.y;
	float x = fract(p.x * 13.0) - 0.25 - 0.5 * seed + 0.036 * sin(p.y * 45.0 + lane);
	float radius = 0.085 * (1.0 - smoothstep(0.0, 0.62, y)) + 0.095 * exp(-abs(y) * 53.0);
	float lens = (1.0 - smoothstep(0.0, radius + 0.001, abs(x))) * smoothstep(-0.025, 0.0, y);
	float wet = 1.0 - smoothstep(1.05, 2.85, age);
	vec2 uv = p + vec2(x, -0.035) * lens * wet * 0.34;
	float blur = 1.0 - smoothstep(0.16, 1.5, age);
	vec3 c = textureLod(picture, uv, 4.1 * blur + lens * wet * 2.0).rgb;
	COLOR = vec4(c * (1.0 + wet * lens * x * 3.0), 1.0);
}"""

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = WATER
	material = mat
	hide()

func at(t: float) -> void:
	visible = t >= 0.0 and t < 2.85
	if visible:
		(material as ShaderMaterial).set_shader_parameter("age", t)
