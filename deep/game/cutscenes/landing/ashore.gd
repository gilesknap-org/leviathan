class_name LandingAshore extends Node3D
# The camera is back in the actual chapter. All poses below are relative to the feet at spawn.
const LENGTH := 8.0
const HANDS := "res://cutscenes/landing/helm_hands.gd"

var _spray := preload("res://cutscenes/landing/ashore_spray.gd").new()
var _splashes := {}
var _welding := false
var _sound := preload("res://cutscenes/landing/wreck_sound.gd").new()
var _water := preload("res://cutscenes/landing/ashore_water.gd").new()
var _view: Camera3D
var _hands: Node3D
var _eye: Transform3D
var _fov: float
var _sweep := OmniLight3D.new()
## One long touch of the torch while Marlow looks at the stern, so that the torn plate is seen before the sky grows light.
var _arc := OmniLight3D.new()
const ARC := Vector4(3.35, 3.6, 4.95, 5.35)

func build(_scene: Staging, player: Player) -> void:
	add_child(_sound)
	add_child(_spray)
	# The chapter's rain has a second emitter for ground splashes. At plank height
	# its billboard dots appear at eye level. Keep the falling rain throughout.
	for p: GPUParticles3D in Game.level.find_children("Splash", "GPUParticles3D", true, false):
		if p.get_parent() is WorldEffect:
			_splashes[p] = p.layers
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
	_sweep.shadow_enabled = true
	_sweep.shadow_bias = 0.012
	_sweep.light_volumetric_fog_energy = 0.0
	_sweep.hide()
	add_child(_arc)
	_arc.light_color = Color("b9d6ff")
	_arc.omni_range = 3.4
	_arc.omni_attenuation = 0.9
	_arc.light_specular = 0.12         # for the plate, not for the wet boards
	_arc.light_volumetric_fog_energy = 0.0
	_arc.hide()

# Start a weld in the dark. Otherwise the random pause to inspect the plate can
# take up our whole look at the stern. NellieAshore runs the torch and animation.
func _work() -> void:
	_welding = true
	if not is_instance_valid(Game.level):
		return
	var boat := Game.level.get_node_or_null("Play/Nellie") as NellieAshore
	if boat and boat._state in [&"work", &"judge"] and not Game.flag(&"l1_power"):
		boat._go(&"work")

func at(t: float) -> void:
	if t >= -1.65 and not _welding:
		_work()
	_water.at(t)
	_spray.at(t)
	for p: GPUParticles3D in _splashes:
		p.layers = 0 if t < 6.9 else _splashes[p]
	_sound.underwater(t)
	var lift := smoothstep(0.6, 2.4, t)
	var push := smoothstep(2.05, 3.85, t)
	var stand := smoothstep(4.85, 6.85, t)
	# Allow a second of slack for voice sync and the frame on which control returns.
	var settle := smoothstep(5.4, 6.95, t)
	var look := smoothstep(1.9, 3.95, t)
	var tower := smoothstep(4.25, 5.5, t)
	var pos := Vector3(-0.045, 0.155, -0.04)
	pos += Vector3(0.07, 0.25, 0.04) * lift + Vector3(0.065, 0.61, 0.11) * push
	pos.y -= 0.055 * sin(PI * smoothstep(4.28, 5.18, t))
	pos = (global_position + pos).lerp(_view.global_position, stand)
	var pitch := -22.0 - 13.0 * lift + 38.0 * look + 12.0 * tower
	var yaw := 7.0 - 45.0 * look + 7.0 * tower
	var roll := 13.0 * (1.0 - lift) - 3.0 * (lift - push)
	if Settings.on(&"reduce_motion"):
		roll = 0.0
	# A lean to the left, for the pile to stand clear of the work
	pos -= Basis(Vector3.UP, deg_to_rad(yaw)).x * 0.45 * smoothstep(2.9, 3.7, t) * (1.0 - smoothstep(4.9, 6.2, t))
	var facing := Basis.from_euler(Vector3(pitch, yaw, roll) * (PI / 180.0))
	_eye = Transform3D(facing.slerp(_view.global_basis, settle), pos)
	_fov = lerpf(62.0, _view.fov, settle)
	_hands.visible = t < 3.3
	if _hands.visible:
		for side in 2:
			_plant(side, t, pos - global_position)
	_burn(t)
	_sweep.visible = t > 0.0 and t < 3.5
	_sweep.position = Vector3(2.4 - 1.65 * t, 1.25, -1.4)
	_sweep.light_energy = 0.45 + 2.0 * exp(-pow((t - 1.6) / 0.47, 2.0))

func _plant(side: int, t: float, head: Vector3) -> void:
	var x := 1.0 if side else -1.0
	var reach := smoothstep(0.68, 1.38, t) if side else smoothstep(1.3, 1.95, t)
	var release := smoothstep(2.45, 3.25, t) if side else smoothstep(2.76, 3.55, t)
	var weight := smoothstep(1.3, 1.54, t) if side else smoothstep(1.72, 2.06, t)
	var wrist := Vector3(x * 0.2, 0.033 - 0.014 * weight, -0.32 if side else -0.39)
	wrist += Vector3(0.25, 0.08, 0.32) * (1.0 - reach) if side else Vector3(0.05, 0.0, -0.04) * (1.0 - reach)
	wrist += Vector3(x * 0.16, 0.24, 0.4) * release
	var hand := Basis(Vector3.UP, x * (0.35 + 0.36 * (1.0 - reach))) * Basis(Vector3.RIGHT, -PI / 2.0)
	var shoulder := Vector3(head.x + x * 0.21, maxf(0.115, head.y - 0.25), head.z + 0.23)
	_hands.spread[side] = (0.16 + 0.84 * weight) * (1.0 - release)
	_hands.pose(side, shoulder, Transform3D(hand, wrist), -0.025 - 0.082 * weight + release * 0.48, Vector3(x, 0.0, 0.5))

func _burn(t: float) -> void:
	var on := smoothstep(ARC.x, ARC.y, t) * (1.0 - smoothstep(ARC.z, ARC.w, t))
	_arc.visible = on > 0.0
	if not _arc.visible or not is_instance_valid(Game.level):
		return
	var boat := Game.level.get_node_or_null("Play/Nellie") as Node3D
	if boat:
		# Just off the quarter: it grazes the torn edge and her side and hardly reaches the jetty
		_arc.global_position = boat.to_global(NellieAshore.SEAM + Vector3(2.35, 0.25, 0.25))
	_arc.light_energy = on * (6.0 + 0.35 * sin(t * 61.0) + 0.25 * sin(t * 97.0))

func eye() -> Transform3D:
	return _eye

func fov() -> float:
	return _fov

func darkness(t: float) -> float:
	return 1.0 - smoothstep(0.0, 0.85, t)

func finish() -> void:
	if not _welding:
		_work()
	for p: Variant in _splashes:
		if is_instance_valid(p):
			p.layers = _splashes[p]
	_splashes.clear()
	_water.hide()
	_sound.finish()
	hide()
