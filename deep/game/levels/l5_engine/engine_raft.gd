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

## Gone up without its passenger, it comes back down for them; with two, for whoever is still below, once nobody stands on it.
func _physics_process(delta: float) -> void:
	super(delta)
	if not at_end or moving:
		return
	var players := Coop.players()
	if players.any(func(p: Player) -> bool: return p.global_position.y < global_position.y - 6.0) and not players.any(_aboard):
		go()

func _aboard(p: Player) -> bool:
	var here := to_local(p.global_position)
	return absf(here.x) < size.x * 0.5 and absf(here.z) < size.z * 0.5 and here.y > -0.5 and here.y < 3.0
