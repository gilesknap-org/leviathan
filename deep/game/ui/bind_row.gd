class_name BindRow extends Control
# One action with its key and pad bindings. Accept, then press what you want.

signal listening(on: bool)

const HEIGHT := 50.0
const CONFLICT_OK := [["reload", "interact"], ["sprint", "dash"], ["map", "replay"]]

var action := &""
var _wait := -1
var _glyphs: Array[Glyph] = []

func _init(id: StringName) -> void:
	action = id
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(0, HEIGHT)
	Screen.wire(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(func() -> void:
		_listen(-1)
		queue_redraw())
	for device in 2:
		var g := Glyph.new(&"", 34)
		add_child(g)
		_glyphs.append(g)
	Settings.changed.connect(func(_k: StringName) -> void: _refresh())
	resized.connect(_refresh)

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	for device in 2:
		var codes: Array = Settings.values.bindings.get("%s/%d" % [action, device], Controls.defaults(String(action), device))
		var g := _glyphs[device]
		g.visible = not codes.is_empty() and _wait != device
		if codes:
			g.fixed_code = codes[0]
			g.refresh()
		g.position = Vector2(size.x * (0.52 + 0.26 * device), 7)
	queue_redraw()

func _listen(device: int) -> void:
	if _wait == device:
		return
	_wait = device
	listening.emit(device >= 0)
	_refresh()

func _input(event: InputEvent) -> void:
	if _wait < 0:
		return
	if event is InputEventMouseMotion or not event.is_pressed() and not event is InputEventJoypadMotion:
		return
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_listen(-1)
		return
	var code: Variant = Controls.encode(event)
	if code == null:
		return
	get_viewport().set_input_as_handled()
	var device := int(Controls.is_pad_event(event))
	if device != _wait:
		return
	if code is String and code == "b6":
		_listen(-1)
		return
	# Looking has no row of its own, so nothing may take it.
	for id in Controls.FIXED:
		if code in Controls.TABLE[String(id)][device + 1]:
			return
	_free_up(code, device)
	Settings.bind(action, device, [code])
	Sfx.play(&"ui_accept")
	_listen(-1)

## Swap with whatever used this input before, so nothing is left unreachable or doubled.
func _free_up(code: Variant, device: int) -> void:
	var mine: Array = Settings.values.bindings.get("%s/%d" % [action, device], Controls.defaults(String(action), device))
	for id: String in Controls.TABLE:
		if id == String(action) or [id, String(action)] in CONFLICT_OK or [String(action), id] in CONFLICT_OK:
			continue
		var theirs: Array = Settings.values.bindings.get("%s/%d" % [id, device], Controls.defaults(id, device))
		if code in theirs:
			var rest := theirs.filter(func(c: Variant) -> bool: return c != code)
			if rest.is_empty() and mine:
				rest = [mine[0]]
			Settings.bind(StringName(id), device, rest)

func _gui_input(event: InputEvent) -> void:
	if _wait >= 0:
		return
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		# Wait for the press itself to pass.
		var device := int(Controls.pad_active)
		await get_tree().process_frame
		_listen(device)
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var device := 1 if mouse.position.x > size.x * 0.76 else 0
		await get_tree().process_frame
		_listen(device)

func _draw() -> void:
	var lit := has_focus()
	if lit:
		draw_rect(Rect2(0, 0, size.x, HEIGHT - 2), Color(Look.AMBER, 0.13))
		draw_rect(Rect2(0, 0, 3, HEIGHT - 2), Look.AMBER)
	draw_string(Look.font(&"Regular"), Vector2(22, HEIGHT * 0.5 + 8), Controls.TABLE[String(action)][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color("fff4e2") if lit else Color(Look.BONE, 0.82))
	if _wait >= 0:
		draw_string(Look.font(&"SemiBold"), Vector2(size.x * (0.52 + 0.26 * _wait), HEIGHT * 0.5 + 7), "Press…", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Look.AMBER)
