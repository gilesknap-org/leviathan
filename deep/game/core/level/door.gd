class_name Door extends Node3D
# A sliding (or swinging) door. Put the moving part under a child named "Panel" (any Node3D;
# give it an AnimatableBody3D on layer 1), or leave it out for a built steel door of `size`.

signal opened
signal closed
signal refused

@export var size := Vector3(1.6, 2.4, 0.14)
## Local movement of the panel when open.
@export var slide := Vector3(1.5, 0, 0)
## Degrees round +Y when open, for swinging doors.
@export var swing := 0.0
@export var open_time := 0.55
## Opens when the player comes near, instead of by hand.
@export var automatic := false
@export var stays_open := true
## A hunter can work the handle too, whenever the player could. Clear it where nothing should follow.
@export var lets_hunters := true
@export_group("Lock")
@export var needs_key := &""
@export var needs_flag := &""
## A flag that stands for power, e.g. &"power_on". Shown differently from a lock.
@export var needs_power := &""
@export var locked_text := ""
@export var start_open := false

## Doors of places to rest or think, by name, so that levels already built need no change.
const HAVENS: Array[StringName] = [&"DoorSafe", &"DoorSick", &"DoorBoiler", &"OfficeDoor", &"SwitchyardDoor", &"MudWest", &"MudNorth", &"ControlDoor", &"ControlBack"]

var is_open := false
var sealed := false

var _panel: Node3D
var _rest: Transform3D
var _handles: Array[Interactable] = []
var _lamp: StandardMaterial3D
var _tween: Tween
var _opened_at := -10000

func _ready() -> void:
	add_to_group(&"persistent")
	if name in HAVENS or is_in_group(&"haven"):
		lets_hunters = false
	_panel = get_node_or_null("Panel")
	if not _panel:
		_panel = _build()
	_rest = _panel.transform
	for body: Node in [_panel] + _panel.find_children("*", "PhysicsBody3D", true, false):
		if body is PhysicsBody3D:
			body.add_to_group(&"nav_ignore")
	for side: float in [-1.0, 1.0]:
		var handle := Interactable.new()
		handle.verb = "Open"
		handle.position = Vector3(0, 1.15, side * (size.z * 0.5 + 0.12))
		handle.set_script(load("res://core/level/door_handle.gd"))
		add_child(handle)
		_handles.append(handle)
	Game.flag_changed.connect(func(_f: StringName, _v: Variant) -> void: _show_lock())
	Game.loadout.changed.connect(_show_lock)
	if start_open:
		_set_open(true, true)
	_show_lock()

func _build() -> Node3D:
	var body := AnimatableBody3D.new()
	body.name = "Panel"
	body.sync_to_physics = false
	body.collision_layer = Layers.WORLD
	body.set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	var steel := Build.paint("4a5055", 0.75, 0.5)
	var trim := Build.paint("a8641c", 0.3, 0.6)
	Build.part(body, Build.block(Vector3(size.x, size.y, size.z * 0.7), 0.02), steel, Vector3(0, size.y * 0.5, 0))
	for y: float in [0.3, 0.55, 0.8]:
		Build.part(body, Build.block(Vector3(size.x * 0.86, 0.1, size.z), 0.02), steel, Vector3(0, size.y * y, 0))
	Build.part(body, Build.block(Vector3(size.x * 0.9, 0.05, size.z * 1.02), 0.01), trim, Vector3(0, size.y * 0.42, 0))
	_lamp = Build.paint("ff5030", 0.0, 0.3, 3.0).duplicate()
	Build.part(body, Build.block(Vector3(0.16, 0.05, size.z * 1.1), 0.01), _lamp, Vector3(0, size.y * 0.9, 0))
	add_child(body)
	return body

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return is_open

func load_state(value: Variant) -> void:
	_set_open(bool(value), true)

func locked() -> bool:
	return sealed or (needs_key and needs_key not in Game.loadout.keys) or (needs_flag and not Game.flag(needs_flag)) \
		or (needs_power and not Game.flag(needs_power))

## Whether something hunting can open it. A door that has to do with a puzzle stays the player's.
func yields() -> bool:
	return lets_hunters and not automatic and not is_open and not locked() and not needs_flag.begins_with("puzzle_")

## The door that `panel` is the moving part of.
static func of(panel: Node) -> Door:
	while panel and not panel is Door:
		panel = panel.get_parent() if not panel is Level else null
	return panel as Door

func prompt_text() -> String:
	if sealed:
		return "Sealed"
	if needs_power and not Game.flag(needs_power):
		return locked_text if locked_text else "No power"
	if locked():
		return locked_text if locked_text else "Locked"
	return "{interact} " + ("Close" if is_open else "Open")

## Nobody who has opened a door wants to be offered to shut it as they walk through.
func just_opened() -> bool:
	return is_open and Time.get_ticks_msec() - _opened_at < 2500

func toggle() -> void:
	if locked():
		Sfx.play(&"door_locked", global_position + Vector3.UP)
		refused.emit()
	elif is_open:
		close()
	else:
		open()

func open() -> void:
	_set_open(true)

func close() -> void:
	_set_open(false)

## Shut and lock for the length of a fight, then release.
func seal(on: bool) -> void:
	sealed = on
	if on and is_open:
		_set_open(false)
	_show_lock()

func _set_open(on: bool, now := false) -> void:
	if is_open == on:
		return
	is_open = on
	_opened_at = Time.get_ticks_msec()
	var goal := _rest
	if on:
		goal = Transform3D(_rest.basis * Basis(Vector3.UP, deg_to_rad(swing)), _rest.origin + slide)
	if _tween:
		_tween.kill()
	if now:
		_panel.transform = goal
	else:
		Sfx.play(&"door_open" if on else &"door_close", global_position + Vector3.UP)
		Game.make_noise(global_position, 7.0, null)
		_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(_panel, "transform", goal, open_time)
	(opened if on else closed).emit()
	_show_lock()

func _physics_process(_delta: float) -> void:
	if not automatic:
		return
	var near := false
	for p: Node3D in get_tree().get_nodes_in_group(&"player"):
		near = near or p.global_position.distance_to(global_position) < 2.8
	if near and not is_open and not locked():
		open()
	elif not near and is_open and not stays_open:
		close()

func _show_lock() -> void:
	if _lamp:
		var color := Color("ff5030") if locked() else Color("ffb347")
		if needs_power and not Game.flag(needs_power):
			color = Color("201510")
		_lamp.albedo_color = color
		_lamp.emission = color
