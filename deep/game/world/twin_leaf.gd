class_name TwinLeaf extends AnimatableBody3D
# The right leaf of a double door: mirrors the "Panel" that Door moves, and shows whether the door is locked.

@onready var _lead: Node3D = $"../Panel"
@onready var _red: MeshInstance3D = get_node_or_null("../Lamp_red")
@onready var _green: MeshInstance3D = get_node_or_null("../Lamp_green")

func _ready() -> void:
	add_to_group(&"nav_ignore")

func _physics_process(_delta: float) -> void:
	if position.x != -_lead.position.x or rotation.y != -_lead.rotation.y:
		position = _lead.position * Vector3(-1, 1, 1)
		rotation.y = -_lead.rotation.y
	if _red and Engine.get_physics_frames() % 15 == 0:
		var door: Door = get_parent()
		var dead: bool = door.needs_power and not Game.flag(door.needs_power)
		_red.set_instance_shader_parameter(&"lit", 0.0 if dead or not door.locked() else 1.0)
		_green.set_instance_shader_parameter(&"lit", 0.0 if dead or door.locked() else 1.0)
