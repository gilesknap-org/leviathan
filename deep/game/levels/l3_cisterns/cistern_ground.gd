class_name CisternGround extends Node3D
# Two manners for the enemies of an encounter.
# keep: they hold this box. They hear nothing outside it, and lose interest in a player who has left it.
# otherwise: the ones that lose the player come looking again, so that no fight is left half finished behind you.

@export var zone: EncounterZone
@export var size := Vector3(10, 10, 10)
@export var keep := true

const PATIENCE := 4.0
const FAR := 48.0

var _clock := 0.0
var _away := 0.0
var _hearing := {}
var _lost := {}

func _physics_process(delta: float) -> void:
	_clock += delta
	if _clock < 0.4:
		return
	var step := _clock
	_clock = 0.0
	var player: Player = (Game.level as Level).player if Game.level else null
	if zone.done or not is_instance_valid(player) or not player.alive or Story.in_cutscene:
		return
	if keep:
		_hold(player, step)
	elif zone.running:
		_seek(player, step)

func _hold(player: Player, step: float) -> void:
	var inside := AABB(-size * 0.5, size).has_point(to_local(player.global_position))
	_away = 0.0 if inside else _away + step
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive:
			continue
		if not _hearing.has(e):
			_hearing[e] = e.senses.hearing
		e.senses.hearing = _hearing[e] if inside else 0.0
		if _away > PATIENCE and e.is_hunting() and e.state != Enemy.State.STAGGER and (e.senses.target == null or e.senses.target is Player) and not e.senses.visible:
			e.senses.target = null
			e.senses.awareness = 0.0
			e._set_fighting(false)
			e._to(Enemy.State.IDLE)

func _seek(player: Player, step: float) -> void:
	for e: Enemy in zone._alive:
		if not is_instance_valid(e) or not e.alive or e.dormant:
			continue
		_lost[e] = 0.0 if e.is_hunting() and e.state != Enemy.State.SEARCH else float(_lost.get(e, 0.0)) + step
		if _lost[e] > 6.0 and e.global_position.distance_to(player.global_position) < FAR:
			_lost[e] = 0.0
			e.told(player.global_position, 0.1)
