class_name FeverFeeder extends Breakable
# An amber bulb that keeps a sick node shut. Anything breaks it, even the spanner. +Y points out of the wall.

const HERE := "res://levels/l4_fever/"
@export var radius := 0.55
var _light: OmniLight3D

func _init() -> void:
	health = 34.0
	surface = "flesh"
	size = Vector3.ONE

func _ready() -> void:
	add_to_group(&"persistent")
	add_to_group(&"scenery")
	collision_layer = Layers.WORLD | Layers.FRAGILE
	collision_mask = 0
	set_meta(&"surface", &"flesh")
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius * 1.1
	shape.shape = ball
	shape.position.y = radius
	add_child(shape)
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	bulb.mesh = load(HERE + "props/feeder.res")
	bulb.scale = Vector3.ONE * radius
	bulb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(bulb)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff942e")
	_light.light_energy = 3.4
	_light.omni_range = 8.0
	_light.omni_attenuation = 1.3
	_light.light_volumetric_fog_energy = 1.0
	_light.position.y = radius * 2.6
	add_child(_light)

func _process(_delta: float) -> void:
	_light.light_energy = 2.6 + 2.2 * WorldFx.pulse

func smash(direction := Vector3.UP) -> void:
	health = 0.0
	var at := global_position + global_basis.y * radius
	Fx.burst(&"acid", at, global_basis.y, 2.4)
	Fx.spray(at, direction, &"acid", 1.4)
	Fx.flash(at, Color("ff8a30"), 9.0, 12.0, 0.35)
	Fx.shake(0.25, at, 14.0)
	Sfx.play(&"sac_burst", at)
	Game.make_noise(at, 18.0, null)
	Persistent.remember(self, true)
	broken.emit()
	queue_free()
