extends "res://tests/test_station_lift.gd"
# From the Engine back through the Garden and the Fever to Topside, and forward again the same way, in the levels themselves. Only the
# button and the walk key leave a level; nobody bounces back, no scene plays, and the save stays in the Engine.

const Cleared := preload("res://tests/test_look_around_levels.gd")
var _goal := ""

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_late_ways.json"
	SaveFile.erase()
	Game.new_game(Tuning.STANDARD)
	Game.openings["l1_station"] = true
	await settle()
	for entry: Dictionary in Game.LEVELS.slice(0, 9):
		for flag: String in Cleared.DONE[String(entry.id)]:
			Game.flags[flag] = true
		Game.note_cleared(entry.id, Vector2i.ZERO)
	Game.openings["l5_engine"] = true
	Game.start_level(&"l5_engine", 9)
	await arrived(&"l5_engine", "")
	# Else the opening is not shown again to whoever leaves in the middle of it
	check(Game.checkpoint_id == "", "the story saves at the door back as it arrives: %s" % Game.checkpoint_id)
	_goal = Game.objective
	for to: StringName in [&"garden", &"l4_fever", &"topside"]:
		var level := Game.level as Level
		var from := level.level_id
		var door := level.get_node("Back") as WayBack
		check(door.can_use(level.player), "%s: the way back is shut" % from)
		level.player.place((level.get_node("At_" + to) as Checkpoint).spawn_transform())
		await _near(level, door)
		await _use(level, door)
		await arrived(to, "At_" + from)
	check(Game.level.get_node_or_null("Back") == null, "Topside has a way further back")
	await _down_the_rope()
	for to: StringName in [&"garden", &"l5_engine"]:
		await _walk_out(to)
	check(Game.looking.is_empty() and Game.step == 9 and Game.objective == _goal, "not back in the story: %s" % [Game.looking])
	if Game.level_id == &"l5_engine":
		Game.flags["l5_answered"] = true
		check(not (Game.level.get_node("Back") as WayBack).can_use(Game.level.player), "the Garden is still open after the answer")
	SaveFile.erase()
	SaveFile.path = old
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func arrived(id: StringName, stop: String) -> void:
	await settle()
	await wait(1.5)
	var level := Game.level as Level
	check(level != null and level.level_id == id and not Game._busy, "expected to be in %s, and it is %s" % [id, Game.level_id])
	if not level or level.level_id != id:
		return
	level.player.invulnerable = true
	check(not Story.in_cutscene and level.player.is_on_floor(), "%s: a scene plays, or no ground at %s" % [id, level.player.global_position])
	if stop:
		var gap := level.player.global_position.distance_to((level.get_node(stop) as Node3D).global_position)
		check(gap < 1.0, "%s: %.1f m from where one should stand" % [id, gap])
		# The other one comes in a step to the side of the first (CoopPeople.beside), or inside them if there is no room
		var at := (level.get_node(stop) as Checkpoint).spawn_transform()
		var aside := CoopPeople.beside(level.get_world_3d().direct_space_state, at).origin.distance_to(at.origin)
		check(aside > 1.0, "%s: no room for two at %s" % [id, stop])
		check(SaveFile.read().level == "l5_engine", "%s: the save has left the story" % id)
		if Game.looking:
			check(Game.objective == _goal, "%s: the objective is '%s'" % [id, Game.objective])
			var mark := level.player.objective() as ObjectiveMarker
			check(mark != null and String(mark.leads_to) == Game.towards_story(), "%s: the way to the story is not marked" % id)

## On foot until it is in reach.
func _near(level: Level, what: Node3D) -> void:
	var player := level.player
	for i in 200:
		var way := (what.global_position - player.global_position) * Vector3(1, 0, 1)
		if way.length() < 2.2:
			break
		player.view.set_facing(atan2(-way.x, -way.z))
		hold(&"move_forward", true)
		await get_tree().physics_frame
	hold(&"move_forward", false)
	await wait(0.3)

func _down_the_rope() -> void:
	var level := Game.level as Level
	if level.level_id != &"topside":
		return
	var hole := level.find_child("Blowhole", true, false) as TopsideBlowhole
	await _near(level, hole._rope)
	for i in 300:
		if hole.drawing_in():
			break
		await wait(0.1)
	await _use(level, hole._rope)
	for i in 400:
		if Game.level_id != &"topside":
			break
		await wait(0.05)
	await arrived(&"l4_fever", "At_topside")
	# Nobody climbs through the whole of the Fever here
	if Game.level_id == &"l4_fever":
		(Game.level as Level).player.place((Game.level.get_node("At_garden") as Checkpoint).spawn_transform())

func _walk_out(to: StringName) -> void:
	var level := Game.level as Level
	var from := level.level_id
	if from == &"garden":
		level.player.place((level.get_node("At_l5_engine") as Checkpoint).spawn_transform())
	await wait(0.5)
	check(Game.level == level and not Game._busy, "%s: whoever comes back there is sent on at once" % from)
	var goal := level.find_child(LateWays.EXITS[from], true, false) as Node3D
	for i in 600:
		if Game._busy or Game.level != level:
			break
		var way := goal.global_position - level.player.global_position
		level.player.view.set_facing(atan2(-way.x, -way.z))
		hold(&"move_forward", true)
		await get_tree().physics_frame
	hold(&"move_forward", false)
	await arrived(to, "At_" + from)
