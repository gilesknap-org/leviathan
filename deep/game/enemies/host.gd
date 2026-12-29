class_name Host extends Enemy
# A dead miner driven by the thing on its back. Shambles, then sprints. Kill the parasite;
# break the body any other way and it may climb out.

var _swing: Attack
var _slam: Attack
var _sprint := 0.0
var _sprint_wait := randf_range(0.5, 2.5)

func _configure() -> void:
	id = &"host"
	max_health = 115.0
	walk_speed = 1.5
	run_speed = 6.7
	acceleration = 20.0
	turn_speed = 260.0
	mass = 1.6
	stagger_threshold = 72.0
	flinch_threshold = 12.0
	stagger_time = 1.05
	body_radius = 0.36
	body_height = 1.8
	eye_height = 1.6
	ring = 3.6
	breakable_parts = {&"arm_l": 38.0, &"arm_r": 38.0}
	loose_parts = {&"arm_r": "arm_hook", &"head": "head"}
	death_clips = [&"death_b", &"death_a"]
	senses.sight = 20.0
	senses.angle = 120.0
	_swing = Attack.make({clip = &"attack_a", damage = 18.0, far = 2.2, reach = 1.2, arc = 95.0, windup = 0.52, recovery = 0.7,
		cooldown = 1.1, force = 5.0, lunge = 9.0, lunge_time = 0.32, tracking = 0.78, weight = 2.0})
	_slam = Attack.make({clip = &"attack_b", damage = 25.0, near = 1.0, far = 3.7, reach = 1.5, arc = 75.0, windup = 0.74, recovery = 1.0,
		cooldown = 3.5, force = 9.0, lunge = 13.0, lunge_time = 0.32, tracking = 0.72, sound = &"host_slam_tell"})
	attacks = [_swing, _slam]

func _combat(delta: float) -> Vector3:
	var gap := flat_distance(senses.last_known)
	var pick := choose_attack(gap)
	if pick and begin(pick):
		_sprint = 0.0
		return Vector3.ZERO
	_sprint_wait -= delta
	_sprint -= delta
	if _sprint <= 0.0 and _sprint_wait <= 0.0 and gap < _tune(&"sprint_range") and gap > 2.5 and _may_press():
		_sprint = _tune(&"sprint_time") * randf_range(0.8, 1.2)
		_sprint_wait = _sprint + _tune(&"sprint_rest") * randf_range(0.7, 1.6)
		speak(&"sprint")
	if gap < ring + 0.8 and senses.visible and not _may_press() and _sprint <= 0.0:
		return circle(delta)
	var speed := run_speed if _sprint > 0.0 else lerpf(walk_speed, run_speed, 0.48)
	return walk_to(flank_point(gap), speed, delta)

## Hosts walk in. Only those that lay there get up.
func arrive() -> void:
	pass

func _allowed(a: Attack) -> bool:
	return a != _swing or not lost.has(&"arm_r")

## The sweep is the hook's. Without it, all that is left is to fall on people.
func _lost_part(part: StringName) -> void:
	for a in attacks:
		a.damage *= 0.7
	if part == &"arm_r":
		_slam.near = 0.0
		_slam.cooldown = 1.6
		_slam.reach = 1.2

## A clean kill gets the parasite's own death, where there is level floor to fall on.
func goes_limp(hit: Hit) -> bool:
	if not hit.weak or hit.kind == &"blast" or _rising > 0.0 or _lying or not is_on_floor():
		return true
	return not _room_to_fall(forward() * (1.0 if death_clip(hit) == &"death_a" else -1.0))

func _room_to_fall(way: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * 0.9
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + way * 2.0, Layers.WORLD)):
		return false
	for far: float in [0.8, 1.6]:
		var from := chest + way * far
		var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.3, Layers.WORLD))
		if not floor_ or absf(floor_.position.y - global_position.y) > 0.15:
			return false
	return true

## Shot in the head or the hump, the parasite dies with its body.
func _dying(hit: Hit) -> void:
	if hit.weak:
		model.detach(&"head" if hit.part == &"head" else &"parasite", hit.direction)
		Fx.gibs(hit.position, hit.direction, 4)
		return
	if hit.kind in [&"blast", &"fire", &"arc"] or randf() > Tuning.value(&"release_chance"):
		return
	_release()

func _release() -> void:
	Sfx.play(&"host_release", aim_point(), 3.0)
	await get_tree().create_timer(1.1, false).timeout
	if not is_inside_tree():
		return
	model.detach(&"parasite", Vector3.UP)
	var young: Enemy = (load("res://enemies/skitter.tscn") as PackedScene).instantiate()
	var parent := get_parent()
	young.model.spawn_key = (model.spawn_key if model.spawn_key else str(name)) + "/release"
	parent.add_child(young)
	young.global_position = global_position + Vector3.UP * 0.5
	young.velocity = Vector3(randf_range(-2, 2), 4.5, randf_range(-2, 2))
	young.reset_physics_interpolation()
	Fx.gibs(global_position + Vector3.UP * 0.4, Vector3.UP, 4)
	released.emit(young)
	if senses.stale < 20.0:
		young.alert(senses.last_known)

## The encounter this host belongs to counts what climbs out of it.
signal released(young: Enemy)
