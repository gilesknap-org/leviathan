extends SkeletonModifier3D
# Lightweight secondary motion on selected bones. Directions are in skeleton space.
# Sample acceleration at the attachment so an animated shoulder or a turn excites the
# spring too. The animation still supplies the base rotation every frame.

class Loose:
	var index: int
	var place := Vector3.INF
	var speed := Vector3.ZERO
	var lag := Vector3.ZERO
	var rate := Vector3.ZERO
	var stiffness := 110.0
	var drag := 13.0
	var amount := 0.22

var model: EnemyModel
var _loose: Array[Loose] = []
var _flinch := -1
var _bend := Vector3.ZERO
var _kick := Vector3.ZERO
var _near := false

func bind(to: EnemyModel) -> void:
	model = to
	var sk := model.skeleton
	for i in sk.get_bone_count():
		var label := String(sk.get_bone_name(i)).to_lower().replace(".", "_")
		var soft := label in ["sac", "sac_2", "sac_1", "sac_3", "sac_4", "gut", "throat", "abdomen_tip", "gland", "parasite"]
		var flexible := label.begins_with("cloth_") or label.begins_with("tendril_") or label.begins_with("jiggle_")
		if not soft and not flexible and label not in ["feeler", "fil2_l", "fil2_r", "fil4_l", "fil4_r", "tail2", "tail3", "deadhand"]:
			continue
		var spring := Loose.new()
		spring.index = i
		if soft:
			spring.stiffness = 170.0
			spring.drag = 17.0
			spring.amount = 0.105
		_loose.append(spring)
	sk.add_child(self)

func struck(hit: Hit, share: float) -> void:
	if not _near:
		return
	var sk := get_skeleton()
	var local := sk.global_basis.inverse() * hit.direction
	var bone := model.near_bone(hit)
	if bone < 0:
		return
	var lever := sk.to_local(hit.position) - sk.get_bone_global_pose(bone).origin
	if lever.length_squared() < 0.001:
		lever = Vector3.UP
	_flinch = bone
	var twist := lever.normalized().cross(local)
	_kick += (twist + Vector3.UP.cross(local) * 0.45) * share * clampf(hit.damage * 0.2, 1.2, 5.0)

func _process_modification_with_delta(delta: float) -> void:
	if not model.body.alive or model._frozen or model._ground.reused:
		return
	var cam := get_viewport().get_camera_3d()
	var enabled: bool = Settings.values.quality > 0 and cam and model.is_visible_in_tree()
	if not enabled or cam.global_position.distance_squared_to(model.body.global_position) > 144.0:
		_near = false
		return
	delta = model._ground.solved_delta if model._ground.solved_delta > 0.0 else delta
	var sk := get_skeleton()
	var world := sk.global_transform
	var home := world.basis.inverse()
	var dt := clampf(delta, 0.001, 0.04)
	if _flinch >= 0:
		var state := Spring.settle(_bend, _kick, 245.0, 20.0, dt)
		_bend = state[0]
		_kick = state[1]
		if _bend.length_squared() + _kick.length_squared() < 0.00001:
			_flinch = -1
		elif model.body.state != Enemy.State.ATTACK:
			var pose := sk.get_bone_global_pose(_flinch)
			pose.basis = Basis.from_euler(_bend.limit_length(0.14)) * pose.basis
			model.pose_bone(_flinch, pose)
	for spring in _loose:
		var pose := sk.get_bone_global_pose(spring.index)
		var place := world * pose.origin
		if not _near or spring.place.distance_squared_to(place) > 1.0:
			spring.place = place
			spring.speed = Vector3.ZERO
			spring.lag = Vector3.ZERO
			spring.rate = Vector3.ZERO
			continue
		var speed := (place - spring.place) / dt
		var change := (speed - spring.speed).limit_length(6.0)
		spring.rate -= change * spring.amount * 3.5
		spring.speed = speed
		spring.place = place
		spring.rate -= (spring.lag * spring.stiffness + spring.rate * spring.drag) * dt
		spring.lag = (spring.lag + spring.rate * dt).limit_length(spring.amount)
		var bend := pose.basis.y.cross(home * spring.lag)
		pose.basis = Basis.from_euler(bend) * pose.basis
		model.pose_bone(spring.index, pose)
	_near = true
