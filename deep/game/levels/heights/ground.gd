class_name HeightsGround extends CisternGround
# As in the Cisterns, but nobody stays away for good: whoever cannot walk to the player, or is out of `pen` while the player is
# in it (the pier is only 2.2 m above the sand), comes back by an entrance, unseen if there is any way to. And they are not sent
# out in the first place: nobody can walk in behind the gallery's counter, and the nearest they could get to a player who stands
# there would be the sand below. They come to the counter instead.

## Size of a box round this node; zero for none.
@export var pen := Vector3.ZERO

## The gallery behind its counter, and where one stands before it.
const RANGE := AABB(Vector3(26, 0, 28.3), Vector3(12, 5, 11.3))
const COUNTER := 27.5
## Rather than in front of somebody's eyes they come back this much later.
const SHY := 15.0
## Never closer than this.
const ARM := 4.0
## So long without having seen a player or been next to one they are lost as well, whatever way they are on: some go round and round.
const UNMET := 25.0
const BESIDE := 5.0
## Brought back so often, they are gone the next time, once nobody sees them. Until then they can be shot.
const TIMES := 3

# By instance id: a new enemy may get the address of a dead one
var _back := {}
var _unmet := {}
# Player -> the ground beside them, for as long as one look round takes
var _grounds := {}

func _physics_process(delta: float) -> void:
	super(delta)
	if zone.running and not zone.done:
		_keep_in()

## A way they choose that ends in the gallery's range, below or outside goes to the nearest ground on the player's level instead.
func _keep_in() -> void:
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive or e.dormant or _open(e.agent.target_position):
			continue
		var player := Coop.nearest(e.global_position)
		if not player or not _inside(player):
			continue
		var to := _level_with(player, e.agent.target_position)
		if not _open(to):
			to = _level_with(player, player.global_position)
		if _open(to):
			e.agent.target_position = to
			e._near = to
			e._path_wait = maxf(e._path_wait, 0.5)

func _open(at: Vector3) -> bool:
	return _penned(at) and not RANGE.has_point(at)

func _seek(players: Array[Player], step: float) -> void:
	_grounds.clear()
	for e: Enemy in zone._alive.duplicate():
		if not is_instance_valid(e) or not e.alive or e.dormant:
			continue
		var player := players[0]
		for p in players:
			if e.global_position.distance_to(p.global_position) < e.global_position.distance_to(player.global_position):
				player = p
		var beside := _beside(player)
		_lost[e] = 0.0 if e.is_hunting() and e.state != Enemy.State.SEARCH else float(_lost.get(e, 0.0)) + step
		if _lost[e] > 6.0 and e.global_position.distance_to(player.global_position) < FAR:
			_lost[e] = 0.0
			e.told(beside, 0.1)
		if not e.senses.visible and e.senses.last_known.distance_to(player.global_position) < 4.0 and not e is Boss:
			e.senses.last_known = beside
		var id := e.get_instance_id()
		var met := e.senses.visible or e.global_position.distance_to(player.global_position) < BESIDE and _same_floor(e, player)
		_unmet[id] = 0.0 if met or e is Boss else float(_unmet.get(id, 0.0)) + step
		if _walks(e, e.global_position, player) or e is Boss and e.senses.visible:
			_stray[e] = 0.0
		else:
			# One in plain sight can be shot: that is less of a hurry
			_stray[e] = float(_stray.get(e, 0.0)) + step * (0.4 if e.senses.visible else 1.0)
		var over := maxf(_stray[e] - STRAY, _unmet[id] - UNMET)
		if over > 0.0:
			_bring_back(e, player, over > SHY and not e is Boss)

## Where somebody on foot would go to be next to the player: their own place, or the nearest ground on their level.
func _beside(player: Player) -> Vector3:
	if not _grounds.has(player):
		var at := player.global_position
		var ground := _level_with(player, at)
		# No way leads up on a cabinet or the counter, and the foot of them is close by
		var elsewhere := absf(ground.y - at.y) > 0.6 or Vector2(ground.x - at.x, ground.z - at.z).length() > 1.0
		_grounds[player] = ground if elsewhere else at
	return _grounds[player]

func _level_with(player: Player, at: Vector3) -> Vector3:
	# In the pen it is the floor that counts, however high the step or the counter they have climbed
	at.y = to_global(-pen * 0.5).y + 0.3 if _inside(player) else player.global_position.y
	if RANGE.has_point(at):
		at.z = COUNTER
	var map := get_world_3d().navigation_map
	# Asked from higher up as well, or the answer may be the floor below
	for up: float in [0.0, 2.0]:
		var ground := NavigationServer3D.map_get_closest_point(map, at + Vector3.UP * up)
		if absf(ground.y - at.y) < 1.4:
			return ground
	return at

func _walks(e: Enemy, from: Vector3, player: Player) -> bool:
	if _inside(player) and not _penned(from):
		return false
	var to := _beside(player)
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, from, to, true, e.agent.navigation_layers)
	return not path.is_empty() and path[0].distance_to(from) < 3.0 and path[-1].distance_to(to) < 3.0 \
		and absf(path[0].y - from.y) < 1.4 and absf(path[-1].y - to.y) < 1.4

func _inside(player: Player) -> bool:
	return pen and _penned(player.global_position)

func _same_floor(e: Enemy, player: Player) -> bool:
	return absf(e.global_position.y - player.global_position.y) < 1.4

func _penned(at: Vector3) -> bool:
	return AABB(-pen * 0.5, pen).has_point(to_local(at))

## late: in front of somebody's eyes, if need be, but nobody is gone for good there. Never so with a boss, who is never simply gone either.
func _bring_back(e: Enemy, player: Player, late := false) -> void:
	if not late and _in_view(e.global_position):
		return
	var best: Node3D
	var top := -INF
	for spot in zone.get_children():
		if not spot is SpawnPoint or not (spot as SpawnPoint).allows(e.id) or not EncounterZone._grounded(spot):
			continue
		var at := (spot as Node3D).global_position
		var gap := INF
		for p in Coop.players():
			gap = minf(gap, p.global_position.distance_to(at))
		var shown := gap < 7.0 or _in_view(at)
		if gap < ARM or shown and not late:
			continue
		# If nobody gets to the player from here either, it is the player who stands in an odd place. In the pen there is none.
		var walks := _walks(e, at, player)
		if not walks and not _inside(player):
			continue
		var score := -gap - (200.0 if shown else 0.0) - (0.0 if walks else 1000.0)
		if score > top:
			top = score
			best = spot
	if not best and not (late and _inside(player)):
		return
	var id := e.get_instance_id()
	var gone := not best or int(_back.get(id, 0)) >= TIMES and not e is Boss
	if gone:
		if not _in_view(e.global_position):
			e.queue_free()
		return
	_stray[e] = 0.0
	_unmet[id] = 0.0
	_back[id] = int(_back.get(id, 0)) + 1
	e.global_position = best.global_position + Vector3.UP * 0.05
	e.velocity = Vector3.ZERO
	e._over = Vector3.INF
	e.reset_physics_interpolation()
	e.told(_beside(player), 0.3)

func _in_view(at: Vector3) -> bool:
	return Coop.watchers(get_viewport().get_camera_3d()).any(func(eyes: Camera3D) -> bool: return EncounterZone._seen(eyes, at))
