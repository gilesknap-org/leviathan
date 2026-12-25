class_name ClimbingHands extends Node3D
# Marlow's gloves on the rungs of a ladder. Drawn where they are, not as the weapons are, so that a finger can go behind a rung.

const ARMS := "res://models/gear/fp_arms.glb"
## The shoulders seen from the eye, for somebody facing the ladder.
const SHOULDER := Vector3(0.2, -0.3, 0.0)
## From the wrist to the middle of a rung held in the fist: along the hand, and out of the palm.
const PALM := Vector2(0.088, 0.036)
const CURL := [0.95, 1.25, 0.8]
const THUMB := [0.35, 0.5, 0.4]
## From the middle of the ladder to each hand.
const APART := 0.17

var player: Player

## While everything carried is drawn once, behind the curtain.
var warming := false

var _bones: Skeleton3D
var _scene: Node3D
## 0 below the view, 1 on the rungs.
var _reach := 0.0

func setup(owner_player: Player) -> void:
	player = owner_player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	_scene = (load(ARMS) as PackedScene).instantiate()
	add_child(_scene)
	for clips: AnimationPlayer in _scene.find_children("*", "AnimationPlayer", true, false):
		clips.active = false
	for m: MeshInstance3D in _scene.find_children("*", "MeshInstance3D", true, false):
		m.layers = WeaponHands.LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		m.extra_cull_margin = 2.0
	_bones = _scene.find_children("*", "Skeleton3D", true, false)[0]

func _process(delta: float) -> void:
	if warming:
		visible = true
		global_transform = player.view.camera.global_transform
		return
	var climbing := player.motor.climbing
	var held := climbing.on() and player.alive
	var to := 0.0
	if held:
		match climbing.part:
			Climbing.Part.ON: to = smoothstep(0.35, 0.8, climbing.through)
			Climbing.Part.HOLD: to = 1.0
			# The hands press down on the edge, and are left behind.
			Climbing.Part.OFF: to = 1.0 - smoothstep(0.35, 0.75, climbing.through)
	_reach = move_toward(_reach, to, delta * (6.0 if held else 9.0))
	visible = _reach > 0.01 and is_instance_valid(climbing.ladder) and player.view.camera.current and not Story.in_cutscene
	if visible:
		_pose(climbing)

func _pose(climbing: Climbing) -> void:
	var ladder := climbing.ladder
	var eye := player.view.camera.global_position
	global_transform = Transform3D(ladder.global_basis.orthonormalized(), eye)
	var up := climbing.up
	if climbing.part == Climbing.Part.HOLD:
		# Between ticks, as the eye is.
		up = ladder.to_local(player.get_global_transform_interpolated().origin).y
	for side in 2:
		var x := side * 2.0 - 1.0
		var grip := ladder.grip(side, up, Climbing.HANDS)
		var moving := sin(grip.x * PI)
		var at := Vector3(ladder.holds.x + x * (APART if ladder.rungs else 0.0), grip.y, ladder.holds.y)
		var rung := to_local(ladder.to_global(at)) + Vector3(0, 0.03, 0.09) * moving
		rung = Vector3(x * 0.24, -0.75, -0.2).lerp(rung, ease(_reach, -1.8))
		_arm(side, rung, moving)

## Bring one fist round what is at `rung`, in this node's space: -Z is towards the ladder.
func _arm(side: int, rung: Vector3, open: float) -> void:
	var x := side * 2.0 - 1.0
	var end := "_r" if side else "_l"
	# Fingers over the top and away, the palm forward and a little down.
	var tip := Vector3(-x * 0.08, 0.86 - 0.2 * open, -0.5).normalized()
	var palm := Vector3(0, -0.5, -0.86)
	palm = (palm - tip * palm.dot(tip)).normalized()
	var hand := Basis(tip.cross(-palm), tip, -palm)
	var wrist := rung - tip * PALM.x - palm * PALM.y
	var from := Vector3(SHOULDER.x * x, SHOULDER.y, SHOULDER.z)
	var upper := 0.3
	var lower := 0.275
	var way := wrist - from
	# A shoulder goes with a long reach.
	if way.length() > upper + lower - 0.02:
		from = wrist - way.normalized() * (upper + lower - 0.02)
		way = wrist - from
	var gap := maxf(way.length(), 0.08)
	var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
	var pole := Vector3(x * 0.75, -0.6, 0.35)
	var bend := (pole - way.normalized() * pole.dot(way.normalized())).normalized()
	var elbow := from + way.normalized() * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	_bone("upper_arm" + end, Transform3D(_towards(elbow - from, hand.x), from))
	_bone("forearm" + end, Transform3D(_towards(wrist - elbow, hand.x), elbow))
	_bone("hand" + end, Transform3D(hand, wrist))
	for finger: String in ["index", "middle", "ring", "pinky", "thumb"]:
		for joint in 3:
			var bone := _bones.find_bone("%s_%d%s" % [finger, joint + 1, end])
			var bent: float = (THUMB if finger == "thumb" else CURL)[joint] * (1.0 - 0.55 * open)
			_bones.set_bone_pose_rotation(bone, _bones.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -bent))

static func _towards(way: Vector3, right: Vector3) -> Basis:
	var y := way.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

func _bone(bone: String, at: Transform3D) -> void:
	_bones.set_bone_global_pose(_bones.find_bone(bone), _bones.global_transform.affine_inverse() * global_transform * at)
