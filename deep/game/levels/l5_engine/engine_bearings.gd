class_name EngineBearings extends Node3D
# What "Get bearings" points at, stage by stage. One marker for each feed still open, otherwise a single one that moves.

## On the way out: how far ahead of the player the marker runs.
const AHEAD := 14.0

var level: Node3D
var _feeds: Array[ObjectiveMarker] = []
var _one: ObjectiveMarker
var _wait := 0.0

func setup(engine: Node3D) -> void:
	level = engine
	for i in 3:
		var m := ObjectiveMarker.new()
		m.name = "ToFeed%d" % (i + 1)
		add_child(m)
		m.global_position = (level.get_node("Play/Feed%d" % (i + 1)) as Node3D).global_position
		_feeds.append(m)
	_one = ObjectiveMarker.new()
	add_child(_one)
	_look()

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_look()

func _look() -> void:
	var heart: EngineHeart = level.heart
	var n := heart.feeds_shut()
	var choosing := n < 3 and (n > 0 or bool(Game.flag(&"l5_control")))
	for i in 3:
		_feeds[i].active = choosing and not Game.flag(StringName("l5_feed_%d" % (i + 1)))
	_one.active = not choosing
	if _one.active:
		_one.global_position = _where(n)

func _where(feeds: int) -> Vector3:
	if Game.flag(&"l5_out"):
		return (level.get_node("Play/RopeUse") as Node3D).global_position
	if Game.flag(&"l5_answered"):
		return _way_out()
	if (level.words as EngineWords).at >= 0:
		return (level.get_node("Play/LastChime") as Node3D).global_position + Vector3.UP
	if Game.flag(&"l5_brood_dead"):
		return (level.pull as Node3D).global_position
	if feeds == 3:
		var her: Brood = level.brood
		return her.global_position + Vector3.UP * 2.0 if is_instance_valid(her) else Vector3(0, 1, 23.5)
	return Vector3(43, 21, -10) if Game.flag(&"l5_seen") else Vector3(0, 25, 47)

func _way_out() -> Vector3:
	var here: Vector3 = level.player.global_position
	if here.y < 30.0:
		return (level.get_node("Play/HeartDraught") as Node3D).global_position + Vector3.UP * 2.0
	return (level.escape as EngineEscape).ahead(here, AHEAD)
