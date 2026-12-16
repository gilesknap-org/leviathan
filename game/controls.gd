extends PanelContainer

signal done(saved: bool)
const LABELS := ["Forward", "Back", "Left", "Right", "Use", "Hint", "Use on pad", "Hint on pad"]
const DEFAULTS := [KEY_W, KEY_S, KEY_A, KEY_D, KEY_E, KEY_H, JOY_BUTTON_A, JOY_BUTTON_Y]
const PAD_NAMES := ["A","B","X","Y","Back","Guide","Start","L3","R3","LB","RB","Up","Down","Left","Right"]
var keys := DEFAULTS.duplicate()
var buttons: Array[Button] = []
var waiting := -1
var status := Label.new()
var config: ConfigFile
var profile_path: String
var window_focused := true
var volume := HSlider.new()
var voice_volume := HSlider.new()
var voice_label := Label.new()
var fullscreen := CheckBox.new()

func build(prefs: ConfigFile, style: StyleBoxFlat, path: String) -> void:
	profile_path = path
	var window := get_window()
	window_focused = window.has_focus() or DisplayServer.get_name() == "headless"
	window.focus_entered.connect(func(): window_focused = true)
	window.focus_exited.connect(func(): window_focused = false)
	config = prefs
	add_theme_stylebox_override("panel",style)
	position = Vector2(56,42)
	var fields := VBoxContainer.new()
	fields.custom_minimum_size.x = 350
	fields.add_theme_constant_override("separation",5)
	add_child(fields)
	var heading := Label.new()
	heading.text = "Controls and sound"
	heading.add_theme_font_size_override("font_size",23)
	fields.add_child(heading)
	for i in keys.size():
		keys[i] = config.get_value("bindings",str(i),DEFAULTS[i])
		var button := Button.new()
		button.custom_minimum_size.y = 35
		button.pressed.connect(rebind.bind(i))
		fields.add_child(button)
		buttons.append(button)
	var sound := Label.new()
	sound.text = "Master volume"
	fields.add_child(sound)
	volume.max_value = 100
	volume.value_changed.connect(_volume)
	volume.value = config.get_value("settings","volume",80)
	_volume(volume.value)
	fields.add_child(volume)
	fields.add_child(voice_label)
	voice_volume.max_value = 1.0
	voice_volume.step = 0.1
	voice_volume.value = config.get_value("settings","voice_volume",0.8)
	voice_volume.value_changed.connect(_voice_level)
	_voice_level(voice_volume.value)
	fields.add_child(voice_volume)
	fullscreen.text = "Full screen"
	fullscreen.toggled.connect(_fullscreen)
	fullscreen.button_pressed = config.get_value("settings","fullscreen",false)
	fields.add_child(fullscreen)
	status.custom_minimum_size.y = 28
	fields.add_child(status)
	var reset := Button.new()
	reset.text = "Restore default bindings"
	reset.pressed.connect(func():
		keys = DEFAULTS.duplicate()
		refresh())
	fields.add_child(reset)
	var back := Button.new()
	back.text = "Save and return"
	back.pressed.connect(save)
	fields.add_child(back)
	refresh()
	hide()

func refresh() -> void:
	for i in buttons.size():
		buttons[i].text = LABELS[i]+"      /      "+binding(i)

func binding(i: int) -> String:
	if i < 6:
		return OS.get_keycode_string(keys[i])
	return PAD_NAMES[keys[i]] if keys[i]<PAD_NAMES.size() else "Button "+str(keys[i])

func _volume(value: float) -> void:
	AudioServer.set_bus_mute(0,value == 0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,value/100.0)))

func _voice_level(value: float) -> void:
	var level := "Captions only" if value == 0 else "%d%%" % roundi(value*100)
	voice_label.text = "AI-generated story voice   ·   " + level

func _fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)

func open() -> void:
	show()
	status.text = ""
	buttons[0].grab_focus()

func store_settings() -> void:
	for i in keys.size():
		config.set_value("bindings",str(i),keys[i])
	config.set_value("settings","volume",volume.value)
	config.set_value("settings","voice_volume",voice_volume.value)
	config.set_value("settings","fullscreen",fullscreen.button_pressed)

func save() -> void:
	store_settings()
	hide()
	done.emit(config.save(profile_path) == OK)

func rebind(index: int) -> void:
	waiting = index
	status.text = ("Press a key" if index < 6 else "Press a pad button")+"   ·   Esc or B cancels"

func _input(event: InputEvent) -> void:
	if not window_focused:
		# Stop background pad events before they can activate menu buttons.
		get_viewport().set_input_as_handled()
		return
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if waiting < 0:
		if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START):
			get_viewport().set_input_as_handled()
			save()
		return
	get_viewport().set_input_as_handled()
	var cancel_pad: bool = event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]
	if cancel_pad or (event is InputEventKey and event.keycode == KEY_ESCAPE):
		waiting = -1
		status.text = ""
		return
	var code := -1
	if waiting < 6 and event is InputEventKey:
		code = event.physical_keycode
	elif waiting >= 6 and event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_GUIDE:
			status.text = "Reserved button. Try another."
			return
		code = event.button_index
	if code <= 0 and not (code == 0 and waiting >= 6):
		return
	var previous := keys.find(code)
	if previous >= 0:
		keys[previous] = keys[waiting]
	keys[waiting] = code
	waiting = -1
	status.text = ""
	refresh()

func pressed(event: InputEvent, index: int) -> bool:
	return (event is InputEventKey and event.physical_keycode == keys[index]) or (event is InputEventJoypadButton and event.button_index == keys[index+2])

func movement() -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(keys[3]))-int(Input.is_physical_key_pressed(keys[2])),
		int(Input.is_physical_key_pressed(keys[1]))-int(Input.is_physical_key_pressed(keys[0])))

func switch_key() -> int:
	for code in [KEY_TAB,KEY_Q,KEY_R,KEY_F,KEY_C,KEY_V,KEY_T]:
		if code not in keys.slice(0,6):
			return code
	return KEY_TAB

func switch_pad() -> int:
	for code in [JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		if code not in keys.slice(6):
			return code
	return JOY_BUTTON_X
