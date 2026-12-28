extends Bot
# The bot of tests/bot.gd with what a pair of feet needs besides: it jumps where the way crosses a gap, and tries what people try
# when something is in the way. Keys and mouse only.

## Straight there, whatever the paths say: for the lift's platform and puzzle rooms, which have none.
var straight := Vector3.INF
var fumbles := 0
## In a quiet room with the hands empty: what is only heard through the door is let be.
var calm := false
## Went over an edge once: it lets go of the key as soon as it comes down from a jump, and does not jump gaps. For so many seconds.
var careful := 0.0

var _spot := Vector3.INF
var _slow := 0.0
## Where it was held up last, and how often there: each time it goes further aside, or it comes back to the same corner.
var _held_at := Vector3.INF
var _held_times := 0
var _lost := 0.0
var _aside := Vector3.ZERO
var _aside_left := 0.0
var _jump_wait := 0.0
var _blind := 0.0
var _hunt := Vector3.INF

func _physics_process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(player) or not player.alive or not active or not player.controlled or is_instance_valid(_target):
		_slow = 0.0
		return
	careful -= delta
	_jump_wait -= delta
	_aside_left -= delta
	var way := _way()
	if way.length() < 0.6:
		_slow = 0.0
		_over_the_top(delta)
		return
	_lost = 0.0
	if player.motor.on_ground and _jump_wait <= 0.0 and careful <= 0.0 and _gap(way):
		tap("jump", 0.15)
		_jump_wait = 0.8
	# On the flat: a jump on the spot gets nobody anywhere
	if ((player.global_position - _spot) * Vector3(1, 0, 1)).length() > 0.7:
		_spot = player.global_position
		_slow = 0.0
	_slow += delta
	if _slow > 1.4 and _jump_wait <= 0.0:
		tap("jump", 0.15)
		_jump_wait = 1.0
	if _slow > 3.5:
		_slow = 0.6
		_held_times = _held_times + 1 if player.global_position.distance_to(_held_at) < 1.5 else 1
		_held_at = player.global_position
		fumbles += 1
		print("FOOT     held up at %s, going %s; steps aside" % [player.global_position.snapped(Vector3.ONE * 0.1), way.snapped(Vector3.ONE * 0.1)])
		_aside = way.normalized().rotated(Vector3.UP, [PI * 0.5, -PI * 0.5, PI, PI * 0.75][fumbles % 4]) * 2.0
		_aside_left = 0.7 * mini(_held_times, 4)

## In among crates, where the paths end short of the goal: a person jumps out over them.
func _over_the_top(delta: float) -> void:
	var to := (goal - player.global_position) * Vector3(1, 0, 1) if goal != Vector3.INF else Vector3.ZERO
	_lost = _lost + delta if to.length() > 3.0 else 0.0
	if _lost < 2.0:
		return
	_lost = 1.0
	fumbles += 1
	print("FOOT     no path on from %s; jumps out" % player.global_position.snapped(Vector3.ONE * 0.1))
	_aside = to.normalized().rotated(Vector3.UP, [0.0, 0.8, -0.8, 1.6, -1.6][fumbles % 5]) * 2.0
	_aside_left = 1.2
	tap("jump", 0.15)
	_jump_wait = 0.5

func _choose(delta: float) -> void:
	if calm:
		for e: Enemy in _known.keys():
			if not is_instance_valid(e) or not _known[e].get("clear", false):
				_known.erase(e)
	super(delta)
	# Heard but not seen for a while: a person goes round the corner and looks, and does not keep the distance for ever
	var hidden: bool = is_instance_valid(_target) and not _known[_target].get("clear", false)
	_blind = _blind + delta if hidden else 0.0
	_hunt = _target.global_position if _blind > 5.0 else Vector3.INF

## Nothing underfoot a stride ahead, and the way goes on further off.
func _gap(way: Vector3) -> bool:
	if way.length() < 1.8:
		return false
	var from := player.global_position + way.normalized() * 0.8 + Vector3.UP * 0.5
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.8, Layers.WORLD)).is_empty()

func _way() -> Vector3:
	if _aside_left > 0.0:
		return _aside
	if careful > 0.0 and not player.motor.on_ground and player.velocity.y < 1.5:
		return -player.velocity * Vector3(1, 0, 1) * 0.3
	if straight != Vector3.INF:
		return (straight - player.global_position) * Vector3(1, 0, 1)
	return super()

func _move(delta: float) -> void:
	if _hunt == Vector3.INF:
		super(delta)
		return
	var foe := _target
	var after := goal
	_target = null
	goal = _hunt
	super(delta)
	_target = foe
	goal = after

func _avoid_walls(wish: Vector3) -> Vector3:
	return wish if straight != Vector3.INF or _aside_left > 0.0 else super(wish)
