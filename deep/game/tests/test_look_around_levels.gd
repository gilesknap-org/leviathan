extends "res://tests/test_order.gd"
# Every level as somebody finds it who cleared it, passed by all that could be passed by, and now comes back: no fight and no
# ambush, wherever they go, and the way out leads back to the story. LOOK=<id>,<id> tries only those.

## What nobody ends the level without.
const DONE := {
	l1_station = ["l1_gun", "l1_breakers", "l1_live", "l1_power", "l1_lift"],
	kettle = [],
	heights = ["heights_parade_done", "heights_lights_out"],
	l2_workings = ["l2_seen_yard", "l2_fuse_east", "l2_fuse_sump", "l2_fuse_timber", "l2_fitted_east", "l2_fitted_timber", "l2_power", "l2_foreman_dead", "l2_met_foreman"],
	l3_cisterns = ["l3_upper", "l3_middle", "l3_at_her", "l3_in_lab", "puzzle_cards", "l3_found", "l3_fork", "l3_lake", "revealed"],
	topside = ["puzzle_lens", "topside_drill", "topside_rope", "topside_biscuit", "topside_open"],
	l4_fever = ["warden_truce", "l4_gate", "l4_hub", "l4_garden", "l4_canal", "l4_nursery", "l4_healed", "l4_bore", "l4_end"],
	garden = ["garden_seen", "garden_open"],
}
var _now := &""
const Campaign := preload("res://tests/campaign.gd")
func run() -> Array[String]:
	var old := SaveFile.path
	var only := OS.get_environment("LOOK")
	SaveFile.path = "user://test_look_%s.json" % (only.replace(",", "_") if only else "all")
	copies = "look_" + (only.replace(",", "_") if only else "all")
	Game.level_paths = {l5_engine = copy_as(&"l5_engine")}
	for id: String in only.split(",") if only else PackedStringArray(DONE.keys()):
		await _level(StringName(id))
	DirAccess.remove_absolute(Game.level_paths.l5_engine)
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Game.looking = {}
	Game.behind = {}
	Game.step = 0
	return bad

func check(ok: bool, what: String) -> void:
	super(ok, "%s: %s" % [_now, what])

func settle() -> void:
	for i in 3000:
		await get_tree().process_frame
		if not Game._busy:
			return

func _level(id: StringName) -> void:
	_now = id
	SaveFile.erase()
	Game.to_scene(Game.TITLE_SCENE)
	await settle()
	Game.flags = {warden_truce = false, revealed = false}
	Game.completed = {}
	Game.behind = {}
	Game.level_states = {}
	Game.away = {}
	for entry: Dictionary in Game.LEVELS.slice(0, 9):
		for flag: String in DONE[String(entry.id)]:
			Game.flags[flag] = true
		Game.note_cleared(entry.id, Vector2i.ZERO)
	Game.step = 9
	Game.level_id = &"l5_engine"
	Game.checkpoint_id = "Checkpoint"
	SaveFile.write(Game.snapshot())
	await Game.go_through(id, "", "Checkpoint")
	await settle()
	var level := Game.level as Level
	if not level or level.level_id != id or not Game.looking:
		check(false, "looking round %s did not start" % id)
		return
	level.player.invulnerable = true
	await get_tree().create_timer(1.5).timeout
	check(not Story.in_cutscene, "a scene plays on arrival")
	_quiet(level, "on arrival")
	# Through everything that notices somebody, but for the ways out (with the zones they lie in)
	for path: NodePath in level.find_children("*", "TriggerVolume", true, false).map(func(n: Node) -> NodePath: return level.get_path_to(n)):
		var volume := level.get_node_or_null(path) as TriggerVolume
		if not volume or volume.name in [&"TheEnd", &"Torn", &"Leave", &"Heart"]:
			continue
		level.player.place(Transform3D(Basis.IDENTITY, volume.global_position))
		await get_tree().create_timer(0.08, true, false, true).timeout
		level = await _still_here(level, id, path)
		if not level:
			return
	await get_tree().create_timer(2.0, true, false, true).timeout
	level = await _still_here(level, id, ^"the last of them")
	if not level:
		return
	_quiet(level, "after going everywhere")
	check(SaveFile.read().level == "l5_engine", "the save has left the story")
	var campaign := Campaign.new()
	get_tree().root.add_child(campaign)
	get_tree().paused = false
	var problem: String = await _way_out(campaign, id)
	check(not problem, problem)
	for i in 40:
		if Game.level != level and not Game._busy:
			break
		await get_tree().create_timer(0.5, true, false, true).timeout
	campaign.free()
	if id in [&"l1_station", &"heights"]:
		check(Game.level_id == &"kettle" and Game.looking and SaveFile.read().level == "l5_engine", "the lift or the stairs do not lead to the Kettle")
		return
	check(Game.level_id == &"l5_engine" and Game.looking.is_empty() and Game.step == 9 and not Game._busy and Game.level != level, "the way out does not lead back")

## A fall may load the level again, which is no harm. Anything else that leaves it is.
func _still_here(level: Variant, id: StringName, path: NodePath) -> Level:
	if not Game._busy and is_instance_valid(level) and Game.level == level:
		return level
	print("     %s: loaded again at %s" % [id, path])
	await settle()
	if Game.level_id != id or not Game.looking:
		check(false, "%s ends the visit to %s" % [path, id])
		return null
	(Game.level as Level).player.invulnerable = true
	return Game.level as Level

func _way_out(campaign: Node, id: StringName) -> String:
	if id == &"kettle":
		for hoist: Interactable in Game.level.find_children("*", "FoodHoist", true, false):
			if hoist.can_use(Game.level.player):
				hoist.use(Game.level.player)
				return ""
		return "no hoist goes back"
	if id == &"l3_cisterns":
		var shore := Game.level.get_node_or_null("WayBack") as Interactable
		if not shore or not shore.can_use(Game.level.player):
			return "the shore does not lead back"
		shore.use(Game.level.player)
		return ""
	if id == &"heights":
		var plate := Game.level.get_node("Play/ToKettle") as Interactable
		if not plate.can_use(Game.level.player):
			return "the stairs do not lead down"
		plate.use(Game.level.player)
		return ""
	if id == &"l2_workings":
		# Down twice with the lift, as on foot
		var lift: WorkingsLift = Game.level.get(&"lift")
		var lever: Interactable = Game.level.get(&"lever")
		if lift.stop != 0:
			lift.load_state(0)
		if not lever.enabled:
			return "the lift cannot be used in the yard"
		Game.level.player.place(Transform3D(Basis.IDENTITY, lift.global_position + Vector3.UP * 0.1))
		lever.use(Game.level.player)
		await lift.arrived
		if not lever.enabled:
			return "the lift goes no further than its floor"
		lever.use(Game.level.player)
		return ""
	return await campaign._leave(id)

func _quiet(level: Level, when: String) -> void:
	for enemy: Enemy in level.find_children("*", "Enemy", true, false):
		if not enemy.is_queued_for_deletion() and enemy.hostile_to_player():
			check(false, "%s, %s is hostile" % [when, level.get_path_to(enemy)])
	for zone: EncounterZone in level.find_children("*", "EncounterZone", true, false):
		if zone.running or not zone.done:
			check(false, "%s, %s is not over" % [when, level.get_path_to(zone)])
	check(not Game.in_combat() and not Game.boss, "%s, there is a fight" % when)
