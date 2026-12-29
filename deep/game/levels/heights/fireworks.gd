class_name HeightsFireworks extends ExplosiveBarrel
# Saved for the parade. Goes off as intended, only sooner.

func _ready() -> void:
	sure = false
	radius = 5.5
	damage = 95.0
	add_child(HeightsParts.part(self, "crate"))
	HeightsParts.block(self, Vector3(0.9, 0.8, 0.7), Vector3(0, 0.4, 0))
	super()
	exploded.connect(_show)

func _show() -> void:
	var at := global_position
	for e: Node3D in get_tree().get_nodes_in_group(&"boss"):
		if e is HeightsHaldie and e.global_position.distance_to(at) < 6.0:
			(e as HeightsHaldie).machine(120.0, at)
	var sky := HeightsRockets.new()
	Game.level.add_child(sky)
	sky.global_position = at
