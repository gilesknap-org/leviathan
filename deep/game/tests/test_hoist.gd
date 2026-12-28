extends Node
# The food hoist for real: from the Workings' yard up to the Kettle and back, with nothing lost.
# Skips itself when either level has not been built.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func settle() -> void:
	for i in 1200:
		await get_tree().create_timer(0.05, true, false, true).timeout
		if not Game._busy and is_instance_valid(Game.level):
			break
	await get_tree().create_timer(1.0, true, false, true).timeout

## The third fuse is in: the hoist's bell, the objective and the bearing say so, until somebody has been up or takes the lift.
func supper(level: Level) -> void:
	level.player.invulnerable = true
	var mark := level.get_node_or_null("BearingHoist") as ObjectiveMarker
	check(mark != null and not mark.active, "the bearing leads to the hoist too early")
	level.second_bell = 5.0
	# Quietly: taking them starts fights
	Game.flags.merge({&"l2_fuse_timber": true, &"l2_fuse_sump": true}, true)
	(level.find_child("FuseBoardUse", true, false) as Interactable).use(level.player)
	check(Game.objective == level.LIFT, "with the third fuse in, one is told to: %s" % Game.objective)
	check(not Game.flag(&"l2_supper"), "the bell rings into a fight")
	# Whoever is about in the yard goes away
	for i in 40:
		if Game.flag(&"l2_supper"):
			break
		get_tree().call_group(&"enemy", &"queue_free")
		await get_tree().create_timer(0.25).timeout
	check(bool(Game.flag(&"l2_supper")) and Game.objective == level.SUPPER, "nobody rings for supper: %s, fighting: %s" % [Game.objective, Game.in_combat()])
	check(mark != null and mark.active, "the bearing does not lead to the hoist")
	check(not Game.flag(&"l2_supper_twice"), "the second bell comes straight after the first")
	for i in 40:
		if Game.flag(&"l2_supper_twice"):
			break
		get_tree().call_group(&"enemy", &"queue_free")
		await get_tree().create_timer(0.25).timeout
	check(bool(Game.flag(&"l2_supper_twice")) and Game.objective == level.SUPPER, "no second bell, or it changes the objective: %s" % Game.objective)
	(level.find_child("KettleHoist", true, false) as Interactable).use(level.player)
	await settle()
	(Game.level.find_child("Hoist", true, false) as FoodHoist).use((Game.level as Level).player)
	await settle()
	var now := Game.level as Level
	check(now.level_id == &"l2_workings" and Game.objective == now.LIFT, "after supper one is told to: %s" % Game.objective)
	mark = now.get_node_or_null("BearingHoist") as ObjectiveMarker
	check(mark != null and not mark.active, "the bearing still leads to the hoist after supper")
	# The other way: nobody goes up
	Game.set_flag(&"l2_supped", false)
	Game.set_objective(now.SUPPER)
	now.lever.enabled = true
	now._on_lever(now.player)
	check(bool(Game.flag(&"l2_supped")) and Game.objective == now.LIFT, "in the lift one is still told to: %s" % Game.objective)

## With somebody after the player it does not go, and says why.
func _in_a_fight(level: Level, hoist: Interactable) -> void:
	var ride := hoist.prompt(level.player)
	var foe := Node.new()
	level.add_child(foe)
	Game.enter_combat(foe)
	var says := hoist.prompt(level.player)
	check(says == "Clear the yard first" and hoist.can_use(level.player), "in a fight the hoist says: %s" % says)
	hoist.use(level.player)
	await get_tree().create_timer(0.3).timeout
	check(Game.level == level and level.player.controlled, "the hoist goes in a fight")
	Game.leave_combat(foe)
	foe.free()
	check(hoist.prompt(level.player) == ride and hoist.ready_to_use(), "after the fight the hoist says: %s" % hoist.prompt(level.player))

func run() -> Array[String]:
	if not Game.has_level(&"l2_workings") or not Game.has_level(&"kettle"):
		return bad
	var old := SaveFile.path
	SaveFile.path = "user://test_hoist.json"
	Game.new_game(Tuning.STANDARD)
	await settle()
	Game.loadout.give_weapon(&"rivet_gun")
	Game.start_level(&"l2_workings")
	await settle()
	var level := Game.level as Level
	var hoist := level.find_child("KettleHoist", true, false) as Interactable
	check(hoist != null and hoist.ready_to_use(), "the hoist in the Workings is still out of order")
	if hoist and hoist.ready_to_use():
		level.player.invulnerable = true
		await _in_a_fight(level, hoist)
		Game.set_flag(&"l2_fuse_east", true)
		Game.set_objective("Something half done")
		var ammo := JSON.stringify(Game.loadout.reserve)
		hoist.use(level.player)
		await settle()
		var room := Game.level as Kettle
		check(room != null and room.visit == 3, "the hoist does not lead to the third visit")
		if room:
			(room.find_child("Hoist", true, false) as FoodHoist).use(room.player)
			await settle()
		var back := Game.level as Level
		check(back != null and back.level_id == &"l2_workings" and Game.looking.is_empty(), "the hoist does not go back to the Workings")
		if back and back.level_id == &"l2_workings":
			var gap := back.player.global_position.distance_to((back.find_child("KettleHoist", true, false) as Node3D).global_position)
			check(gap < 14.0, "put down %.0f m from the hoist" % gap)
			check(Game.objective == "Something half done" and bool(Game.flag(&"l2_fuse_east")), "the Workings forgot what had been done")
			check(JSON.stringify(Game.loadout.reserve) == ammo, "ammunition changed on the way")
			await supper(back)
	Game.looking = {}
	Game.step = 0
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	SaveFile.erase()
	SaveFile.path = old
	return bad
