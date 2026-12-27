class_name Transit extends CanvasLayer
# Fade to black between scenes. While a level is read, a faint light moves in the black as it does under water, with the level's name
# and a line that grows. Everything that can be is read in a thread, so that it keeps moving.

const LIGHT := "
shader_type canvas_item;
uniform float at = 0.0;
uniform float strength = 0.0;
uniform float ratio = 1.78;

float veil(vec2 p, float t, float edge) {
	float v = 0.0;
	for (int i = 0; i < 4; i++) {
		p += vec2(sin(p.y * 1.7 + t * 0.31 + float(i)), cos(p.x * 1.3 - t * 0.23 + float(i) * 1.9)) * 0.55;
		v += 1.0 / (0.35 + abs(sin(p.x + p.y * 0.6)) * edge);
	}
	return v * 0.25;
}

void fragment() {
	vec2 p = vec2(UV.x * ratio, UV.y);
	float light = pow(veil(p * vec2(2.2, 4.4), at, 1.5) * veil(p * vec2(3.4, 6.0) + vec2(3.0, 1.0), at * 1.3, 1.6), 1.5);
	light = light / (1.0 + light * 0.3) + 0.12;
	// From below and the left, where the name stands, and gone towards the top
	light *= smoothstep(0.1, 1.2, UV.y) * smoothstep(1.5, 0.0, UV.x);
	// A grain too fine to see, or so dark a slope shows its steps
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) / 255.0;
	COLOR = vec4((vec3(0.072, 0.168, 0.182) * light + grain) * strength, 1.0);
}
"
## What the scripts of each level ask for as they start: {level: [path, ...]}. Written by tests/loading.gd.
const NEEDS := "res://core/needs.json"
## How the line is shared out: the level's own file against one of its needs.
const SCENE_WEIGHT := 12.0

var _cover := ColorRect.new()
var _water := ShaderMaterial.new()
var _mark := ColorRect.new()
var _word := Look.label("", 26, Look.DIM)
var _clock := 0.0
var _strength := 0.0
var _reading := false
var _share := 0.0
var _done := 0

func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shader := Shader.new()
	shader.code = LIGHT
	_water.shader = shader
	_cover.material = _water
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.modulate.a = 0.0
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	_mark.color = Color("d8923a")
	_mark.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_mark.position = Vector2(96, -96)
	_mark.size = Vector2(0, 2)
	_cover.add_child(_mark)
	_word.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_word.position = Vector2(96, -146)
	_word.modulate.a = 0.0
	_cover.add_child(_word)
	set_process(false)

func _process(delta: float) -> void:
	# After a standstill it goes on from where it was, without a leap
	var step := minf(delta, 0.05)
	_clock += step
	_strength = move_toward(_strength, 1.0 if _reading else 0.0, step * (1.2 if _reading else 5.0))
	_water.set_shader_parameter(&"at", _clock)
	_water.set_shader_parameter(&"strength", _strength)
	_water.set_shader_parameter(&"ratio", _cover.size.x / maxf(_cover.size.y, 1.0))
	_word.modulate.a = _strength
	_mark.modulate.a = _strength
	_mark.size.x = lerpf(_mark.size.x, 240.0 * _share, 1.0 - exp(-4.0 * step))

func close(time: float) -> void:
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_share = 0.0
	_mark.size.x = 0.0
	set_process(true)
	await create_tween().tween_property(_cover, "modulate:a", 1.0, time).finished

func open(time: float) -> void:
	_reading = false
	while _strength > 0.0:
		await get_tree().process_frame
	set_process(false)
	await create_tween().tween_property(_cover, "modulate:a", 0.0, time).finished
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE

## The scene at `path`, and in `needs` what its scripts will want, for the caller to keep: what nobody holds is read again.
func load_scene(path: String, id: StringName, title: String, needs: Array[Resource]) -> PackedScene:
	# Without a screen there is nothing to keep moving, so it loads in one go.
	if DisplayServer.get_name() == "headless":
		return load(path)
	_word.text = title
	_reading = true
	var wanted := needs_of(id)
	var whole := wanted.size() + SCENE_WEIGHT
	# One loading thread, not several: with several, two of them could load the same rock at once, and Godot crashed.
	if ResourceLoader.load_threaded_request(path) != OK:
		return load(path)
	var progress := []
	while ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_share = progress[0] * SCENE_WEIGHT / whole
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene and _opens_with_scene(scene.get_state()):
		# It begins under the black, before the rest is read (Warmup), and whoever plays is in it: half a second each
		wanted.append(Staging.SUIT_MARLOW)
		if Coop.active:
			wanted.append(Staging.SUIT_MOSS)
	_done = 0
	var reader := Thread.new()
	reader.start(_read.bind(wanted))
	while reader.is_alive():
		_share = (SCENE_WEIGHT + _done) / whole
		await get_tree().process_frame
	needs.assign(reader.wait_to_finish())
	_share = 1.0
	return scene

static func _opens_with_scene(state: SceneState) -> bool:
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"intro_cutscene":
			return true
	return false

static func needs_of(id: StringName) -> PackedStringArray:
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(NEEDS)) if FileAccess.file_exists(NEEDS) else null
	return PackedStringArray(all.get(String(id), [])) if all is Dictionary else PackedStringArray()

func _read(paths: PackedStringArray) -> Array[Resource]:
	var out: Array[Resource] = []
	for path in paths:
		if ResourceLoader.exists(path):
			out.append(load(path))
		# The artist's own file, which the finished game goes without, comes before the kit's
		var own := path.replace("world/kit/", "models/props/").replace(".res", ".glb")
		if own != path and ResourceLoader.exists(own):
			out.append(load(own))
		_done += 1
	return out
