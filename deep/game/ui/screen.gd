class_name Screen extends Control
# Base of every full-screen menu: one focus for mouse, keys and pad, a back action, a button-prompt
# footer, sounds, and a blurred backdrop.

var can_back := true
## A page of another screen, which has the backdrop.
var bare := false
var footer := "{ui_accept} Select   {ui_cancel} Back"

var _footer := PromptLabel.new()
var _last_focus: Control
var _child: Screen
var _backdrop: ColorRect
var _trouble := Look.label("", 24, Look.AMBER)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Look.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	_footer.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_footer.offset_left = 120
	_footer.offset_top = -84
	_footer.offset_bottom = -44
	add_child(_footer)
	_trouble.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_trouble.offset_left = 120
	_trouble.offset_top = -140
	_trouble.offset_bottom = -104
	add_child(_trouble)
	Game.chapter_failed.connect(complain)
	Settings.device_changed.connect(_on_device)
	_on_device()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	_focus_first.call_deferred()

## Override: add controls.
func _build() -> void:
	pass

## Override to do something else than close.
func back() -> void:
	close()

func close() -> void:
	queue_free()

## Say what went wrong, on the screen where it was asked for.
func complain(text: String) -> void:
	if is_queued_for_deletion() or _child and not _child.is_queued_for_deletion():
		return
	_trouble.text = text
	Sfx.play(&"ui_deny")

func set_footer(text: String) -> void:
	footer = text
	_on_device()

func _on_device() -> void:
	_footer.visible = not footer.is_empty()
	_footer.set_text(footer, 24, Look.DIM)
	if is_visible_in_tree() and not _child:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if Controls.pad_active else Input.MOUSE_MODE_VISIBLE
		if Controls.pad_active and not get_viewport().gui_get_focus_owner():
			_focus_first()

func _unhandled_input(event: InputEvent) -> void:
	if _child:
		return
	if can_back and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		Sfx.play(&"ui_back")
		back()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_accept"):
		if not get_viewport().gui_get_focus_owner():
			_focus_first()

func _focus_first() -> void:
	if not is_inside_tree() or _child:
		return
	if is_instance_valid(_last_focus) and _last_focus.is_visible_in_tree():
		_last_focus.grab_focus()
		return
	var first := first_focus(self)
	if first:
		first.grab_focus()

static func first_focus(node: Node) -> Control:
	for child in node.get_children():
		var c := child as Control
		if c and not c.visible:
			continue
		if c and c.focus_mode == FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled):
			return c
		var inner := first_focus(child)
		if inner:
			return inner
	return null

## Put another screen on top; this one hides until it closes.
func push(next: Screen) -> Screen:
	_last_focus = get_viewport().gui_get_focus_owner()
	_child = next
	for c in get_children():
		if c is CanvasItem and c != _backdrop:
			c.set_meta(&"was", (c as CanvasItem).visible)
			(c as CanvasItem).visible = false
	add_child(next)
	next.tree_exited.connect(func() -> void:
		_child = null
		if is_inside_tree() and not is_queued_for_deletion():
			for c in get_children():
				if c.has_meta(&"was"):
					(c as CanvasItem).visible = c.get_meta(&"was")
			_on_device()
			_focus_first())
	return next

# ---- parts -------------------------------------------------------------

func backdrop(dark := 0.5, blur := 3.0) -> void:
	if bare:
		return
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/shaders/backdrop.gdshader")
	m.set_shader_parameter(&"dark", dark)
	m.set_shader_parameter(&"blur", blur)
	_backdrop.material = m
	add_child(_backdrop)

func button(text: String, action: Callable, enabled := true, points := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = not enabled
	b.focus_mode = FOCUS_ALL if enabled else FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", points)
	wire(b)
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_accept")
		action.call())
	return b

## Hover takes the focus, so only one thing is ever lit.
static func wire(c: Control) -> void:
	c.mouse_entered.connect(func() -> void:
		if c.focus_mode == FOCUS_ALL and not Controls.pad_active:
			c.grab_focus())
	c.focus_entered.connect(func() -> void: Sfx.play(&"ui_move", null, -8.0))

func heading(text: String, small := "") -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	if small:
		box.add_child(Look.label(small.to_upper(), 16, Look.AMBER, &"SemiBold", 4))
	box.add_child(Look.label(text.to_upper(), 54, Look.BONE, &"Light", 9))
	return box

static func column(gap := 4) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", gap)
	return box

static func space(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c

## A small yes/no over this screen.
func confirm(question: String, yes: String, action: Callable) -> void:
	var ask := ConfirmScreen.new()
	ask.question = question
	ask.yes = yes
	ask.action = action
	push(ask)

static func clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]
