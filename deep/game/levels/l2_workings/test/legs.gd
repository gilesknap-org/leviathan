extends Bot
# The bot of tests/bot.gd with what a pair of feet needs besides: it jumps where the way crosses a gap, and tries what people try
# when something is in the way. Keys and mouse only.

## Straight there, whatever the paths say: for the lift's platform and puzzle rooms, which have none.
var straight := Vector3.INF
var fumbles := 0

var _spot := Vector3.INF
var _slow := 0.0
var _aside := Vector3.ZERO
var _aside_left := 0.0
var _jump_wait := 0.0

func _physics_process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(player) or not player.alive or not active or not player.controlled or is_instance_valid(_target):
		_slow = 0.0
		return
	_jump_wait -= delta
	_aside_left -= delta
	var way := _way()
	if way.length() < 0.6:
		_slow = 0.0
		return
	if player.motor.on_ground and _jump_wait <= 0.0 and _gap(way):
		tap("jump", 0.15)
		_jump_wait = 0.8
	if player.global_position.distance_to(_spot) > 0.7:
		_spot = player.global_position
		_slow = 0.0
	_slow += delta
	if _slow > 1.4 and _jump_wait <= 0.0:
		tap("jump", 0.15)
		_jump_wait = 1.0
	if _slow > 3.5:
		_slow = 0.6
		fumbles += 1
		print("FOOT     held up at %s, going %s; steps aside" % [player.global_position.snapped(Vector3.ONE * 0.1), way.snapped(Vector3.ONE * 0.1)])
		_aside = way.normalized().rotated(Vector3.UP, [PI * 0.5, -PI * 0.5, PI, PI * 0.75][fumbles % 4]) * 2.0
		_aside_left = 0.7

## Nothing underfoot a stride ahead, and the way goes on further off.
func _gap(way: Vector3) -> bool:
	if way.length() < 1.8:
		return false
	var from := player.global_position + way.normalized() * 0.8 + Vector3.UP * 0.5
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.8, Layers.WORLD)).is_empty()

func _way() -> Vector3:
	if _aside_left > 0.0:
		return _aside
	if straight != Vector3.INF:
		return (straight - player.global_position) * Vector3(1, 0, 1)
	return super()

func _avoid_walls(wish: Vector3) -> Vector3:
	return wish if straight != Vector3.INF or _aside_left > 0.0 else super(wish)
