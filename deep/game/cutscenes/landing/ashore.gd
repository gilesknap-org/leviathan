class_name LandingAshore extends Node3D
# The camera is back in the actual chapter. All poses below are relative to the feet at spawn.
const LENGTH := 8.0
const HANDS := "res://cutscenes/landing/helm_hands.gd"

var _sound := preload("res://cutscenes/landing/wreck_sound.gd").new()
var _water := preload("res://cutscenes/landing/ashore_water.gd").new()
var _view: Camera3D
var _hands: Node3D
var _eye: Transform3D
var _fov: float
var _sweep := OmniLight3D.new()

func build(_scene: Staging, player: Player) -> void:
	add_child(_sound)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	layer.add_child(_water)
	top_level = true
	global_position = player.global_position
	_view = player.view.camera
	_hands = load(HANDS).make(self)
	_hands.hide()
	add_child(_sweep)
	_sweep.light_color = Color("dfe9ff")
	_sweep.omni_range = 5.0
	_sweep.light_volumetric_fog_energy = 0.0
	_sweep.hide()

func at(t: float) -> void:
	_water.at(t)
	_sound.underwater(t)
	var lift := smoothstep(0.6, 2.4, t)
	var push := smoothstep(2.05, 3.85, t)
	var stand := smoothstep(4.85, 6.85, t)
	var settle := smoothstep(5.85, 7.75, t)
	var look := smoothstep(1.9, 3.95, t)
	var tower := smoothstep(4.45, 6.0, t)
	var pos := Vector3(-0.045, 0.155, -0.04)
	pos += Vector3(0.07, 0.25, 0.04) * lift + Vector3(0.065, 0.61, 0.11) * push
	pos.y -= 0.055 * sin(PI * smoothstep(4.28, 5.18, t))
	pos = (global_position + pos).lerp(_view.global_position, stand)
	var pitch := -22.0 - 13.0 * lift + 38.0 * look + 12.0 * tower
	var yaw := 7.0 - 45.0 * look + 7.0 * tower
	var roll := 13.0 * (1.0 - lift) - 3.0 * (lift - push)
	if Settings.on(&"reduce_motion"):
		roll = 0.0
	var facing := Basis.from_euler(Vector3(pitch, yaw, roll) * (PI / 180.0))
	_eye = Transform3D(facing.slerp(_view.global_basis, settle), pos)
	_fov = lerpf(62.0, _view.fov, settle)
	_hands.visible = t < 3.3
	if _hands.visible:
		for side in 2:
			_plant(side, t, pos - global_position)
	_sweep.visible = t > 0.0 and t < 3.5
	_sweep.position = Vector3(2.4 - 1.65 * t, 1.25, -1.4)
	_sweep.light_energy = 0.45 + 2.0 * exp(-pow((t - 1.6) / 0.47, 2.0))

func _plant(side: int, t: float, head: Vector3) -> void:
	var x := 1.0 if side else -1.0
	var reach := smoothstep(0.68, 1.38, t) if side else smoothstep(1.3, 1.95, t)
	var release := smoothstep(2.45, 3.25, t) if side else smoothstep(2.76, 3.55, t)
	var wrist := Vector3(x * 0.2, 0.028, -0.32 if side else -0.39)
	wrist += Vector3(0.25, 0.08, 0.32) * (1.0 - reach) if side else Vector3(0.05, 0.0, -0.04) * (1.0 - reach)
	wrist += Vector3(x * 0.16, 0.24, 0.4) * release
	var hand := Basis(Vector3.UP, x * (0.35 + 0.36 * (1.0 - reach))) * Basis(Vector3.RIGHT, -PI / 2.0)
	var shoulder := Vector3(head.x + x * 0.21, maxf(0.115, head.y - 0.25), head.z + 0.23)
	_hands.spread[side] = (0.28 + 0.62 * reach) * (1.0 - release)
	_hands.pose(side, shoulder, Transform3D(hand, wrist), 0.04 + release * 0.38, Vector3(x, 0.0, 0.5))

func eye() -> Transform3D:
	return _eye

func fov() -> float:
	return _fov

func darkness(t: float) -> float:
	return 1.0 - smoothstep(0.0, 0.85, t)

func finish() -> void:
	_water.hide()
	_sound.finish()
	hide()
