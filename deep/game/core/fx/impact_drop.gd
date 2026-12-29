extends Node3D
# A single, pooled ballistic drop and its landing. The footprint is selected at
# impact from the same world ray as the old blood decal. No physics body or timers.
const GRAVITY := 13.0
const STAY := 2.2
const FADE := 1.0
var _drop := MeshInstance3D.new()
var _print := Decal.new()
var _from: Vector3
var _to: Vector3
var _age := 0.0
var _flight := 0.0

func _init() -> void:
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := SphereMesh.new()
	ball.radial_segments = 6
	ball.rings = 3
	ball.radius = 0.008
	ball.height = 0.028
	_drop.mesh = ball
	add_child(_drop)
	_print.cull_mask = 1
	_print.normal_fade = 0.56
	_print.distance_fade_enabled = true
	_print.distance_fade_begin = 8.0
	_print.distance_fade_length = 4.0
	add_child(_print)

func launch(at: Vector3, landing: Transform3D, size: float, tint: Material, texture: Texture2D) -> void:
	_from = at
	_to = landing.origin
	_age = 0.0
	_flight = clampf(_from.distance_to(_to) / 4.3, 0.06, 0.55)
	_print.global_transform = landing
	_print.size = Vector3(size, 0.065, size)
	_print.texture_albedo = texture
	_print.modulate = Color.WHITE
	_drop.global_position = at
	_drop.material_override = tint
	_drop.show()
	_print.hide()
	show()
	set_process(true)

func retire() -> void:
	hide()
	set_process(false)

func _process(delta: float) -> void:
	_age += delta
	if Settings.values.quality == 0 or _age >= _flight + STAY + FADE:
		retire()
	elif _age < _flight:
		var p := _from.lerp(_to, _age / _flight) + Vector3.UP * 0.5 * GRAVITY * _age * (_flight - _age)
		var v := (_to - _from) / _flight + Vector3.UP * GRAVITY * (_flight * 0.5 - _age)
		_drop.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, v.normalized())) if v.length_squared() > 0.0001 else Basis.IDENTITY, p)
	elif _drop.visible:
		_drop.hide()
		_print.show()
	elif _age > _flight + STAY:
		_print.modulate.a = 1.0 - (_age - _flight - STAY) / FADE
