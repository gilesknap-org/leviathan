class_name CisternGround extends Node3D
# Two manners for the enemies of an encounter.
# keep: they hold this box. They neither see nor hear past it unless they are hurt, and lose interest in a player who has left it.
# otherwise: the ones that lose the player come looking again, and the ones that fell where they cannot climb out come
# back by an entrance, so that no fight is left half finished behind you.

@export var zone: EncounterZone
@export var size := Vector3(10, 10, 10)
@export var keep := true
## With keep: how far they see while nobody has hurt them. 0 is as far as they can. For the ones that would sooner tidy.
@export var shy := 0.0
## With keep: the share of its health an old one has left.
@export var worn := 1.0

const PATIENCE := 4.0
const FAR := 48.0
const STRAY := 9.0

var _clock := 0.0
var _away := 0.0
var _keen := {}
var _health := {}
var _sore := {}
var _lost := {}
var _stray := {}

func _physics_process(delta: float) -> void:
	if Coop.guest:
		return
	_clock += delta
	if _clock < 0.4:
		return
	var step := _clock
	_clock = 0.0
	var players := Coop.players().filter(func(p: Player) -> bool: return p.alive)
	if zone.done or players.is_empty() or Story.in_cutscene:
		return
	if keep:
		_hold(players, step)
	elif zone.running:
		_seek(players, step)

func _hold(players: Array[Player], step: float) -> void:
	var inside := players.any(func(p: Player) -> bool: return AABB(-size * 0.5, size).has_point(to_local(p.global_position)))
	_away = 0.0 if inside else _away + step
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive:
			continue
		if not _keen.has(e):
			_keen[e] = Vector2(e.senses.hearing, e.senses.sight)
			e.health *= worn
			_health[e] = e.health
		_sore[e] = 12.0 if e.health < _health[e] else float(_sore.get(e, 0.0)) - step
		_health[e] = e.health
		var awake: bool = inside or _sore[e] > 0.0
		var mild: bool = shy > 0.0 and _sore[e] <= 0.0 and not e.is_hunting()
		e.senses.hearing = _keen[e].x if awake and not mild else 0.0
		e.senses.sight = shy if mild else (_keen[e].y if awake else 5.0)
		if not awake and _away > PATIENCE and e.is_hunting() and e.state != Enemy.State.STAGGER and (e.senses.target == null or e.senses.target is Player) and not e.senses.visible:
			e.senses.target = null
			e.senses.awareness = 0.0
			e._set_fighting(false)
			e._to(Enemy.State.IDLE)

func _seek(players: Array[Player], step: float) -> void:
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive or e.dormant:
			continue
		var player := players[0]
		for p in players:
			if e.global_position.distance_to(p.global_position) < e.global_position.distance_to(player.global_position):
				player = p
		_lost[e] = 0.0 if e.is_hunting() and e.state != Enemy.State.SEARCH else float(_lost.get(e, 0.0)) + step
		if _lost[e] > 6.0 and e.global_position.distance_to(player.global_position) < FAR:
			_lost[e] = 0.0
			e.told(player.global_position, 0.1)
		_stray[e] = 0.0 if e.senses.visible or _walks(e, e.global_position, player) else float(_stray.get(e, 0.0)) + step
		if _stray[e] > STRAY:
			_stray[e] = 0.0
			_bring_back(e, player)

func _walks(e: Enemy, from: Vector3, player: Player) -> bool:
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, from, player.global_position, true, e.agent.navigation_layers)
	return not path.is_empty() and path[0].distance_to(from) < 3.0 and path[-1].distance_to(player.global_position) < 3.0

func _bring_back(e: Enemy, player: Player) -> void:
	var best: Node3D
	for spot in zone.get_children():
		if not spot is SpawnPoint or not _walks(e, spot.global_position, player):
			continue
		var gap := (spot as Node3D).global_position.distance_to(player.global_position)
		if gap > 7.0 and not _seen(spot) and (best == null or gap < best.global_position.distance_to(player.global_position)):
			best = spot
	if best == null or _seen(e):
		return
	e.global_position = best.global_position + Vector3.UP * 0.05
	e.velocity = Vector3.ZERO
	e.reset_physics_interpolation()
	e.told(player.global_position, 0.3)

func _seen(what: Node3D) -> bool:
	return Coop.players().any(func(p: Player) -> bool: return _sees(p, what))

func _sees(player: Player, what: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.eye_position(), what.global_position + Vector3.UP, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
