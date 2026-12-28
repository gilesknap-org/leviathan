class_name EngineBridge extends AnimatableBody3D
# A walkway that slides out when a flag is set. Takes over a named mesh of the level.

@export var mesh_name := ""
@export var size := Vector3(5, 0.3, 4)
## Where it hides, from where it stands.
@export var away := Vector3(5, -0.4, 0)
@export var flag := &""

var _home := Vector3.ZERO

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	sync_to_physics = false
	set_meta(&"surface", &"grate")
	_home = position
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = -size.y * 0.5
	add_child(shape)
	var own := Game.level.find_child(mesh_name, true, false) as Node3D
	if own:
		own.reparent.call_deferred(self, true)
	(func() -> void:
		RestPaint.hold(self)
		if not Game.flag(flag):
			position = _home + away).call_deferred()
	Game.flag_changed.connect(_on_flag)

func _on_flag(id: StringName, value: Variant) -> void:
	if id == flag and value:
		Sfx.play(&"blast_door", global_position)
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "position", _home, 3.0)
