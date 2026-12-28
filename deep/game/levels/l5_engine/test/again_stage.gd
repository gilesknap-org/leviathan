extends Node
# See again.gd.

const SCENE := "res://levels/l5_engine/l5_engine.tscn"
const FEEDS: Array[StringName] = [&"l5_seen", &"l5_control", &"l5_feed_1", &"l5_feed_2", &"l5_feed_3"]

var level: Level
var wrong := 0

func play() -> void:
	Settings.volatile = true
	SaveFile.path = "user://again_l5.json"
	SaveFile.erase()
	Game.level_id = &"l5_engine"

	# Her first sight already seen: that scene hands the player back on the balcony when it ends, wherever they stand by then
	await _enter([&"l5_seen"] as Array[StringName], "")
	for c: Checkpoint in get_tree().get_nodes_in_group(&"checkpoint"):
		await _stand(c.name, c.spawn_transform().origin)
	for p: String in OS.get_cmdline_user_args():
		var v := p.split_floats(",")
		await _stand(p, Vector3(v[0], v[1], v[2]))
	if OS.get_cmdline_user_args():
		return

	# The Brood wakes by the south side, never having passed the north door
	await _enter(FEEDS, "")
	_say("no save yet", Game.checkpoint_id == "")
	level.player.health = 30.0
	level.player.global_position = Vector3(0, 0.3, 24.5)
	await _until(func() -> bool: return Game.checkpoint_id != "", 5.0)
	_say("she wakes: saved at the ring", Game.checkpoint_id == _key("RingEdge") and level.player.health == 100.0)
	await _until(func() -> bool: return level.fight.running, 20.0)
	_say("and the fight begins", level.fight.running)

	# Back at the drill deck, all said
	await _enter(FEEDS + ([&"l5_brood_dead", &"l5_pulled", &"l5_answered"] as Array[StringName]), "DrillDeck")
	await _wait(3.0)
	_say("answered: on the drill deck %s, the way out runs, '%s'" % [_at(), Game.objective], level.escape.running and Game.objective == "Get out. Go up" and level.player.global_position.y > 16.0)
	_say("bearings point %s" % _bearing(), _bearing().distance_to(level.get_node("Play/HeartDraught").global_position) < 3.0)
	await _wait(35.0)
	_say("still dry after 38 s: water %.1f, health %d" % [level.escape.sea, level.player.health], level.player.alive and level.player.health > 90.0)

	# Back under the sky
	await _enter(FEEDS + ([&"l5_brood_dead", &"l5_pulled", &"l5_answered", &"l5_out"] as Array[StringName]), "SunOut")
	await _wait(4.0)
	_say("out: at %s, no flood, '%s'" % [_at(), Game.objective], not level.escape.running and Game.objective == "Take the rope down to the Nellie")
	_say("bearings point %s" % _bearing(), _bearing().distance_to(level.get_node("Play/RopeUse").global_position) < 1.0)
	SaveFile.erase()

## Put down there as after a death: do they stand, near where they were put, with room all round?
func _stand(what: String, at: Vector3) -> void:
	var p := level.player
	p.velocity = Vector3.ZERO
	p.global_position = at
	p.reset_physics_interpolation()
	await _wait(0.1)
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform.origin = at + Vector3(0, 1.1, 0)
	q.collision_mask = Layers.WORLD
	var inside := p.get_world_3d().direct_space_state.intersect_shape(q, 4).map(func(h: Dictionary) -> String: return str(h.collider.name))
	await _wait(3.0)
	var off := p.global_position - at
	_say("stands at %s %s, moved %s, in %s" % [what, at.snapped(Vector3.ONE * 0.1), off.snapped(Vector3.ONE * 0.1), inside], p.is_on_floor() and off.length() < 0.8 and not inside)

func _enter(flags: Array[StringName], where: String) -> void:
	if level:
		where = _key(where) if where else ""
	Game.checkpoint_id = where
	for f in flags:
		Game.set_flag(f)
	get_tree().change_scene_to_file(SCENE)
	for i in 40:
		await get_tree().physics_frame
	level = Game.level

func _key(id: String) -> String:
	return (level.get_node("Play/" + id) as Checkpoint).save_key()

func _at() -> Vector3:
	return level.player.global_position.snapped(Vector3.ONE * 0.1)

func _bearing() -> Vector3:
	for m: Node3D in get_tree().get_nodes_in_group(&"objective"):
		if m.active:
			return m.global_position.snapped(Vector3.ONE * 0.1)
	return Vector3.INF

func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame

func _until(what: Callable, most: float) -> void:
	for i in int(most * 60.0):
		if what.call():
			return
		await get_tree().physics_frame

func _say(what: String, good: bool) -> void:
	print("AGAIN  %s: %s" % [what, "right" if good else "WRONG"])
	wrong += int(not good)
