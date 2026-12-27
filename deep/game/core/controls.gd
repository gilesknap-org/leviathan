class_name Controls
# The action table: default bindings, remapping, and which device is in use.

# id: [label, keyboard/mouse, pad]. Keys are Key codes, "m1" mouse buttons, "wu"/"wd" wheel,
# pad "b0" buttons, "a4+" axes.
const TABLE := {
	move_forward = ["Move forward", [KEY_W, KEY_UP], ["a1-"]],
	move_back = ["Move back", [KEY_S, KEY_DOWN], ["a1+"]],
	move_left = ["Move left", [KEY_A, KEY_LEFT], ["a0-"]],
	move_right = ["Move right", [KEY_D, KEY_RIGHT], ["a0+"]],
	look_up = ["Look up", [], ["a3-"]],
	look_down = ["Look down", [], ["a3+"]],
	look_left = ["Look left", [], ["a2-"]],
	look_right = ["Look right", [], ["a2+"]],
	fire = ["Fire", ["m1"], ["a5+"]],
	aim = ["Aim", ["m2"], ["a4+"]],
	reload = ["Reload", [KEY_R], ["b2"]],
	interact = ["Use", [KEY_E], ["b2"]],
	jump = ["Jump / climb", [KEY_SPACE], ["b0"]],
	sprint = ["Sprint", [KEY_SHIFT], ["b7"]],
	crouch = ["Crouch / slide", [KEY_CTRL], ["b1"]],
	dash = ["Dash", [KEY_Q, KEY_ALT], ["b9"]],
	melee = ["Spanner strike", [KEY_V, "m4"], ["b8"]],
	grapple = ["Grapple", [KEY_C, "m3"], ["b10"]],
	flare = ["Throw flare", [KEY_G], ["b13"]],
	heal = ["Use injector", [KEY_X], ["b11"]],
	lamp = ["Lamp", [KEY_F], ["b12"]],
	sense = ["Show objective", [KEY_TAB], ["b14"]],
	weapon_wheel = ["Hold for weapon wheel", [KEY_Z], ["b3"]],
	weapon_next = ["Next weapon", ["wd"], []],
	weapon_prev = ["Previous weapon", ["wu"], []],
	weapon_1 = ["Spanner", [KEY_1], []],
	weapon_2 = ["Rivet gun", [KEY_2], []],
	weapon_3 = ["Breacher", [KEY_3], []],
	weapon_4 = ["Arc lance", [KEY_4], []],
	map = ["Map", [KEY_M], ["b4"]],
	journal = ["Journal", [KEY_J], []],
	# On the pad it shares the map's button, and there it has to be held: see Hud.
	replay = ["Hear Tully’s last clue again", [KEY_T], ["b4"]],
	pause = ["Pause", [KEY_ESCAPE], ["b6"]],
}
# The pad column above is laid out as Halo is today, with this game's extra moves on the buttons
# Halo leaves free. These are the differences of the other, the Halo of the first games.
const LAYOUTS: Array[Dictionary] = [
	{},
	{aim = ["b8"], sprint = ["b9"], crouch = ["b7"], melee = ["b1"], flare = ["a4+"], weapon_next = ["b13"]},
]
enum { HALO, CLASSIC }
# Menu page turning and what moves the map; not remappable.
## The engine's own menu actions need not come with a pad button, or only for the first pad.
const MENU := {tab_left = [KEY_Q, "b9"], tab_right = [KEY_E, "b10"], ui_accept = ["b0"], ui_cancel = ["b1"],
	map_in = [KEY_EQUAL, KEY_KP_ADD, "a5+"], map_out = [KEY_MINUS, KEY_KP_SUBTRACT, "a4+"], map_find = [KEY_SPACE, "b3"],
	floor_up = [KEY_R, KEY_PAGEUP, "b11"], floor_down = [KEY_F, KEY_PAGEDOWN, "b12"],
	ui_up = ["b11", "a1-"], ui_down = ["b12", "a1+"], ui_left = ["b13", "a0-"], ui_right = ["b14", "a0+"]}
const FIXED: Array[StringName] = [&"pause", &"look_up", &"look_down", &"look_left", &"look_right"]

static var pad_active := false
static var pad_layout := HALO
static var pad_name := ""
static var pad_id := 0

## The bindings an action has before anyone changes it. device: 0 keyboard and mouse, 1 pad.
static func defaults(id: String, device: int) -> Array:
	return LAYOUTS[pad_layout].get(id, TABLE[id][2]) if device == 1 else TABLE[id][1]

## Two actions on one button of the device in use.
static func same_button(a: StringName, b: StringName) -> bool:
	var code: Variant = current_code(a)
	return code != null and code == current_code(b)

## Aiming with a stick click is a press, as holding one down while steering with it is not possible.
static func aim_is_click() -> bool:
	return pad_active and current_code(&"aim") in ["b7", "b8"]

static func install(overrides: Dictionary) -> void:
	for id: String in TABLE:
		if not InputMap.has_action(id):
			InputMap.add_action(id, 0.15)
		InputMap.action_erase_events(id)
		for device in 2:
			var key := "%s/%d" % [id, device]
			for code: Variant in overrides.get(key, defaults(id, device)):
				var event := decode(code)
				if event:
					InputMap.action_add_event(id, event)
	for id: String in MENU:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		for code: Variant in MENU[id]:
			for event in InputMap.action_get_events(id):
				if str(encode(event)) == str(code):
					InputMap.action_erase_event(id, event)
			InputMap.action_add_event(id, decode(code))
	# Triggers should respond early but not chatter.
	for id: StringName in [&"fire", &"aim", &"flare"]:
		InputMap.action_set_deadzone(id, 0.35)

static func decode(code: Variant) -> InputEvent:
	if code is int or code is float:
		var key := InputEventKey.new()
		key.physical_keycode = int(code) as Key
		return key
	var text := str(code)
	if text.begins_with("m") or text.begins_with("w"):
		var mouse := InputEventMouseButton.new()
		if text == "wu":
			mouse.button_index = MOUSE_BUTTON_WHEEL_UP
		elif text == "wd":
			mouse.button_index = MOUSE_BUTTON_WHEEL_DOWN
		else:
			mouse.button_index = [0, 1, 2, 3, 8, 9][clampi(int(text.substr(1)), 0, 5)]
		return mouse
	if text.begins_with("b"):
		var button := InputEventJoypadButton.new()
		button.button_index = int(text.substr(1)) as JoyButton
		button.device = -1
		return button
	if text.begins_with("a"):
		var motion := InputEventJoypadMotion.new()
		motion.axis = int(text.substr(1, text.length() - 2)) as JoyAxis
		motion.axis_value = 1.0 if text.ends_with("+") else -1.0
		motion.device = -1
		return motion
	return null

## The inverse of decode(), or null when the event cannot be bound.
static func encode(event: InputEvent) -> Variant:
	if event is InputEventKey:
		var key := event as InputEventKey
		return int(key.physical_keycode if key.physical_keycode else key.keycode)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP: return "wu"
			MOUSE_BUTTON_WHEEL_DOWN: return "wd"
			MOUSE_BUTTON_XBUTTON1: return "m4"
			MOUSE_BUTTON_XBUTTON2: return "m5"
			var index: return "m%d" % index
	if event is InputEventJoypadButton:
		return "b%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) > 0.6:
			return "a%d%s" % [motion.axis, "+" if motion.axis_value > 0 else "-"]
	return null

static func is_pad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

## Track the last used device. Returns true when it changed.
static func note_device(event: InputEvent) -> bool:
	var pad := pad_active
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) < 0.45:
			return false
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.0:
		pad = false
	if pad:
		pad_id = event.device
	if pad == pad_active:
		return false
	pad_active = pad
	if pad:
		pad_name = Input.get_joy_name(pad_id).to_lower()
	return true

## &"xbox", &"playstation" or &"nintendo".
static func pad_family() -> StringName:
	for word: String in ["sony", "playstation", "ps4", "ps5", "dualsense", "dualshock"]:
		if word in pad_name:
			return &"playstation"
	for word: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if word in pad_name:
			return &"nintendo"
	return &"xbox"

## The binding to draw for an action on the current device, or null.
static func current_code(action: StringName) -> Variant:
	if not InputMap.has_action(action):
		return null
	for event in InputMap.action_get_events(action):
		if is_pad_event(event) == pad_active:
			return encode(event)
	return null
