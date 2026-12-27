extends Node
# The whole campaign in the order Game.LEVELS gives: each level is entered the way the game enters it, stood
# in, brought back from its checkpoints and left by its own exit, up to the credits. It does not play the
# levels: what an exit waits for is set by hand in _leave().
# Every checkpoint is saved, read back and stood on. Building a level again takes seconds, so only its last
# checkpoint goes through "Continue"; CAMPAIGN_FULL=1 does that with all of them.
#   run.sh test campaign                                all of it
#   CAMPAIGN=l3_cisterns,l4_fever run.sh test campaign  only these, so that several can run side by side

## Clock speed while there is nothing to look at: fades, scenes and endings.
const HURRY := 6.0
const PATIENCE := 45.0

## Godot reports these and carries on, so a level can lose its buildings and still be walked on.
class Ears extends Logger:
	var heard: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		var text := rationale if rationale else code
		if kind != ERROR_TYPE_SCRIPT and not text.begins_with("Failed loading resource") and not text.begins_with("Can't load dependency"):
			return
		_lock.lock()
		text = "%s (%s:%d)" % [text, file.trim_prefix("res://"), line] if kind == ERROR_TYPE_SCRIPT else text
		if text not in heard:
			heard.append(text)
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var out := heard
		heard = []
		_lock.unlock()
		return out

var bad: Array[String] = []
var _ears := Ears.new()
var _where := ""
var _began := false
var _skipping := false
var _hurry := false

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func check(ok: bool, what: String) -> bool:
	if not ok:
		bad.append("%s: %s" % [_where, what])
	return ok

func _process(_delta: float) -> void:
	# Set every frame, as changing level puts it back to normal
	if _hurry:
		Engine.time_scale = HURRY
	if _skipping:
		if Story.in_cutscene:
			Input.action_press(&"interact")
		elif Input.is_action_pressed(&"interact"):
			Input.action_release(&"interact")

func hurry(on: bool) -> void:
	_hurry = on
	if not on:
		Engine.time_scale = 1.0

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout

## Real seconds, whatever the clock speed. False when it never came true.
func until(done: Callable, patience := PATIENCE) -> bool:
	var end := Time.get_ticks_msec() + int(patience * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await get_tree().process_frame
	return false

func level() -> Level:
	return Game.level as Level if is_instance_valid(Game.level) else null

## The place in LEVELS that should come after this one, or -1 for the credits. A planned level that is not
## built is passed over, and none follows itself.
func after(index: int) -> int:
	for i in range(index + 1, Game.LEVELS.size()):
		var entry: Dictionary = Game.LEVELS[i]
		if entry.id != Game.LEVELS[index].id and (not entry.get("planned", false) or ResourceLoader.exists(Game.level_path(entry.id))):
			return i
	return -1

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://campaign_%d.json" % OS.get_process_id()
	SaveFile.erase()
	Game.level_started.connect(_on_level)
	OS.add_logger(_ears)
	_skipping = true
	var only := OS.get_environment("CAMPAIGN").split(",", false)
	var at := 0
	var here := false
	while at >= 0:
		var next := after(at)
		if not only or String(Game.LEVELS[at].id) in only:
			here = await _level(at, next, here)
		else:
			here = false
		at = next
	hurry(false)
	OS.remove_logger(_ears)
	Game.level_started.disconnect(_on_level)
	SaveFile.erase()
	SaveFile.path = old
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	get_tree().paused = false
	return bad

func _on_level(node: Node) -> void:
	_began = false
	(node as Level).began.connect(func() -> void: _began = true)

func _enter(index: int) -> void:
	if index == 0:
		Game.new_game(Tuning.STANDARD)
	else:
		Game.start_level(Game.LEVELS[index].id, index)

## One level. `here` when the level before has just led into it. Returns whether its exit led to the next.
func _level(index: int, next: int, here: bool) -> bool:
	var id: StringName = Game.LEVELS[index].id
	_where = "%s (%d)" % [id, index + 1]
	var problems := bad.size()
	var start := Time.get_ticks_msec()
	if not here:
		hurry(true)
		_enter(index)
		var opened := await until(func() -> bool: return not Game._busy)
		hurry(false)
		if not check(opened and level() != null and Game.level_id == id, "did not start"):
			return false
		_load_time = (Time.get_ticks_msec() - start) / 1000.0
	var load_time := _load_time
	level().player.invulnerable = true
	await wait(3.0)
	if not check(level() != null, "went away within 3 seconds"):
		return false
	check(_footing() == "", "3 seconds in, the player " + _footing())
	# The Garden says nothing at first on purpose
	check(Game.objective.strip_edges() != "" or id == &"garden", "no objective after 3 seconds")
	check(SaveFile.read().level == String(id), "entering it did not save")
	hurry(true)
	check(await until(func() -> bool: return _began and not Story.in_cutscene), "the opening scene never ended")
	hurry(false)
	var stops := _stops()
	check(not stops.is_empty(), "no checkpoints")
	var full := OS.get_environment("CAMPAIGN_FULL") != ""
	for key in stops:
		await _checkpoint(id, key, full or key == stops[-1])
	var led := await _exit(id, next)
	# What loading the next level said counts here; the message names the file
	for text in _ears.take():
		check(false, text)
	print("     %-12s ready in %4.1f s, %2d checkpoints, exit to %-12s %s, %3.0f s in all" % [id, load_time, stops.size(),
		String(Game.LEVELS[next].id) if next >= 0 else "the credits", "ok" if bad.size() == problems else "%d PROBLEMS" % (bad.size() - problems),
		(Time.get_ticks_msec() - start) / 1000.0])
	return led and next >= 0

var _load_time := 0.0

func _stops() -> Array[String]:
	var out: Array[String] = []
	for c: Checkpoint in get_tree().get_nodes_in_group(&"checkpoint"):
		# The Kettle has one for each visit and saves at this visit's on arrival; nobody can save at the others
		if level().is_ancestor_of(c) and (c.used or Game.level_id != &"kettle"):
			out.append(c.save_key())
	return out

## What is wrong with where the player stands, or nothing.
func _footing() -> String:
	var player := level().player
	var at := player.global_position.snapped(Vector3.ONE * 0.1)
	if not player.alive:
		return "is dead"
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.6, player.global_position + Vector3.DOWN * 0.5, Layers.WORLD)
	if not player.is_on_floor():
		return "is not on the ground, at %s" % at
	if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return "has nothing solid below, at %s" % at
	return ""

## Save there, go back to it from the save, and stand up. `rebuild` loads the level again as "Continue" does.
func _checkpoint(id: StringName, key: String, rebuild: bool) -> void:
	var stop := level().get_node_or_null(key) as Checkpoint
	if not check(stop != null, "%s is gone after a reload" % key):
		return
	# Standing at the last one may have set off a scene, which may save when it is over
	if Story.in_cutscene:
		hurry(true)
		await until(func() -> bool: return not Story.in_cutscene)
		await wait(0.1)
		hurry(false)
	_before(stop)
	stop.activate()
	if not check(stop.used and SaveFile.read().checkpoint == key and SaveFile.read().level == String(id), "%s did not save" % key):
		return
	var spot := stop.spawn_transform().origin
	hurry(true)
	var loaded := true
	if rebuild:
		Game.continue_game()
		loaded = await until(func() -> bool: return not Game._busy and _began)
	else:
		await until(func() -> bool: return not Story.in_cutscene)
		Game.checkpoint_id = ""
		loaded = Game.read_save()
	hurry(false)
	if not check(loaded and level() != null and Game.level_id == id and Game.checkpoint_id == key, "%s did not load again (now %s in %s)" % [key, Game.checkpoint_id, Game.level_id]):
		return
	var player := level().player
	player.invulnerable = true
	if not rebuild:
		player.place(level()._start_transform())
	await wait(0.4)
	# Dropping from a little above the ground is fine
	await until(func() -> bool: return player.is_on_floor(), 1.5)
	check(_footing() == "", "back at %s the player %s" % [key, _footing()])
	var gap := player.global_position.distance_to(spot)
	check(gap < 2.0 or _footing() != "", "back at %s the player is %.1f m from it" % [key, gap])

## What is always so by the time a player reaches a checkpoint.
func _before(stop: Checkpoint) -> void:
	if stop.needs_flag:
		Game.flags[String(stop.needs_flag)] = true
	if Game.level_id == &"l2_workings" and stop.name == &"CheckFloor":
		level().get(&"lift").load_state(1)
	# Nobody is up at the car while the lift is at the bottom and the foreman not beaten
	if Game.level_id == &"l2_workings" and stop.name == &"CheckCar":
		level().get(&"lift").load_state(0)
	# Nobody comes back from the Garden once they are out under the sky
	if Game.level_id == &"l5_engine" and stop.name == &"At_garden":
		Game.flags.erase("l5_out")

func _exit(id: StringName, next: int) -> bool:
	level().player.invulnerable = true
	hurry(true)
	var problem: String = await _leave(id)
	if problem:
		hurry(false)
		return not check(false, "exit: " + problem)
	var this := level()
	var ended := await until(func() -> bool: return not is_instance_valid(this) or this.finished)
	if not check(ended, "the exit did not end the level"):
		hurry(false)
		return false
	var start := 0
	var end := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if Game._busy:
			start = Time.get_ticks_msec() if not start else start
		elif start:
			break
		elif is_instance_valid(this) and this.hud._open is Summary:
			await _press(&"ui_accept")
	hurry(false)
	_load_time = (Time.get_ticks_msec() - start) / 1000.0
	if next < 0:
		var scene := get_tree().current_scene
		return check(scene != null and scene.scene_file_path == "res://ui/credits.tscn", "the last level did not lead to the credits")
	var want: StringName = Game.LEVELS[next].id
	var right: bool = level() != null and level() != this and Game.level_id == want and Game.step == next
	return check(right, "led to %s, not %s" % [Game.level_id if level() else &"no level", want])

func _press(action: StringName) -> void:
	for on: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = on
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame

## The last thing a player does in each level, with what it waits for already done. Says what is missing.
func _leave(id: StringName) -> String:
	var here := level()
	var player := here.player
	match id:
		&"l1_station":
			return _use("Play/LiftSwitch")
		&"l2_workings":
			here.get(&"lift").load_state(1)
			(here.get(&"foreman_fight") as EncounterZone).done = true
			Game.set_flag(&"l2_power")
			var lever := here.get(&"lever") as Interactable
			lever.enabled = true
			lever.use(player)
		&"l3_cisterns":
			# The stampede takes a minute; this is what comes after it
			var finale := here.get_node_or_null("Play/Finale")
			if not finale:
				return "no Play/Finale"
			finale.set(&"_player", player)
			finale.call(&"reveal")
		&"l4_fever":
			return await _step_into("Play/TheEnd")
		&"l5_engine":
			return _use("Play/RopeUse")
		&"topside":
			var hole := here.find_child("Blowhole", true, false)
			if not hole:
				return "no Blowhole"
			for flag: String in ["puzzle_lens", "topside_drill", "topside_rope", "topside_biscuit"]:
				Game.set_flag(StringName(flag))
			var rope := hole.get_node("Rope") as Interactable
			if not await until(func() -> bool: return rope.enabled and rope.ready_to_use()):
				return "the rope never became usable: " + rope.locked_text
			rope.use(player)
		&"garden":
			Game.set_flag(&"garden_open")
			return await _step_into("Play/Leave")
		&"heights":
			Game.set_flag(&"heights_parade_done")
			return await _step_into("Play/WayOut")
		&"kettle":
			for door in here.find_children("*", "KettleExit", true, false):
				if door.call(&"is_the_way"):
					if door.get(&"way") == "down":
						Game.set_flag(&"heights_paid")
						var car := here.find_child("CableCar", true, false) as Node3D
						if not await until(func() -> bool: return car.get(&"open")):
							return "the cable car never opened"
						player.place(Transform3D(car.global_basis, car.global_transform * Vector3(0, 0.1, -0.4)))
						return ""
					(door as Interactable).use(player)
					return ""
			return "no door is the way on"
		_:
			return "tests/campaign.gd does not know how %s ends; add it to _leave()" % id
	return ""

func _use(path: String) -> String:
	var thing := level().get_node_or_null(path) as Interactable
	if not thing:
		return "no " + path
	if thing.needs_flag:
		Game.set_flag(thing.needs_flag)
	if not thing.can_use(level().player):
		return "%s cannot be used" % path
	thing.use(level().player)
	return ""

func _step_into(path: String) -> String:
	var volume := level().get_node_or_null(path) as TriggerVolume
	if not volume:
		return "no " + path
	level().player.place(Transform3D(Basis.IDENTITY, volume.global_position))
	await wait(0.3)
	return ""
