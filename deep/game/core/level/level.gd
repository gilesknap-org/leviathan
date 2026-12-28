class_name Level extends Node3D
# Root of every level. Spawns the player and interface, restores saved state, bakes navigation
# when there is none, and ends the level.

signal began
## Either of them has come into it; `first`: nobody had been there.
signal zone_entered(zone: Zone, first: bool)
## The outro is over and the summary is about to show.
signal ended

@export var level_id := &""
@export var title := ""
## Prefix of res://audio/music/<theme>_<state>.ogg.
@export var theme := &""
@export var first_objective := ""
@export var intro_cutscene := &""
@export var outro_cutscene := &""
## A Summary, shown when the level is over.
var summary_screen := "res://ui/summary.gd"
## Used only when the level is run on its own or reached with nothing: see Loadout.
@export var test_loadout := {weapons = ["spanner", "rivet_gun"], reserve = {rivets = 36}, loaded = {rivet_gun = 12}, injectors = 1, flares = 2}

var player: Player
var hud: Node
var zone: Zone
var finished := false
## Played before anybody wrote down who was killed: then nobody is left to fight.
var peace := false
## What has been walked of the map, or null where there is no map.
var walked: MapWalk

## Host: the zone the partner is in.
var their_zone: Zone

## Where the end of the level leads when it has been played: the next level, and the checkpoints there and here, as for a WayBack.
var onward: Array = []

var _seen_zones := {}
var _loose := {}
var _dead := {}
var _keeping := false
var _keep_at: Checkpoint

func _enter_tree() -> void:
	# Scenery may be animated per frame; bodies that move in physics opt back in.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.level = self
	if level_id:
		Game.level_id = level_id
	var state: Dictionary = Game.level_states.get(String(level_id), {})
	peace = Game.looking and state.get("peace", not state.has("dead"))
	Coop.prepare(self)

func _ready() -> void:
	for world: WorldEnvironment in find_children("*", "WorldEnvironment", true, false):
		Settings.apply_environment(world.environment)
	if Game.loadout.weapons.is_empty() and get_tree().current_scene == self and Game.reached.is_empty():
		Game.loadout = Loadout.from_dict(test_loadout)
	_check_navigation()
	# Some bodies are given their models at the end of this frame
	get_tree().process_frame.connect(_hold_paint, CONNECT_ONE_SHOT)
	Music.set_theme(theme)
	Music.set_state(&"calm")
	var state: Dictionary = Game.level_states.get(String(level_id), {})
	load_state(state)
	walked = MapWalk.begin(self, state, _seen_zones)
	_spawn_player()
	hud = Hud.new()
	add_child(hud)
	Story.prepare(self)
	Game.level_started.emit(self)
	_begin.call_deferred()

func _begin() -> void:
	# A guest has its own save open, and what it knows of finished chapters and openings is the host's
	var into := "" if Coop.guest else SaveFile.path
	await get_tree().physics_frame
	while Game.placing:
		await get_tree().process_frame
	await Coop.gather()
	if (first_objective or Game.looking) and not Game.objective:
		Game.set_objective(first_objective)
	if not Game.checkpoint_id:
		hud.show_title(title)
		if intro_cutscene:
			var seen: bool = Game.openings.has(String(level_id)) or not Game.looking.is_empty()
			await Story.cutscene(intro_cutscene, seen)
			# Left in the middle of it, the save may already be another one
			if not seen and is_inside_tree() and process_mode != PROCESS_MODE_DISABLED and SaveFile.path == into:
				Game.openings[String(level_id)] = true
				Game.save_completed()
	_start()
	began.emit()

## Override for level logic that needs the player to exist.
func _start() -> void:
	pass

func _exit_tree() -> void:
	if Game.level == self:
		Game.level = null

# ---- player ------------------------------------------------------------

func _spawn_player() -> void:
	player = Coop.new_player()
	player.name = "Player"
	var at := _start_transform()
	player.position = at.origin
	player.rotation.y = at.basis.get_euler().y
	add_child(player)
	player.died.connect(func(hit: Hit) -> void: hud.show_death(hit))

func _start_transform() -> Transform3D:
	if Game.checkpoint_id:
		for c: Checkpoint in get_tree().get_nodes_in_group(&"checkpoint"):
			if is_ancestor_of(c) and c.save_key() == Game.checkpoint_id:
				return c.spawn_transform()
	var start := find_child("PlayerStart", true, false) as Node3D
	if not start:
		push_warning("%s has no PlayerStart" % name)
		return Transform3D(Basis.IDENTITY, Vector3.UP)
	return start.global_transform

# ---- zones and environment ---------------------------------------------

func enter_zone(next: Zone) -> bool:
	zone = next
	var first := see_zone(next)
	if (first or next.unannounced) and next.title and next.announce and hud:
		hud.show_place(next.title)
	next.unannounced = false
	zone_entered.emit(next, first)
	return first

## True the first time anybody comes to a zone.
func see_zone(next: Zone) -> bool:
	var first := not _seen_zones.has(String(next.name))
	_seen_zones[String(next.name)] = true
	return first

## Cross-fade the main fog, ambient and exposure values to those of another Environment.
func blend_environment(to: Environment, time := 3.0) -> void:
	var worlds := find_children("*", "WorldEnvironment", true, false)
	if not worlds:
		return
	var env: Environment = (worlds[0] as WorldEnvironment).environment
	var tween := create_tween().set_parallel()
	for key: String in ["fog_light_color", "fog_density", "ambient_light_color", "ambient_light_energy", "tonemap_exposure",
			"volumetric_fog_density", "volumetric_fog_albedo", "background_color"]:
		tween.tween_property(env, key, to.get(key), time)

func _hold_paint() -> void:
	RestPaint.hold_bodies(self)

# ---- navigation --------------------------------------------------------

func _check_navigation() -> void:
	for region: NavigationRegion3D in find_children("*", "NavigationRegion3D", true, false):
		if not region.navigation_mesh or region.navigation_mesh.get_polygon_count() == 0:
			NavBake.bake(region)

# ---- saving ------------------------------------------------------------

## Everything in group "persistent" has save_key(), save_state() and load_state(value).
func save_state() -> Dictionary:
	var out := {zones = _seen_zones.duplicate(), items = {}, objective = Game.objective, more = _save_more(), dead = _dead.keys()}
	if peace:
		out.peace = true
	for node: Node in get_tree().get_nodes_in_group(&"persistent"):
		if is_ancestor_of(node):
			var state: Variant = node.save_state()
			if state != null:
				out.items[node.save_key()] = state
	if walked:
		out.map = walked.known.write()
	# Things already used up and gone from the tree.
	out.items.merge(_loose)
	return out

## Save what has just been won, as soon as the fighting is over: checkpoints save once, and the next may be far off or used up.
## A death leads back to the last checkpoint, or to `at` when it is given. Tops nobody up.
func keep_progress(at: Checkpoint = null) -> void:
	if at:
		_keep_at = at
	if _keeping:
		return
	_keeping = true
	while Game.in_combat() or _more_coming() or Story.in_cutscene or Game.is_busy() or Coop.together() and not Coop.all_up():
		await get_tree().create_timer(0.5, false).timeout
	_keeping = false
	var place := _keep_at
	_keep_at = null
	# Left behind meanwhile, or lost: that must not write over the save
	if Coop.guest or finished or process_mode == PROCESS_MODE_DISABLED or not player.alive or not (place or Game.checkpoint_id):
		return
	var was := Game.checkpoint_id
	if place:
		Game.checkpoint_id = place.save_key()
	if Game.save():
		Sfx.play(&"checkpoint")
		Game.checkpoint_reached.emit()
	else:
		Game.checkpoint_id = was

## Between two waves nobody is there to fight, and the fight is not over.
func _more_coming() -> bool:
	return get_tree().get_nodes_in_group(&"encounter").any(func(z: EncounterZone) -> bool: return z.running and (z._waiting or z._pending > 0))

func load_state(data: Dictionary) -> void:
	_seen_zones = data.get("zones", {})
	if data.get("objective", ""):
		Game.set_objective(data.objective)
	var items: Dictionary = data.get("items", {})
	for node: Node in get_tree().get_nodes_in_group(&"persistent"):
		if is_ancestor_of(node) and items.has(node.save_key()):
			var key: String = node.save_key()
			var value: Variant = items[key]
			node.load_state(value)
			if node.is_queued_for_deletion():
				_loose[key] = value
	if Game.crossing:
		for key: String in data.get("dead", []):
			_dead[key] = true
			var body := get_node_or_null(key) as Enemy
			if body:
				body.queue_free()
	_load_more(data.get("more", {}))

## Extra per-level data. Return a dictionary of plain values.
func _save_more() -> Dictionary:
	return {}

func _load_more(_data: Dictionary) -> void:
	pass

## Whoever belongs to the level and has been killed since it was loaded.
func note_dead(who: Enemy) -> void:
	_dead[Persistent.key(who)] = true

## Everybody leaves by a door. A fight that was half done does not begin again, but whoever was left of it is still there.
func break_off() -> void:
	for z: EncounterZone in get_tree().get_nodes_in_group(&"encounter"):
		if is_ancestor_of(z):
			z.break_off()

## Remember the state of something about to leave the tree.
func keep(key: String, state: Variant) -> void:
	_loose[key] = state

# ---- secrets and the end -----------------------------------------------

func secrets() -> Vector2i:
	var found := 0
	var all := get_tree().get_nodes_in_group(&"secret").filter(func(n: Node) -> bool: return is_ancestor_of(n))
	for s: Secret in all:
		found += int(s.found)
	return Vector2i(found, all.size())

## A way out that is walked into: `go` once everyone stands in it. Alone that is at once; of two, whoever comes first is told
## to wait, and whoever is down has to be fetched. Nobody waits while `open` says no.
func way_out(door: TriggerVolume, go: Callable, open := func() -> bool: return true) -> void:
	var waiting := [false]
	door.player_entered.connect(func(_p: Player) -> void:
		if waiting[0] or not open.call():
			return
		waiting[0] = true
		var told: Array[Node3D] = []
		while door.has_player() and Coop.together() and not (Coop.all_up() and door.holds_all()):
			var here := door.get_overlapping_bodies()
			for who in here:
				if who is Player and who not in told and Coop.all_up():
					Coop.tale.ask_to_wait(who)
					told.append(who)
			told.assign(told.filter(func(who: Node3D) -> bool: return who in here))
			await get_tree().create_timer(0.25, false).timeout
		waiting[0] = false
		if door.has_player():
			go.call())

## End the level: outro, summary, then the next one.
func finish() -> void:
	if finished or Coop.guest:
		return
	finished = true
	if Game.looking:
		player.set_control(false)
		if onward and Game.leads_back(onward[0], onward[1]):
			Game.go_through(onward[0], onward[1], onward[2])
		else:
			Game.back_to_story()
		return
	if outro_cutscene:
		await Story.cutscene(outro_cutscene)
	player.set_control(false)
	var s := secrets()
	Game.note_cleared(level_id, s)
	# For coming back, and for the map of all places
	break_off()
	Game.level_states[String(level_id)] = save_state()
	ended.emit()
	Game.save_completed()
	hud.show_summary(self)
