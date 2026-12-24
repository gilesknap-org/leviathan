class_name HeightsRockets extends Node3D
# Seven coloured rockets, one after another.

const COLOURS := ["ff4f7a", "ffd23f", "4fd8ff", "7dff6a", "ff8a2a", "c77dff", "ffffff"]
@export var shots := 7

func _ready() -> void:
	for i in shots:
		_rocket(i)
		await get_tree().create_timer(0.16, false).timeout
	await get_tree().create_timer(3.0, false).timeout
	queue_free()

func _rocket(i: int) -> void:
	var c := Color(COLOURS[i % COLOURS.size()])
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.1
	mesh.height = 0.2
	ball.mesh = mesh
	ball.material_override = Fx._glow(c, 6.0)
	add_child(ball)
	var top := Vector3(randf_range(-6, 6), randf_range(10, 17), randf_range(-6, 6))
	var t := create_tween()
	t.tween_property(ball, "position", top, randf_range(0.7, 1.1)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await t.finished
	ball.queue_free()
	Fx.flash(to_global(top), c, 14.0, 26.0, 0.5)
	HeightsParts.play(self, "firework", top, 4.0, randf_range(0.85, 1.2), 140.0)
	var sparks := CPUParticles3D.new()
	sparks.position = top
	sparks.emitting = true
	sparks.one_shot = true
	sparks.explosiveness = 0.98
	sparks.amount = 70
	sparks.lifetime = 1.5
	sparks.spread = 180.0
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 7.5
	sparks.damping_min = 3.0
	sparks.damping_max = 4.0
	sparks.gravity = Vector3(0, -3.0, 0)
	sparks.scale_amount_min = 0.5
	var dot := SphereMesh.new()
	dot.radius = 0.09
	dot.height = 0.18
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = Fx._glow(c, 5.0)
	sparks.mesh = dot
	add_child(sparks)
