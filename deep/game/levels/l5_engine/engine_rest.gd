class_name EngineRest extends Node
# The arenas here lie above one another, so that somebody who jumps after the player can end where no way leads on, and hunt from there for
# ever with the fight music on. Whoever has had no way to any player for some seconds, and is not looking one in the eye, goes back to
# their place and rests there until there is a way again, or until somebody hurts them.

const GIVE_UP := 6.0
## In view and nearer than this, they stay: that is still a fight.
const FACE_TO_FACE := 25.0
const NEAR := 12.0
## Across the chamber nobody can tell whether something small has gone.
const SEEN := 35.0

## Who -> {home, since, resting, sight, hearing, next}
var _known := {}
var _turn := 0
var _wait := 0.0

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Story.in_cutscene or Coop.guest:
		return
	# One at a time: a search for a way that is not there goes through the whole level
	_wait = 0.1
	var all := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool:
		return e.alive and not e is Boss and e.get_parent() is EncounterZone and not e.get_parent().name == &"BroodFight")
	for e: Enemy in all:
		if not _known.has(e.get_instance_id()):
			_known[e.get_instance_id()] = {home = e.global_position, since = -1.0, resting = false, next = 0.0}
	for i in all.size():
		_turn = (_turn + 1) % all.size()
		var e: Enemy = all[_turn]
		var its: Dictionary = _known[e.get_instance_id()]
		if _now() >= its.next and (its.resting or e.state in [Enemy.State.HUNT, Enemy.State.SEARCH] or e.state == Enemy.State.IDLE and not e.patrol and e.global_position.distance_to(its.home) > 4.0):
			its.next = _now() + (2.0 if its.resting else 1.0)
			_look_at(e, its)
			return

func _now() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)

func _look_at(e: Enemy, its: Dictionary) -> void:
	if its.resting:
		if e.is_hunting() or _someone_near(e) or _has_way(e):
			_rouse(e, its)
	elif e.is_hunting() and e.senses.visible and _gap(e) < FACE_TO_FACE or _has_way(e):
		its.since = -1.0
	elif its.since < 0.0:
		its.since = _now()
	elif _now() - its.since >= GIVE_UP:
		_send_home(e, its)

func _players() -> Array:
	return Coop.players().filter(func(p: Player) -> bool: return p.alive)

func _gap(e: Enemy) -> float:
	var least := INF
	for p: Player in _players():
		least = minf(least, p.global_position.distance_to(e.global_position))
	return least

func _someone_near(e: Enemy) -> bool:
	return _players().any(func(p: Player) -> bool: return p.global_position.distance_to(e.global_position) < NEAR and e.senses.clear_to(p))

func _has_way(e: Enemy) -> bool:
	return _players().any(func(p: Player) -> bool: return _on_the_way(e, p) or way(e, e.global_position, p.global_position))

## The way they are already going ends at the player: no need to search for it a second time.
func _on_the_way(e: Enemy, p: Player) -> bool:
	var path := e.agent.get_current_navigation_path() if e.is_hunting() else PackedVector3Array()
	return not path.is_empty() and path[-1].distance_to(p.global_position) < 2.0

## As far as they themselves can see one: their search ends after as many pieces of floor as this one.
static func way(e: Enemy, from: Vector3, to: Vector3) -> bool:
	var map := e.agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return true
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, from, goal, true, e.agent.navigation_layers)
	return not path.is_empty() and path[-1].distance_to(goal) < 2.0

func _send_home(e: Enemy, its: Dictionary) -> void:
	its.since = -1.0
	var on_foot := way(e, e.global_position, its.home)
	var unseen := not _watched(e.global_position) and not _watched(its.home)
	if not on_foot and not unseen:
		return
	its.resting = true
	its.sight = e.senses.sight
	its.hearing = e.senses.hearing
	e.senses.sight = 0.0
	e.senses.hearing = 0.0
	e.senses.awareness = 0.0
	e.senses.visible = false
	e.senses.target = null
	e._set_fighting(false)
	e._to(Enemy.State.IDLE)
	if unseen:
		e.velocity = Vector3.ZERO
		e.global_position = its.home + Vector3.UP * 0.05
		e.reset_physics_interpolation()
	else:
		var place := Node3D.new()
		var spot := Marker3D.new()
		place.add_child(spot)
		add_child(place)
		spot.global_position = its.home
		e.patrol = place
		its.place = place

func _rouse(e: Enemy, its: Dictionary) -> void:
	its.resting = false
	e.senses.sight = its.sight
	e.senses.hearing = its.hearing
	if its.has("place"):
		e.patrol = null
		(its.place as Node).queue_free()
		its.erase("place")

func _watched(at: Vector3) -> bool:
	return Coop.watchers(get_viewport().get_camera_3d()).any(func(eye: Camera3D) -> bool: return eye.global_position.distance_to(at) < SEEN and EncounterZone._seen(eye, at))
