extends Node
# Player preferences: video, audio, controls, accessibility. Stored in user://settings.cfg.

signal changed(key: StringName)
signal device_changed
## The controller in use was unplugged or ran flat.
signal pad_lost

const PATH := "user://settings.cfg"
const DEFAULTS := {
	quality = 2, sdfgi = true, volumetrics = true, ssr = true, ssao = true, ssil = false, glow = true,
	shadows = 2, resolution = 0.0, antialiasing = 2, vsync = true, fullscreen = true, fps_limit = 0,
	fov = 95.0, brightness = 1.0,
	volume_master = 0.9, volume_music = 0.7, volume_sfx = 0.9, volume_voice = 1.0, volume_ambience = 0.85,
	mouse_sensitivity = 1.0, aim_sensitivity = 0.8, pad_sensitivity_x = 1.0, pad_sensitivity_y = 0.8,
	invert_y = false, pad_curve = 1.8, dead_zone = 0.12, outer_zone = 0.04,
	aim_assist = 1.0, rumble = 1.0,
	toggle_crouch = false, toggle_sprint = false, toggle_aim = false,
	subtitles = true, subtitle_size = 1.0, reduce_motion = false, shake = 1.0, colour_safe = false,
	head_bob = 1.0, hud_size = 1.25,
	bindings = {}, pad_style = 0,
	# Not the player's: see AutoResolution
	auto_step = 0,
}
# resolution: share of the screen's in each direction, 0 for automatic.
# Low, Medium, High, Ultra.
const PRESETS: Array[Dictionary] = [
	{sdfgi = false, volumetrics = false, ssr = false, ssao = false, ssil = false, glow = true, shadows = 0, antialiasing = 1},
	{sdfgi = false, volumetrics = true, ssr = false, ssao = true, ssil = false, glow = true, shadows = 1, antialiasing = 1},
	{sdfgi = true, volumetrics = true, ssr = true, ssao = true, ssil = false, glow = true, shadows = 2, resolution = 0.0, antialiasing = 2},
	{sdfgi = true, volumetrics = true, ssr = true, ssao = true, ssil = true, glow = true, shadows = 3, antialiasing = 3},
]
const BUSES: Array[StringName] = [&"Music", &"Sfx", &"Voice", &"Ambience", &"UI"]

var values := DEFAULTS.duplicate(true)
## Tests and bots set this so nothing touches the player's files.
var volatile := false
var auto_resolution := AutoResolution.new()
var _authored := {}
## Another quality has another grid for the mist, made in the next picture.
var _renewed := false
var _lowpass: AudioEffectLowPassFilter

func _init() -> void:
	_make_buses()
	_read()
	Controls.pad_layout = int(num(&"pad_style"))
	Controls.install(values.bindings)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	volatile = volatile or DisplayServer.get_name() == "headless" or OS.has_feature("deep_test")
	if DisplayServer.get_name() != "headless":
		if not FileAccess.file_exists(PATH):
			_first_start()
		auto_resolution.stepped.connect(_apply_scale)
		add_child(auto_resolution)
		get_tree().root.size_changed.connect(_apply_viewport)
	apply_all()
	Input.joy_connection_changed.connect(_on_pad)

func _exit_tree() -> void:
	# Without a screen it was never put in
	if not auto_resolution.is_inside_tree():
		auto_resolution.free()

## Said once; the player's own choice stands.
func _first_start() -> void:
	var screen := DisplayServer.screen_get_size()
	var tier := tier_for(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,
		screen.x * screen.y, OS.get_memory_info().physical)
	print("First start on %s, %d x %d: quality %d" % [RenderingServer.get_video_adapter_name(), screen.x, screen.y, tier])
	values.quality = tier
	values.merge(PRESETS[tier], true)

## The quality to begin with. Cards are told by name, as Godot does not say how much memory they have.
static func tier_for(card: String, shared: bool, pixels: int, memory: int) -> int:
	# Half of the time for a picture does not depend on the size of the screen
	var fit := power(card, shared) / (0.35 + 0.65 * pixels / (3840.0 * 2160.0))
	var tier := 3 if fit >= 1.5 else (2 if fit >= 0.6 else (1 if fit >= 0.25 else 0))
	return mini(tier, 1) if memory > 0 and memory < 7e9 else tier

## A rough speed, where an RTX 3090 is 1.
static func power(card: String, shared: bool) -> float:
	var found := RegEx.create_from_string("(RTX|GTX|RX)\\s*(\\d)(\\d)(\\d)\\d").search(card.to_upper())
	var laptop := 0.7 if "LAPTOP" in card.to_upper() or "MOBILE" in card.to_upper() else 1.0
	if not found:
		return 0.12 if shared else 0.4
	var generation := int(found.get_string(2))
	if found.get_string(1) == "RX":
		# RX 6800, but RX 9070
		var tier := int(found.get_string(4 if generation == 9 else 3))
		return laptop * float({6: 0.42, 7: 0.62, 8: 0.88, 9: 1.05}.get(tier, 0.3)) * float({6: 1.0, 7: 1.2, 9: 1.9}.get(generation, 0.55))
	var base := float({5: 0.3, 6: 0.5, 7: 0.72, 8: 0.95, 9: 1.0}.get(int(found.get_string(4)), 0.3))
	return laptop * base * (0.45 if found.get_string(1) == "GTX" else float({2: 0.7, 3: 1.0, 4: 1.3, 5: 1.5}.get(generation, 1.7)))

## A pad that dies leaves its last buttons down.
func _on_pad(device: int, connected: bool) -> void:
	if connected or not Controls.pad_active or device != Controls.pad_id:
		return
	Controls.pad_active = false
	for id: String in Controls.TABLE:
		Input.action_release(id)
	device_changed.emit()
	pad_lost.emit()

func _input(event: InputEvent) -> void:
	if Controls.note_device(event):
		device_changed.emit()

func num(key: StringName) -> float:
	return float(values[key])

func on(key: StringName) -> bool:
	return bool(values[key])

func put(key: StringName, value: Variant) -> void:
	values[key] = value
	if key == &"quality":
		for k: String in PRESETS[int(value)]:
			values[k] = PRESETS[int(value)][k]
	if key == &"pad_style":
		# A new layout starts clean, or old changes would leave two moves on one button.
		for bound: String in values.bindings.keys():
			if bound.ends_with("/1"):
				values.bindings.erase(bound)
		Controls.pad_layout = int(value)
		Controls.install(values.bindings)
	_apply(key)
	changed.emit(key)
	save()

func bind(action: StringName, device: int, codes: Array) -> void:
	values.bindings["%s/%d" % [action, device]] = codes
	Controls.install(values.bindings)
	changed.emit(&"bindings")
	save()

func reset_bindings() -> void:
	values.bindings = {}
	Controls.install({})
	changed.emit(&"bindings")
	save()

func save() -> void:
	if volatile:
		return
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("settings", key, values[key])
	file.save(PATH)

func _read() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		take(file)

func take(file: ConfigFile) -> void:
	for key: String in DEFAULTS:
		var value: Variant = file.get_value("settings", key, DEFAULTS[key])
		# A number saved as another number type is fine; anything else is ignored.
		var numeric := (value is float or value is int) and (DEFAULTS[key] is float or DEFAULTS[key] is int)
		if typeof(value) == typeof(DEFAULTS[key]) or numeric:
			values[key] = value
	# Before there was "pad_style", the first layout was the classic one, and nobody can tell now who chose it. Only
	# those who put their own buttons on top of it keep it.
	if not file.has_section_key("settings", "pad_style") and int(file.get_value("settings", "pad_layout", 0)) == 0 \
			and values.bindings.keys().any(func(key: String) -> bool: return key.ends_with("/1")):
		values.pad_style = Controls.CLASSIC

func _make_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Sfx"), _lowpass)

## 0 = normal hearing, 1 = nearly gone. Used for low health and blasts.
func muffle(amount: float) -> void:
	_lowpass.cutoff_hz = lerpf(20000.0, 700.0, pow(clampf(amount, 0.0, 1.0), 0.4))

func apply_all() -> void:
	for key: String in DEFAULTS:
		if key != "quality":
			_apply(StringName(key))

func _apply(key: StringName) -> void:
	if key.begins_with("volume_"):
		var bus: String = key.trim_prefix("volume_").capitalize()
		var level := num(key)
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), level * level)
		if key == &"volume_sfx":
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(&"UI"), level * level)
		return
	if DisplayServer.get_name() == "headless":
		return
	match key:
		&"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on(key) else DisplayServer.VSYNC_DISABLED)
			_apply_limit()
		&"fullscreen":
			if not OS.has_feature("editor") or on(key):
				_apply_window()
		&"fps_limit":
			_apply_limit()
		&"resolution", &"antialiasing", &"shadows", &"quality":
			_apply_viewport()
	if key in [&"quality", &"sdfgi", &"volumetrics", &"ssr", &"ssao", &"ssil", &"glow", &"brightness"]:
		_renewed = key == &"quality"
		for env: Environment in _authored.keys():
			apply_environment(env)
		if _renewed:
			await RenderingServer.frame_post_draw
			_renewed = false
			for env: Environment in _authored.keys():
				apply_environment(env)

## Vertical sync keeps the pace by itself. A limit of 60 besides, on a screen that shows 59.997, drops a picture every few seconds.
func _apply_limit() -> void:
	var limit := int(num(&"fps_limit"))
	Engine.max_fps = 0 if on(&"vsync") and limits_nothing(limit, DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())) else limit

static func limits_nothing(limit: int, refresh: float) -> bool:
	return limit > 0 and refresh > 0.0 and limit > refresh - 2.0

func _apply_window() -> void:
	if OS.get_cmdline_args().has("--resolution") or OS.get_cmdline_args().has("--script"):
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if on(&"fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

## Apart from the rest: setting the shadows anew, even to what they are, has the engine make a hundred shaders again.
func _apply_scale() -> void:
	var fixed := num(&"resolution")
	var scale := fixed if fixed > 0.0 else auto_resolution.scale()
	var view := get_viewport()
	# FSR 1 and not 2, which needs its own version of every shader: a pause at the first change, and at much that is new to the eye.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	# Of 0 to 2, 2 the softest. The engine's 0.2 makes thin rails and gratings shimmer twice as much as at full size.
	view.fsr_sharpness = 2.0
	view.scaling_3d_scale = scale

func _apply_viewport() -> void:
	var view := get_viewport()
	if not view:
		return
	var fixed := num(&"resolution")
	if auto_resolution.active != (fixed <= 0.0):
		auto_resolution.active = fixed <= 0.0
	_apply_scale()
	var aa := int(num(&"antialiasing"))
	view.use_taa = false
	view.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_SMAA][aa]
	# The dearest smoothing costs a tenth and more, and is the first thing Automatic goes without.
	view.msaa_3d = Viewport.MSAA_2X if aa >= 3 and fixed > 0.0 else Viewport.MSAA_DISABLED
	# Bounced light at half size cannot be told from full size on a screen this fine, and saves up to a tenth.
	RenderingServer.gi_set_use_half_resolution(get_tree().root.size.y > 1300)
	var level := int(num(&"shadows"))
	var atlas: int = [2048, 4096, 4096, 8192][level]
	view.positional_shadow_atlas_size = atlas
	RenderingServer.directional_shadow_atlas_set_size(atlas, true)
	var filter: int = [0, 2, 3, 4][level]
	RenderingServer.positional_soft_shadow_filter_set_quality(filter as RenderingServer.ShadowQuality)
	RenderingServer.directional_soft_shadow_filter_set_quality(filter as RenderingServer.ShadowQuality)

## Apply quality to an authored Environment. Effects the artist left off stay off.
## Levels call this for their WorldEnvironment; call it again when swapping environments.
func apply_environment(env: Environment) -> void:
	if not env:
		return
	if not _authored.has(env):
		_authored[env] = {
			sdfgi = env.sdfgi_enabled, volumetrics = env.volumetric_fog_enabled, sky = env.volumetric_fog_sky_affect, ssr = env.ssr_enabled,
			ssao = env.ssao_enabled, ssil = env.ssil_enabled, glow = env.glow_enabled,
			fog = env.fog_enabled, ambient = env.ambient_light_energy, adjust = env.adjustment_brightness,
		}
	var was: Dictionary = _authored[env]
	env.sdfgi_enabled = was.sdfgi and on(&"sdfgi")
	env.volumetric_fog_enabled = was.volumetrics and on(&"volumetrics")
	# In the picture in which the engine throws the mist away the sky still asks for it and gets pure white. So the sky does not ask then,
	# nor where there is no mist, as when somebody steps from the mist into the open.
	env.volumetric_fog_sky_affect = was.sky if env.volumetric_fog_enabled and not _renewed else 0.0
	env.ssr_enabled = was.ssr and on(&"ssr")
	env.ssao_enabled = was.ssao and on(&"ssao")
	env.ssil_enabled = was.ssao and on(&"ssil")
	env.glow_enabled = was.glow and on(&"glow")
	# Without global illumination dark rooms would go black, so lift the ambient a little.
	env.ambient_light_energy = was.ambient * (1.6 if was.sdfgi and not env.sdfgi_enabled else 1.0)
	env.adjustment_enabled = env.adjustment_enabled or num(&"brightness") != 1.0
	env.adjustment_brightness = was.adjust * num(&"brightness")

func forget_environments() -> void:
	_authored.clear()

## Vertical degrees from the 16:9 horizontal setting.
func vertical_fov() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(num(&"fov")) * 0.5) * 9.0 / 16.0))

## amounts 0..1. Patterns live with the things that cause them.
func rumble(weak: float, strong: float, time: float) -> void:
	var gain := num(&"rumble")
	if gain <= 0.0 or not Controls.pad_active:
		return
	Input.start_joy_vibration(Controls.pad_id, clampf(weak * gain, 0, 1), clampf(strong * gain, 0, 1), time)
