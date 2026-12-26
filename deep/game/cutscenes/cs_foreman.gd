extends Staging
# Somebody is still at work with his face to the wall. He hears his name, stops, and turns out to be the size
# of a lorry; the small man inside it says the only thing he has left. Then it is not him any more.
# An actor plays him. The real one is hidden, and stands where the actor stopped when the scene gives back control.

# He comes through the gap between the container (x -6..0, z -15) and the generator (x 3..5).
const AT_WALL := Vector3(0.4, -36, -21.8)
const STOPS := Vector3(1.55, -36, -13.4)
const MARLOW := Vector3(0.8, -35.95, -5.4)

var _boss: Foreman
var _dunmore: Actor
var _nod: Nod
var _cutting := true
var _spark := 0.0
var _saw: Node

func _init() -> void:
	pauses = {&"fore_01": 4.4, &"fore_02": 10.5}
	tail = 3.4

func _direct() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var eye := player.view.camera
	for child in Game.level.get_node("Play/FightForeman").get_children():
		if child is Foreman:
			_boss = child
			_boss.hide()
	_dunmore = actor("res://models/creatures/foreman.glb", AT_WALL, 0.0, &"dunmore")
	for clip: StringName in [&"idle", &"walk"]:
		_dunmore.player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_dunmore.play(&"idle", 0.0)
	_nod = Nod.new()
	_nod.bone = _dunmore.skeleton.find_bone("miner_head")
	_dunmore.skeleton.add_child(_nod)
	var disc := BoneSpin.new()
	disc.bone = _dunmore.skeleton.find_bone("cutter")
	disc.rate = 4.0
	_dunmore.skeleton.add_child(disc)
	var lamp_front := SpotLight3D.new()
	lamp_front.light_color = Color("ffe6bc")
	lamp_front.light_energy = 9.0
	lamp_front.spot_range = 24.0
	lamp_front.spot_angle = 24.0
	lamp_front.shadow_enabled = true
	lamp_front.light_volumetric_fog_energy = 0.7
	_dunmore.add_child(lamp_front)
	lamp_front.position = Vector3(0.31, 3.2, -1.05)
	lamp_front.rotation_degrees.x = -9.0
	_saw = loop(&"foreman_saw", _dunmore, 2.0)
	# The other one is a pace away, and has understood a moment sooner.
	var pal := other(Vector3(2.5, -36, -7.7), 4.0)
	if pal:
		pal.look(_dunmore)
		act(after(&"fore_02", 0.45), pal.play.bind(&"aim"))

	var turn := after(&"fore_01", 1.0)
	var walk := turn + 2.7
	var stop := walk + 5.4
	var face := on(&"fore_02", -1.5)
	# Something is still running, back there.
	var cave := Vector3(0.6, -34.2, -20.0)
	var ahead := -eye.global_basis.z
	var towards := (cave - eye.global_position).normalized()
	var first := eye.global_position + (ahead if ahead.dot(towards) > -0.2 else towards) * 10.0
	shot(0.0, eye.global_position, first, {look_to = cave, fov = eye.fov, fov_to = eye.fov - 8.0, ease = -2.2})
	# His back.
	shot(2.3, Vector3(1.75, -34.3, -11.0), Vector3(0.5, -34.2, -21.8), {to = Vector3(1.65, -34.3, -12.6), fov = 36.0})
	act(on(&"fore_01", 1.05), func() -> void:
		_cutting = false
		disc.rate = 0.0
		if is_instance_valid(_saw):
			_saw.queue_free()
		Sfx.play(&"steam", AT_WALL + Vector3.UP * 2.0, 2.0))
	# He turns, and there is a great deal of him to turn.
	shot(turn - 0.25, Vector3(2.3, -35.2, -18.2), Vector3(0.4, -33.75, -21.8), {to = Vector3(2.4, -35.3, -17.8), look_to = Vector3(0.5, -33.6, -21.6), fov = 56.0})
	act(turn, func() -> void:
		_dunmore.play(&"walk", 0.4, 0.75)
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(_dunmore, "rotation_degrees:y", -168.0, 2.6))
	# From where Marlow is standing.
	shot(walk - 0.1, Vector3(0.95, -34.15, -7.4), Vector3(0.8, -34.2, -20.0), {to = Vector3(0.8, -34.15, -6.0), look_to = Vector3(1.5, -34.1, -13.4), fov = 42.0, fov_to = 46.0})
	act(walk, func() -> void:
		_dunmore.play(&"walk", 0.3)
		var go := create_tween()
		go.tween_property(_dunmore, "position", STOPS, stop - walk)
		go.parallel().tween_property(_dunmore, "rotation_degrees:y", -180.0, stop - walk)
		go.tween_callback(_dunmore.play.bind(&"idle", 0.5)))
	for i in 11:
		sound(turn + 0.35 + 0.72 * i, &"foreman_step", _dunmore, 2.0)
	# There is somebody in it.
	shot(face, Vector3(0.45, 2.6, -2.4), Vector3(0.0, 2.64, -0.35), {to = Vector3(0.32, 2.6, -2.1), ride = _dunmore, fov = 26.0, fov_to = 22.0})
	act(face, func() -> void: lamp(Vector3(0.5, 2.5, -1.6), Color("ffcf98"), 0.7, 2.4, _dunmore))
	act(on(&"fore_02", -0.7), _raise.bind(1.0, 1.1))
	act(after(&"fore_02", -0.2), _raise.bind(-0.3, 0.7))
	# There was.
	shot(after(&"fore_02", 0.45), MARLOW + Vector3.UP * 1.8, Vector3(1.55, -34.15, -13.4), {fov = eye.fov - 6.0, fov_to = eye.fov})
	act(after(&"fore_02", 0.9), func() -> void:
		disc.rate = 4.0
		Sfx.play(&"foreman_rev", _dunmore.global_position + Vector3.UP * 2.0, 3.0))
	player_after = Transform3D(Basis(Vector3.UP, atan2(MARLOW.x - STOPS.x, MARLOW.z - STOPS.z)), MARLOW)

func _process(delta: float) -> void:
	super(delta)
	_spark -= delta
	if _cutting and _spark <= 0.0:
		_spark = randf_range(0.04, 0.16)
		var at := _dunmore.global_transform * Vector3(1.02, 1.0, -1.35)
		Fx.burst(&"sparks", at, Vector3(randf_range(-0.6, 0.6), 0.9, 0.7).normalized(), 1.6)

func _raise(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_nod, "lift", to, seconds)

func _settle() -> void:
	if not is_instance_valid(_boss):
		return
	_boss.show()
	_boss.global_position = STOPS + Vector3.UP * 0.05
	_boss.global_rotation = Vector3(0, PI, 0)
	_boss.reset_physics_interpolation()
	# Awake already, so that he does not tear himself out of a wall that is not there.
	_boss.dormant = false
	_boss.model.freeze(false)
	_boss.model.play(&"idle")

## The miner's own head: -1 hanging, 1 looking at whoever spoke.
class Nod extends SkeletonModifier3D:
	var bone := -1
	var lift := -0.6

	func _process_modification_with_delta(_delta: float) -> void:
		if bone >= 0:
			var s := get_skeleton()
			s.set_bone_pose_rotation(bone, s.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, -lift * 0.42))
