class_name EngineRaft extends ElevatorPlatform
# A slab that floats up with the water when it is stood on.

@export var mesh_name := ""

func _ready() -> void:
	var own := Game.level.find_child(mesh_name, true, false) as Node3D
	if own:
		own.reparent.call_deferred(self, true)
	var dummy := MeshInstance3D.new()
	add_child(dummy)
	super()
	set_meta(&"surface", &"stone")

## Gone up without its passenger, it comes back down for them.
func _physics_process(delta: float) -> void:
	super(delta)
	var level := Game.level as Level
	if at_end and not moving and level and level.player and level.player.global_position.y < global_position.y - 6.0:
		go()
