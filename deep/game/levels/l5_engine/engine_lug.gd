class_name EngineLug extends StaticBody3D
# One iron of an EngineChime.

var step := 0
var chime: EngineChime
var touch: Interactable

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.29, 0.52, 0.26)
	shape.shape = box
	shape.position.y = -0.08
	add_child(shape)
	var one := EngineLugTouch.new()
	one.lug = self
	touch = one
	touch.verb = "Ring the chime"
	touch.extra_reach = 0.9
	add_child(touch)
	touch.used.connect(func(_p: Player) -> void: chime.strike(step, true))

func take_hit(_hit: Hit) -> void:
	chime.strike(step)
