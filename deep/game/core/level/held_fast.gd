extends Node
# In rough rock are clefts between two steep walls that nobody walks, jumps or ducks out of. Whoever pushes all four ways there for some
# seconds and gets nowhere is put back where they last walked. Who leans on a wall has one way free, and is let be.
# For levels with such rock: add_child(preload("res://core/level/held_fast.gd").new()), with `where` set to the rock. In a room, somebody
# crouched at a desk or aiming out of a corner looks just like it.

const LOOK := 0.1
const LONG := 4.0
## Each of the four ways at least this long, and no further than this from where it began.
const EACH := 0.3
const ROOM := 0.8
## Metres a second, over all the time of pushing: hopping up and down in a cleft is less, dodging about in the open far more.
const HARDLY := 1.2
const STEPS := 24
## In a hollow some metres long one walks to and fro: whoever pushes about in it so long, never near a path, is held as well.
const WIDE := 4.0
const LONGER := 15.0
## The last step before a cleft may be on its very edge.
const OFF := 1.5

## Whether there is such rock about this place.
var where := func(_at: Vector3) -> bool: return true

var _wait := 0.0
var _began := Vector3.INF
var _was := Vector3.ZERO
var _gone := 0.0
## Where they last were on a path, or came by, and how long they have pushed since.
var _off := Vector3.INF
var _about := 0.0
var _ways: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Where they walked last, a step apart, the newest at the end.
var _trail: Array[Vector3] = []

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	var player := (Game.level as Level).player if Game.level else null
	if not player or not player.alive or not player.controlled or Story.in_cutscene \
			or not where.call(player.global_position) or _hangs(player) or _by_somebody(player):
		_began = Vector3.INF
		_off = Vector3.INF
		return
	var at := player.global_position
	if _off == Vector3.INF or _flat(at - _off) > WIDE or _on_path(player):
		_off = at
		_about = 0.0
	elif player.motor.input_vector().length() >= 0.3:
		_about += LOOK
		if _about > LONGER:
			_put_back(player)
			_begin(player.global_position)
			return
	if _flat(at - _began) > ROOM or _began == Vector3.INF:
		_begin(at)
		_mark(player)
		return
	var push := player.motor.input_vector()
	if push.length() < 0.3:
		_was = at
		return
	var way := push.rotated(-player.view.yaw)
	_ways[posmod(roundi(way.angle() / (PI / 2.0)), 4)] += LOOK
	_gone += _flat(at - _was)
	_was = at
	var time: float = _ways[0] + _ways[1] + _ways[2] + _ways[3]
	if time < LONG or _ways.min() < EACH:
		return
	if _gone < HARDLY * time:
		_put_back(player)
	_begin(player.global_position)

func _begin(at: Vector3) -> void:
	_began = at
	_was = at
	_gone = 0.0
	_ways.fill(0.0)

func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()

## Where they walk, on the paths: who is held never comes far enough for this.
func _mark(player: Player) -> void:
	if not player.is_on_floor() or player.velocity.length() > 7.5:
		return
	if _on_path(player):
		_trail.append(player.global_position)
		if _trail.size() > STEPS:
			_trail.pop_front()

func _on_path(player: Player) -> bool:
	var floor_at := NavigationServer3D.map_get_closest_point(player.get_world_3d().navigation_map, player.global_position)
	return floor_at.distance_to(player.global_position) < 0.7

## On a ladder or a line, or with their feet planted for whoever is on it.
func _hangs(player: Player) -> bool:
	var tool := LineTool.of(player)
	return player.motor.mode in [PlayerMotor.Mode.LADDER, PlayerMotor.Mode.HOOK] or (tool and (tool.hanging or tool.still()))

## Hemmed in by enemies, or by the other player, is no cleft.
func _by_somebody(player: Player) -> bool:
	for i in player.get_slide_collision_count():
		if player.get_slide_collision(i).get_collider() is CharacterBody3D:
			return true
	return false

## Each time further back along the trail, if they are held again before they have walked on. Who came to be there without walking,
## beside a partner who is held, has none: back to where the level puts whoever comes.
func _put_back(player: Player) -> void:
	_off = Vector3.INF
	while _trail and _trail[-1].distance_to(player.global_position) < OFF:
		_trail.pop_back()
	var to: Vector3 = _trail.pop_back() if _trail else (Game.level as Level)._start_transform().origin
	player.velocity = Vector3.ZERO
	player.global_position = to + Vector3.UP * 0.1
	player.reset_physics_interpolation()
	if player is CoopPlayer:
		(player as CoopPlayer).safe = player.global_position
