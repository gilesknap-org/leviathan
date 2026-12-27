class_name CarefulBot extends Bot
# Bot backs away from a creature without looking behind it, and up here that is a long way down. A person looks.

func _avoid_walls(wish: Vector3) -> Vector3:
	# With nobody about a person follows the way, and is not pushed off a stair by its rail
	if far and not is_instance_valid(_target):
		return wish
	var way := super(wish)
	if not careful or way.length() < 0.1 or not is_instance_valid(_target) or not player.motor.on_ground:
		return way
	for turn: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var other := way.rotated(Vector3.UP, deg_to_rad(turn))
		if _floor_at(player.global_position + other.normalized() * 1.3) and _floor_at(player.global_position + other.normalized() * 0.6):
			return other
	return Vector3.ZERO

func _floor_at(spot: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.8, spot + Vector3.DOWN * 1.6, Layers.WORLD)
	return not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## What the map shows and somebody with keys alone cannot take: hooks, crawlways, and updraughts that do not blow yet.
static func only_real_ways(level: Node) -> void:
	for link: Node in level.get_node("Links").get_children():
		var kind: StringName = link.get_meta(&"kind", &"")
		if link is NavigationLink3D and kind in [&"grapple", &"crawl"]:
			(link as NavigationLink3D).enabled = false
		elif link is NavigationLink3D and kind == &"lift":
			var foot := (link as NavigationLink3D).get_global_start_position()
			var lift: EngineLift
			for n: Node in level.find_children("*", "EngineLift", true, false):
				if not lift or (n as Node3D).global_position.distance_to(foot) < lift.global_position.distance_to(foot):
					lift = n
			(link as NavigationLink3D).enabled = not lift or lift.live() or lift.global_position.distance_to(foot) > 6.0

const HANDS := preload("res://levels/l5_engine/test/hands.gd")

## Off for the way out, which is all updraughts and drops.
var careful := true

## Takes ladders, updraughts and drops too, where nothing else leads there.
var far := false
var _blind := 0.0
## On the way to a pickup in the middle of a fight: eyes on that, not on them.
var fetching := false

## Heard through a wall is no reason to stay.
func _choose(delta: float) -> void:
	super(delta)
	if fetching:
		_target = null
	# Nor is one that is only seen a long way off
	if is_instance_valid(_target) and not _target is Boss and _target.global_position.distance_to(player.global_position) > 20.0:
		_target = null
	if is_instance_valid(_target) and not _known.get(_target, {}).get("clear", false):
		_blind += delta
		if _blind > 2.0:
			_target = null
	else:
		_blind = 0.0

## As the plain one, but only by ways that can be walked back again, and round corners instead of across them.
func _way() -> Vector3:
	if not careful:
		return super()
	_path_wait -= get_physics_process_delta_time()
	# Nobody changes their mind in the middle of a jump
	if _path_wait <= 0.0 and (not far or player.motor.on_ground or player.motor.mode != PlayerMotor.Mode.WALK or _path.is_empty()):
		_path_wait = 0.4
		_path = HANDS.path(player, goal, 1)
		if far and (_path.is_empty() or _path[-1].distance_to(goal) > 2.0):
			_path = HANDS.path(player, goal, 5)
	while _path.size() > 1 and _path[0].distance_to(player.global_position) < 0.55:
		_path.remove_at(0)
	return (_path[0] - player.global_position) * Vector3(1, 0, 1) if _path else Vector3.ZERO
