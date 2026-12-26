extends "res://cutscenes/own_eyes.gd"
# The drill comes out, and she stops. In two parts, because the pull between them belongs to the player's own hands:
# the level asks for cs_bore at the wound (flag l5_pulled not set: down to "Pull it."), and again when the last poor beat has gone
# and EngineHeart.stop() has been called (l5_pulled set: the silence, the count, the spanner).
# Tully counts true: "Fifteen" falls fifteen seconds after the last beat.

const UP := Vector3(0.72631, 0.54464, 0.41933)
const WOUND := Vector3(10.739, 18.2, 6.2)
const FIRST: Array[StringName] = [&"bore_01", &"bore_02", &"bore_03", &"bore_04"]
const SPANNER := "res://models/gear/pickup_spanner.glb"

var _silence := false
var _whole: Array = []
var _held: FpModel
var _glow: OmniLight3D

## Out from the heart along the bore, across towards the control deck, and up.
static func rig(r: float, l: float, y := 17.0) -> Vector3:
	return Vector3(0.86603 * r + 0.5 * l, y, 0.5 * r - 0.86603 * l)

func _direct() -> void:
	_silence = bool(Game.flag(&"l5_pulled"))
	# The player of cutscenes says whatever is in this list once we have begun.
	var said: Array = Story.script_data.cutscenes.cs_bore
	_whole = said.duplicate()
	said.assign(_whole.filter(func(entry: Dictionary) -> bool: return (StringName(entry.id) in FIRST) != _silence))
	if _silence:
		var gone := 0.9
		var heart := Game.level.get_node_or_null("Play/TheHeart")
		if heart and WorldFx.current and not WorldFx.current.beating:
			gone = clampf(float(heart.get("_age")), 0.0, 4.0)
		pauses = {&"bore_06": 15.0 - gone, &"bore_07": 1.3, &"bore_08": 4.0}
		tail = 1.6
	else:
		pauses = {&"bore_01": 1.6, &"bore_02": 0.7, &"bore_03": 0.8, &"bore_04": 1.9}
		tail = 2.2
	# Across the collar from the one who does it.
	var pal := other(rig(14.4, -1.6), 0.0)
	if pal:
		pal.lit(false)
		pal.rotation_degrees.y = toward(pal.position, WOUND)
		pal.look(WOUND + UP * 0.8)
	if _silence:
		_stopped()
	else:
		_decide()

func _decide() -> void:
	var tully := actor(TULLY, rig(15.5, 2.7), 0.0)
	tully.dim(0.7)
	tully.rotation_degrees.y = toward(tully.position, rig(16.6, 0.0))
	out_of_eyes(rig(15.9, -0.9, 18.95), WOUND + UP * 0.6, {fov_to = 52.0})
	# It would rather not say.
	shot(on(&"bore_02", -0.35), rig(17.3, 0.7, 18.0), rig(15.5, 2.65, 17.98), {to = rig(17.1, 0.9, 18.0), fov = 33.0, focus = 2.6})
	act(after(&"bore_03", 0.1), tully.play.bind(&"sad", 0.7))
	act(on(&"bore_04", -0.5), tully.settle_into.bind(&"idle", 0.5))
	into_eyes(after(&"bore_04", 0.5), rig(17.0, 0.0, 19.0), WOUND + UP * 1.6, _stand(16.2), {fov = 56.0})

func _stopped() -> void:
	var tully := actor(TULLY, rig(15.3, 1.9), 0.0)
	tully.dim(0.7)
	tully.rotation_degrees.y = toward(tully.position, Vector3.ZERO)
	tully.settle_into(&"sad", 0.0)
	# The light goes out of her.
	out_of_eyes(marlow().view.camera.global_position + Vector3.UP * 0.1, Vector3(0, 21.5, 1.0), {fov_to = 66.0, ease = -2.0})
	# All of it, and none of it moving.
	light(5.2, on(&"bore_06", -4.0), Vector3(-14, 34, 30), Color("a9b8d8"), 6.0, 50.0)
	shot(5.2, Vector3(-3.0, 25.0, 37.0), Vector3(3.5, 19.0, 0.0), {to = Vector3(-2.4, 24.8, 36.0), fov = 58.0})
	# Somebody has to count.
	shot(on(&"bore_06", -4.0), rig(13.6, 3.3, 17.9), rig(15.25, 1.9, 17.96), {to = rig(13.75, 3.1, 17.9), fov = 32.0, focus = 2.1})
	# The spanner, held up.
	var give := on(&"bore_07", 0.5)
	var spanner := _in_hand(tully)
	spanner.hide()
	act(give, func() -> void:
		tully.position = rig(14.9, 0.55)
		tully.rotation_degrees.y = toward(tully.position, rig(16.4, 0.0))
		tully.settle_into(&"idle", 0.0)
		spanner.show()
		tully.play(&"point", 0.0)
		tully._busy = 60.0)
	act(give + 0.62, func() -> void: tully.player.speed_scale = 0.0)
	shot(give, rig(16.4, 0.15, 18.3), rig(14.95, 0.38, 17.82), {to = rig(16.25, 0.15, 18.27), fov = 46.0, ease = 1.0})
	light(give, on(&"bore_08", -1.5), rig(15.9, -0.6, 18.5), Color("ffd8b0"), 1.0, 2.2)
	# Taken.
	var eyes := on(&"bore_08", -1.5)
	act(eyes, func() -> void:
		tully.hide()
		_take())
	sound(eyes, &"weapon_switch")
	into_eyes(eyes, rig(16.1, -0.1, 18.95), WOUND + UP * 0.8, _stand(15.7), {fov = 62.0})

func _stand(r: float) -> Transform3D:
	var feet := rig(r, 0.0)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(toward(feet, WOUND))), feet + Vector3.UP * 0.05)

func _in_hand(tully: Actor) -> Node3D:
	var hold := BoneAttachment3D.new()
	tully.skeleton.add_child(hold)
	hold.bone_name = "hand_r"
	var spanner: Node3D = (load(SPANNER) as PackedScene).instantiate()
	hold.add_child(spanner)
	spanner.position = Vector3(0, 0.09, 0)
	return spanner

## Marlow's own hands, as they are in play.
func _take() -> void:
	_held = FpModel.new()
	_camera.add_child(_held)
	_held.setup(&"spanner")
	_held.play(&"equip", 0.7)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ffe9c8")
	_glow.light_energy = 0.5
	_glow.omni_range = 2.5
	_glow.light_cull_mask = WeaponHands.LAYER
	_glow.position = Vector3(-0.35, 0.45, 0.25)
	_camera.add_child(_glow)

func _settle() -> void:
	_give_back()
	for node: Node in [_held, _glow]:
		if is_instance_valid(node):
			node.queue_free()
	if _silence and marlow():
		marlow().arsenal.select(&"spanner")

func _give_back() -> void:
	if _whole:
		(Story.script_data.cutscenes.cs_bore as Array).assign(_whole)
		_whole = []

func _exit_tree() -> void:
	_give_back()
