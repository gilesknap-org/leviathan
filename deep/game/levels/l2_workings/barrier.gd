class_name Barrier extends Node3D
# Something in the way until a flag is set: tubs on the incline, a bolted grating. The mesh and the prompt that go with it are found by name.

@export var flag := &""
@export var size := Vector3(3, 3, 1)
@export var shown := ""
@export var prompt := ""
@export var sound := &"metal_groan"

var _body := StaticBody3D.new()

func _ready() -> void:
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	_body.set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	_body.add_child(shape)
	add_child(_body)
	if Game.flag(flag):
		_gone.call_deferred()
	else:
		Game.flag_changed.connect(_on_flag)

func _on_flag(id: StringName, value: Variant) -> void:
	if id == flag and value:
		Sfx.play(sound, global_position, 6.0)
		_gone()

func _gone() -> void:
	hide()
	_body.collision_layer = 0
	(Game.level.find_child(shown, true, false) as Node3D).hide()
	for tub: Node3D in Game.level.get_node("Play").find_children("Tub?", "Node3D", false, false):
		if shown == "TubLoad":
			tub.hide()
	(Game.level.get_node("Play/" + prompt) as Interactable).enabled = false
