class_name CisternVeil extends Node3D
# Threads hung close across an opening. They draw up and stay up once `flag` is set. Origin at the middle of the sill.

@export var flag := &"puzzle_cards"
@export var size := Vector3(4.4, 3.9, 0.5)

const LEFT := 0.16	# how much still hangs when it is up
const TIME := 4.5

var _threads := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _shape := CollisionShape3D.new()

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var strands := []
	for i in 210:
		var at := Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0.0, rng.randf_range(-0.5, 0.5) * size.z)
		strands.append([at, size.y * rng.randf_range(0.86, 1.0), 9])
	_threads.mesh = CisternThreads.mesh(strands, 12)
	_threads.material_override = CisternThreads.material(1.3)
	_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_threads.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_threads.extra_cull_margin = 2.0
	_threads.position.y = size.y
	add_child(_threads)
	_light.light_color = Color("5fd8ff")
	_light.light_energy = 2.4
	_light.omni_range = 6.0
	_light.position = Vector3(0, size.y * 0.55, 0.9)
	add_child(_light)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.add_to_group(&"nav_ignore")
	body.set_meta(&"surface", &"flesh")
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = size.y * 0.5
	body.add_child(_shape)
	add_child(body)
	if Game.flag(flag):
		_threads.scale.y = LEFT
		_shape.disabled = true
	else:
		Game.flag_changed.connect(_on_flag)

func _on_flag(id: StringName, value: Variant) -> void:
	if id != flag or not value or _shape.disabled:
		return
	CisternSound.once("part", self, -2.0, 9.0)
	var tween := create_tween()
	tween.tween_property(_light, "light_energy", 7.0, 0.8)
	tween.tween_property(_threads, "scale:y", LEFT, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_light, "light_energy", 1.6, TIME)
	tween.tween_callback(func() -> void: _shape.disabled = true)
