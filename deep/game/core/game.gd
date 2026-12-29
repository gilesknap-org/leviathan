extends Node
# Game state, flags, difficulty, saving and moving between levels.

signal flag_changed(flag: StringName, value: Variant)
## Anything enemies can hear. `radius` is how far it carries in the open.
signal noise_made(position: Vector3, radius: float, source: Node)
signal objective_changed(text: String)
signal toast(text: String, icon: StringName)
signal difficulty_changed
signal item_taken(icon: StringName, text: String)
signal checkpoint_reached
## The save has been written.
signal saved
signal secret_found(title: String, found: int, total: int)
signal log_opened(id: StringName, title: String, text: String)
signal boss_changed(boss: Node)
signal level_started(level: Node)
## A level is about to be loaded: everything it needs is set.
signal entering(id: StringName)
## Leaving the levels for another scene, such as the title.
signal leaving_for(path: String)
## A chapter could not be opened. The menu that asked for it says so.
signal chapter_failed(text: String)

## The order of play. A level may come more than once (`step` says which time this is). A `planned`
## one is passed over while its scene does not exist. `pair`: made safe for two; until then two players
## are not offered it.
const LEVELS: Array[Dictionary] = [
	{id = &"l1_station", title = "Station Nine", after = "Station Nine", pair = true},
	{id = &"kettle", title = "The Kettle", after = "The Kettle", planned = true, pair = true},
	{id = &"heights", title = "Halden Heights", after = "Halden Heights", planned = true, pair = true},
	{id = &"kettle", title = "The Kettle", after = "The Kettle", planned = true, pair = true},
	{id = &"l2_workings", title = "The Workings", after = "The Workings", pair = true},
	{id = &"l3_cisterns", title = "The Cisterns", after = "The Cisterns", pair = true},
	{id = &"topside", title = "Topside", after = "Topside", planned = true, pair = true},
	{id = &"l4_fever", title = "The Fever", after = "The Fever", pair = true},
	{id = &"garden", title = "The Garden", after = "The Garden", planned = true, pair = true},
	{id = &"l5_engine", title = "The Engine", after = "The Engine", pair = true},
]
## For two only, and offered to nobody: the rooms that two learn their tools in, kept to try things in. See Coop.trying.
const COURSE := {id = &"induction", title = "The Induction", after = "The Induction", pair = true}
const TITLE_SCENE := "res://ui/title.tscn"
const UNAVAILABLE := "This chapter is unavailable. Choose another from Chapters."
const SAVE_FAILED := "Could not save. Check free space and try again."

var flags := {warden_truce = false, revealed = false}
var difficulty := Tuning.STANDARD:
	set(value):
		var was := difficulty
		difficulty = clampi(value, 0, 2)
		Tuning.difficulty = difficulty
		if difficulty != was:
			difficulty_changed.emit()
var loadout := Loadout.new()
var level: Node
var level_id := &""
## Where in chapters() the player has got to.
var step := 0
## Two have finished the last chapter there is for them, and have what comes next still before them. See wait_for_more().
var waiting := false
## Back in a level that has been played, the story place: {level, checkpoint, objective}, and `trail`, the levels one came through
## from there. Otherwise empty.
## A save made meanwhile stands at the story place, so nothing that happens here can cost it. `step` stays the story's too.
var looking := {}
## The level now loading is come to by a door, not from a save: whoever was killed in it stays dead.
var crossing := false
## The cleared levels this run of the story came through: {id: a mark, new each time it is finished}. What lies in
## `level_states` for one of these is always from that time through it (but for older saves, which may hold a later one).
var behind := {}
var checkpoint_id := ""
## Levels whose opening scene has been watched, so that dying does not bring it back.
var openings := {}
var level_states := {}
var level_starts := {}
var reached: Array = []
var completed := {}
var stats := {kills = 0, deaths = 0, shots = 0, hits = 0, damage_taken = 0.0}
var seconds := 0.0
## Everything read or heard: [{id, title, text}].
## `later` marks what was found further on than the chapter being replayed.
var journal: Array = []
## Those of Tully's lines that help, once said: see Clues.
var clues: Array = []
## Who and what is in Mr Lamb's height register: {id: {times, later}}. See core/heights.json.
var measured := {}
var objective := ""
var boss: Node:
	set(value):
		boss = value
		boss_changed.emit(value)

## Below 1 while wind or machinery covers sound; WindVolume and levels set it.
var hearing_scale := 1.0
## Something the title screen has to tell the player when it opens.
var trouble := ""

var _fighting := {}
var _calm_for := 100.0
var _transit: Transit
var _packed: PackedScene
var _packed_path := ""
## What the level's scripts asked for, read beforehand and kept, or going back to a checkpoint would read it all again.
var _needs: Array[Resource] = []
var _busy := false
## A level has come into the tree and is being drawn for the first time. Its opening waits for that.
var placing := false
## The same, and until everything that may turn up in it has been drawn once too (Warmup): the game stands still again and again.
var drawing := false
var _find_waits := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_transit = Transit.new()
	add_child(_transit)
	add_child(Meals.new())
	log_opened.connect(_keep_log)
	flag_changed.connect(_keep_find.unbind(2))
	item_taken.connect(_keep_find.unbind(2))
	secret_found.connect(_keep_find.unbind(3))
	log_opened.connect(_keep_find.unbind(3))

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if is_instance_valid(level):
		seconds += delta
	if in_combat():
		_calm_for = 0.0
	else:
		_calm_for += delta

# ---- flags -------------------------------------------------------------

func flag(id: StringName) -> Variant:
	return flags.get(String(id), false)

func set_flag(id: StringName, value: Variant = true) -> void:
	if flags.get(String(id)) == value or (Coop.guest and not Coop.telling):
		return
	flags[String(id)] = value
	flag_changed.emit(id, value)

func title() -> String:
	return "LEVIATHAN" if knows(flags) else "STATION NINE"

## Whether whoever holds these flags has ever seen the Eye open, on this run or before a replay.
static func knows(of: Dictionary) -> bool:
	return of.get("revealed", false) or of.get("seen_reveal", false)

func set_objective(text: String) -> void:
	if looking:
		text = looking.get("objective", "")
	# For the guest only the host's own word counts, not what a script here makes of a flag the host sent.
	if text == objective or (Coop.guest and not Coop.tale.giving_objective):
		return
	objective = text
	objective_changed.emit(text)

func _keep_log(id: StringName, title_: String, text: String) -> void:
	for entry: Dictionary in journal:
		if entry.id == String(id):
			entry.erase("later")
			return
	journal.append({id = String(id), title = title_, text = text})

## What the journal shows. On a replay, later finds stay hidden until the Eye opens again.
func read_so_far() -> Array:
	return journal.filter(func(entry: Dictionary) -> bool: return flag(&"revealed") or not entry.get("later", false))

## Enter somebody in Mr Lamb's height register. Beaten creatures enter themselves.
func measure(id: StringName) -> void:
	var was: Dictionary = measured.get(String(id), {})
	measured[String(id)] = {times = int(was.get("times", 0)) + 1}

## Who the register shows. The same rule as the journal, except that seeing the Eye is not enough
## for the island: that is Mr Lamb's to say.
func measured_so_far() -> Array:
	return measured.keys().filter(func(id: String) -> bool:
		return not measured[id].get("later", false) or flag(&"revealed") and id != "island")

# ---- combat and noise --------------------------------------------------

func make_noise(position: Vector3, radius: float, source: Node = null) -> void:
	if radius > 0.0:
		noise_made.emit(position, radius, source)

func enter_combat(who: Node) -> void:
	_fighting[who.get_instance_id()] = who

func leave_combat(who: Node) -> void:
	_fighting.erase(who.get_instance_id())

func in_combat() -> bool:
	for id: int in _fighting.keys():
		if not is_instance_id_valid(id):
			_fighting.erase(id)
	return not _fighting.is_empty()

## Seconds since the last fight ended.
func calm_for() -> float:
	return 0.0 if in_combat() else _calm_for

# ---- level flow --------------------------------------------------------

## Tests point ids at other scenes here.
var level_paths := {}

func level_path(id: StringName) -> String:
	return level_paths[id] if level_paths.has(id) else "res://levels/%s/%s.tscn" % [id, id]

func has_level(id: StringName) -> bool:
	return ResourceLoader.exists(level_path(id))

## The chapters of this kind of game, in order.
func chapters() -> Array[Dictionary]:
	return Coop.chapters() if Coop.active else LEVELS

func title_of(id: StringName) -> String:
	for chapter in LEVELS + [COURSE]:
		if chapter.id == id:
			return chapter.title
	return ""

## This time round if it is the level being played, otherwise the first time it comes.
func level_index(id: StringName) -> int:
	var list := chapters()
	if step < list.size() and list[step].id == id:
		return step
	for i in list.size():
		if list[i].id == id:
			return i
	return -1

## Which time round this place in chapters() is for its level: 0 the first.
func turn_of(index: int) -> int:
	var list := chapters().slice(0, index + 1)
	return list.filter(func(entry: Dictionary) -> bool: return entry.id == list[-1].id).size() - 1 if list else 0

## The place in chapters() of a level's nth turn, or -1. Saves name it so, for the list is not the same with two players,
## and may grow.
func place_of(id: String, turn: int) -> int:
	var list := chapters()
	for i in list.size():
		if String(list[i].id) == id and turn_of(i) == turn:
			return i
	return -1

func new_game(difficulty_: int) -> void:
	if _busy:
		return
	difficulty = difficulty_
	flags = {warden_truce = false, revealed = false}
	loadout = Loadout.new()
	level_states = {}
	level_starts = {}
	waiting = false
	behind = {}
	reached = []
	completed = {}
	journal = []
	clues = []
	measured = {}
	openings = {}
	seconds = 0.0
	stats = {kills = 0, deaths = 0, shots = 0, hits = 0, damage_taken = 0.0}
	start_level(chapters()[0].id, 0)

## Enter a level from its beginning with the current loadout. `at` is its place in chapters().
## `room` is what it is to look like, when that is not how it begins.
func start_level(id: StringName, at := -1, room := {}) -> void:
	if not has_level(id):
		chapter_failed.emit(UNAVAILABLE)
		return
	step = at if at >= 0 else maxi(level_index(id), 0)
	# The story comes through the Kettle a second time
	if not room and turn_of(step) > 0 and behind.has(String(id)):
		room = level_states.get(String(id), {})
	looking = {}
	waiting = false
	_keep_room(String(id))
	level_states.erase(String(id))
	behind.erase(String(id))
	level_starts[String(id)] = _start_of(step)
	if room:
		level_states[String(id)] = room
		level_starts[String(id)].room = room.duplicate(true)
	if String(id) not in reached:
		reached.append(String(id))
	checkpoint_id = ""
	if await _enter(id):
		save()

## What they have as they come to this place in chapters(), for going back to it later.
func _start_of(place: int) -> Dictionary:
	return {loadout = loadout.to_dict(), flags = flags.duplicate(true), stats = stats.duplicate(), seconds = seconds,
		step = place, turn = turn_of(place), behind = behind.duplicate(), other = level_states.get("coop", {}).duplicate(true),
		read = read_so_far().map(func(entry: Dictionary) -> String: return entry.id),
		clues = Clues.so_far(), measured = measured_so_far()}

## Replay a level reached before, as it was first entered.
func replay_level(id: StringName) -> void:
	if not has_level(id):
		chapter_failed.emit(UNAVAILABLE)
		return
	var start: Dictionary = level_starts.get(String(id), {})
	var known := _known()
	loadout = Loadout.from_dict(start.get("loadout", {}))
	# The other player's things, in a game for two. Without any they get a copy of these
	level_states.erase("coop")
	if start.get("other"):
		level_states["coop"] = start.other.duplicate(true)
	elif known[1]:
		level_states["coop"] = loadout.for_another().to_dict()
	_still_know(known)
	_put_rooms_back(start)
	openings.erase(String(id))
	var seen := knows(flags)
	flags = start.get("flags", flags).duplicate(true)
	behind = start.get("behind", {}).duplicate()
	flags["seen_reveal"] = seen or knows(flags)
	_set_back(start)
	Clues.recall(flags)
	# Older saves have only the place itself.
	start_level(id, place_of(String(id), int(start.turn)) if start.has("turn") else int(start.get("step", -1)), start.get("room", {}).duplicate(true))

## What was found further on is out of sight from now on, and what was known as the chapter first began is not: an earlier one,
## played again meanwhile, may have hidden it.
func _set_back(start: Dictionary) -> void:
	if start.has("read"):
		for entry: Dictionary in journal:
			put_off(entry, entry.id not in start.read)
	if start.has("measured"):
		for who: String in measured:
			put_off(measured[who], who not in start.measured)
	Clues.set_back(start.get("clues", []))

static func put_off(entry: Dictionary, on: bool) -> void:
	if on:
		entry["later"] = true
	else:
		entry.erase("later")

## With `from_the_top` the level's opening is shown again.
func continue_game(from_the_top := false) -> void:
	if read_save():
		if from_the_top:
			openings.erase(String(level_id))
		await _enter(level_id)

## The save of a game that was begun and never played: the first chapter as it was entered, and nothing kept since.
static func is_untouched(data: Dictionary) -> bool:
	return data.level and int(data.step) == 0 and not data.checkpoint and not data.completed and float(data.seconds) < 10.0

## The least one comes back from a death with: enough to fight on. On Nightmare it is half the health and nothing else.
const RETRY := {health = 75.0, injectors = 1, rivets = 40, shells = 6}
const RETRY_NIGHTMARE := {health = 50.0}

## Back to the last checkpoint, after a death or because the player asks for it. Progress since then is lost.
func retry(died := true) -> void:
	stats.deaths += int(died)
	if looking:
		# Nothing here is lost by dying, and the save has another place in it
		crossing = true
		_revive()
		save()
		await _enter(level_id, 0.25)
		return
	var deaths: int = stats.deaths
	var heard := clues
	var known := _known()
	var data := SaveFile.read()
	if StringName(data.level) == level_id and data.level:
		restore(data)
		# What they have been told they know.
		clues = heard
		stats.deaths = deaths
	else:
		var start: Dictionary = level_starts.get(String(level_id), {})
		if start:
			loadout = Loadout.from_dict(start.get("loadout", {}))
		level_states.erase(String(level_id))
	_still_know(known)
	_revive()
	await _enter(level_id, 0.25)

## What the two players have been told (Loadout.known), this one's first. Going back to an earlier time does not undo it.
func _known() -> Array[Array]:
	return [loadout.known.duplicate(), level_states.get("coop", {}).get("known", []).duplicate()]

func _still_know(known: Array[Array]) -> void:
	loadout.learn(known[0])
	if level_states.has("coop"):
		var theirs := Loadout.from_dict(level_states.coop)
		theirs.learn(known[1])
		level_states.coop = theirs.to_dict()

func retry_floor() -> Dictionary:
	return RETRY_NIGHTMARE if difficulty == Tuning.NIGHTMARE else RETRY

func _revive() -> void:
	loadout.fill_to(retry_floor())
	# The other player's things, in a game for two
	if level_states.has("coop"):
		var theirs := Loadout.from_dict(level_states.coop)
		theirs.fill_to(retry_floor())
		level_states.coop = theirs.to_dict()

## The place in chapters() after `index`, or -1. Passes over planned levels that are not built yet, and
## over a second turn of the same level when nothing lies between.
func _after(index: int) -> int:
	var list := chapters()
	for i in range(index + 1, list.size()):
		var planned: bool = list[i].get("planned", false)
		if list[i].id != list[index].id and (has_level(list[i].id) or not planned):
			return i
	return -1

## The chapter after this one, or nothing after the last.
func next_id() -> StringName:
	var next := _after(level_index(level_id)) if level_index(level_id) >= 0 else -1
	return chapters()[next].id if next >= 0 else &""

func next_level() -> void:
	if next_id():
		start_level(next_id(), _after(level_index(level_id)))
	elif Coop.active and Coop.more_to_come():
		Coop.tale.rest(wait_for_more())
	else:
		to_scene("res://ui/credits.tscn")

## What they carried out of the last chapter there was for two, in level_starts until the next one opens. No level has this name.
const CARRIED := "carried"

## Two have come to the end of what is theirs so far. The save keeps this, so that they can go on from here one day.
func wait_for_more() -> bool:
	waiting = true
	level_starts[CARRIED] = _start_of(step).merged({after = String(level_id)})
	return save()

## A chapter may have opened since the save was put to wait. If so, the save stands at its beginning from now on, or, when
## they have gone back to play an earlier one again, has it open in Chapters.
func open_what_waited() -> void:
	var data := SaveFile.read()
	var kept: Dictionary = data.level_starts.get(CARRIED, {})
	var from := place_of(str(kept.get("after", "")), int(kept.get("turn", 0)))
	var next := _after(from) if from >= 0 else -1
	if next < 0 or not has_level(chapters()[next].id):
		return
	var id := String(chapters()[next].id)
	data.level_starts.erase(CARRIED)
	kept.erase("after")
	kept.merge({step = next, turn = turn_of(next)}, true)
	data.level_starts[id] = kept
	if id not in data.reached:
		data.reached.append(id)
	if data.waiting:
		data.merge({waiting = false, level = id, step = next, chapter = id, turn = kept.turn, checkpoint = ""}, true)
		data.level_states.erase(id)
	SaveFile.write(data)

## A level or a screen is being changed. Nothing may pause the game or start another change meanwhile.
func is_busy() -> bool:
	return _busy

## A level is over: how many hidden places were found, and that this run has come through it.
func note_cleared(id: StringName, found: Vector2i) -> void:
	completed[String(id)] = {secrets = found.x, of = found.y}
	behind[String(id)] = randi()

## Whether a way to a level that has been played is open: the story came through it, however often it has been started again since. The Kettle
## is a place more than a level, and is open to whoever finds a way there. Into the story's own level it leads only to a spot
## already reached there, so no way round can pass over a part of the story.
func leads_back(id: StringName, arrive: String) -> bool:
	if _busy or not has_level(id) or id == level_id:
		return false
	if looking and id == StringName(str(looking.level)):
		return arrive == str(looking.checkpoint) or level_states.get(String(id), {}).get("items", {}).has(arrive)
	return id == &"kettle" or behind.has(String(id))

## Through a door to a level that has been played, or from there back towards the story: every crossing but the first one onwards,
## which is next_level(). The level is as it was left, and what is found or used up there counts in the story at once. `arrive` and
## `stop` are checkpoints (their save_key): there, and here by the door.
func go_through(id: StringName, arrive: String, stop: String) -> void:
	if not leads_back(id, arrive):
		return
	if looking and id == StringName(str(looking.level)):
		await back_to_story(arrive)
		return
	if is_instance_valid(level):
		var here := level.get_node_or_null(stop) as Checkpoint
		if here and not here.used:
			here.activate()
		if looking:
			level.break_off()
	checkpoint_id = stop
	save()
	if not looking:
		looking = {level = String(level_id), checkpoint = stop, objective = objective, trail = []}
	if String(id) == towards_story():
		looking.trail.pop_back()
	else:
		looking.trail.append(String(level_id))
	_keep_room(String(id))
	checkpoint_id = arrive
	crossing = true
	if not await _enter(id):
		looking = {}

## Back on the way through played levels: the next one towards the story. Otherwise empty.
func towards_story() -> String:
	return looking.trail.back() if looking and looking.trail else ""

## Back into the story, with all that was found: at the checkpoint `arrive`, or where it was left.
func back_to_story(arrive := "") -> void:
	if _busy or not looking:
		return
	if is_instance_valid(level):
		level.break_off()
	save()
	level_id = StringName(str(looking.level))
	checkpoint_id = arrive if arrive else str(looking.checkpoint)
	looking = {}
	crossing = true
	if await _enter(level_id):
		save()

## A cleared level is about to change. Every chapter that can be started again from after it keeps the level as it was, for its
## things go with what was carried then: in level_starts, as `rooms`.
func _keep_room(id: String) -> void:
	for start: Dictionary in level_starts.values():
		if _same_room(start, id) and level_states.has(id) and id not in start.get_or_add("rooms", {}):
			start.rooms[id] = level_states[id].duplicate(true)

## A chapter is started again, with what was carried into it. The levels before it are again as they were then, so that whatever
## was found in them since can be found again. One that has been started again meanwhile and left half-way is whole again too.
func _put_rooms_back(start: Dictionary) -> void:
	for id: String in behind:
		_keep_room(id)
	for id: String in start.get("behind", {}):
		if id in start.get("rooms", {}):
			level_states[id] = start.rooms[id].duplicate(true)
		elif not _same_room(start, id) and level_states.has(id):
			# Older saves have not kept it. Whatever stands there now is at peace, as in Level.peace
			level_states[id].erase("dead")

## This beginning of a chapter comes after the level as this run came through it.
func _same_room(start: Dictionary, id: String) -> bool:
	return behind.has(id) and int(behind[id]) == int(start.get("behind", {}).get(id, -1))

## Whatever is found while looking round is saved at once: the checkpoints there have done their work.
func _keep_find() -> void:
	if not looking or _busy or _find_waits:
		return
	_find_waits = true
	await get_tree().process_frame
	_find_waits = false
	if looking and not _busy and is_instance_valid(level):
		save()

func to_title() -> void:
	if looking:
		save()
	Coop.leave()
	to_scene(TITLE_SCENE)

func to_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	leaving_for.emit(path)
	await _transit.close(0.6)
	_leave()
	looking = {}
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await _transit.open(0.8)
	_busy = false

## Load a level as things stand, without starting it afresh or saving.
func enter_level(id: StringName) -> void:
	await _enter(id)

func _enter(id: StringName, fade := 0.8) -> bool:
	if _busy:
		return false
	var path := level_path(id)
	if not has_level(id):
		chapter_failed.emit(UNAVAILABLE)
		return false
	_busy = true
	var before := level_id
	# The old level must not play on under the fade: its damage would land on the restored loadout.
	get_tree().paused = true
	level_id = id
	entering.emit(id)
	await _transit.close(fade)
	_leave()
	if _packed_path != path:
		await Ahead.wake(self)
		var needs: Array[Resource] = []
		_packed = await _transit.load_scene(path, id, title_of(id), needs)
		_packed_path = path
		_needs = needs
	# Made in one frame and put in place in the next, as each takes a while
	var made := _packed.instantiate() if _packed else null
	await get_tree().process_frame
	if made and DisplayServer.get_name() != "headless":
		# The level being left need not be drawn under the black
		get_tree().root.disable_3d = true
		await Ahead.prepare(made, _needs, self)
	var ok := made != null and get_tree().change_scene_to_node(made) == OK
	if ok:
		drawing = true
		if DisplayServer.get_name() != "headless":
			await _first_look()
		for i in 3:
			await get_tree().process_frame
		await Warmup.run(level as Level)
		drawing = false
	else:
		get_tree().root.disable_3d = false
		_packed_path = ""
		level_id = before
		if is_instance_valid(level):
			trouble = UNAVAILABLE
			Coop.leave()
			get_tree().change_scene_to_file(TITLE_SCENE)
	await _transit.open(fade)
	_busy = false
	crossing = false
	if not ok:
		chapter_failed.emit(UNAVAILABLE)
	return ok

## The level is just coming into the tree. The first picture is still without it, so that the loading screen is not still for getting it ready
## and for drawing it in one go, and the next ones reach further and further into it.
func _first_look() -> void:
	placing = true
	var view := get_tree().root
	while not get_tree().current_scene:
		await get_tree().process_frame
	view.disable_3d = false
	var camera := view.get_camera_3d()
	if camera:
		var far := camera.far
		for reach: float in [4.0, 15.0, 50.0, far]:
			camera.far = reach
			await get_tree().process_frame
			# Some levels have a say in it themselves
			if not is_instance_valid(camera) or camera.far != reach:
				break
	placing = false

func _leave() -> void:
	# The level being left stays in the tree while the next one loads. It must not open menus or pause the game.
	if is_instance_valid(level):
		level.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	Engine.time_scale = 1.0
	# A scene cut short runs what waited for its end, and that sets flags. They belong to the level being left, not to
	# the save just read: the pump hall's fight would count as begun, and never come.
	var kept := flags.duplicate(true)
	Story.stop()
	flags = kept
	_fighting.clear()
	hearing_scale = 1.0
	AttackTokens.clear()
	boss = null
	objective = ""
	Settings.forget_environments()
	Settings.muffle(0.0)
	Fx.clear()

# ---- saving ------------------------------------------------------------

func snapshot() -> Dictionary:
	var out := {
		difficulty = difficulty, level = String(level_id), checkpoint = checkpoint_id, flags = flags.duplicate(true),
		step = step, chapter = String(chapters()[step].id) if step < chapters().size() else "", turn = turn_of(step),
		loadout = loadout.to_dict(), level_states = level_states.duplicate(true),
		level_starts = level_starts.duplicate(true), reached = reached.duplicate(), completed = completed.duplicate(true),
		stats = stats.duplicate(), journal = journal.duplicate(true), clues = clues.duplicate(true), measured = measured.duplicate(true), openings = openings.duplicate(), seconds = seconds,
		waiting = waiting, behind = behind.duplicate(),
	}
	if looking:
		for key: String in ["level", "checkpoint"]:
			out[key] = looking[key]
		# Dead over there is not dead in the story
		for of: Dictionary in [out.loadout, out.level_states.get("coop", {})]:
			if of and float(of.health) <= 0.0:
				of.health = retry_floor().health
	return out

func restore(data: Dictionary) -> void:
	difficulty = int(data.difficulty)
	level_id = StringName(data.level)
	step = clampi(int(data.step), 0, LEVELS.size())
	# Older saves have only the place.
	if data.chapter:
		step = maxi(place_of(data.chapter, int(data.turn)), 0)
	looking = {}
	behind = data.behind
	checkpoint_id = str(data.checkpoint)
	flags = {warden_truce = false, revealed = false}
	flags.merge(data.flags, true)
	loadout = Loadout.from_dict(data.loadout)
	level_states = data.level_states
	level_starts = data.level_starts
	reached = data.reached
	completed = data.completed
	journal = data.journal
	clues = data.clues
	Clues.recall(flags)
	measured = data.measured
	openings.merge(data.openings)
	stats.merge(data.stats, true)
	seconds = data.seconds
	waiting = data.waiting

## In the middle of a game: it counts from now on, and also when one goes back to the last save, of which nothing else changes.
## False when that could not be written.
func choose_difficulty(to: int) -> bool:
	difficulty = to
	var data := SaveFile.read()
	if not data.level:
		return true
	data.difficulty = difficulty
	return SaveFile.write(data)

func save() -> bool:
	if Coop.guest:
		return false
	if is_instance_valid(level) and level.has_method("save_state"):
		level_states[String(level_id)] = level.save_state()
		if looking and level.level_id != &"kettle":
			var found: Vector2i = level.secrets()
			completed[String(level_id)].merge({secrets = maxi(found.x, int(completed[String(level_id)].secrets)), of = found.y}, true)
	var ok := SaveFile.write(snapshot())
	if ok:
		saved.emit()
	else:
		toast.emit(SAVE_FAILED, &"warning")
	return ok

## Note a finished chapter, or an opening watched, without moving the place to continue from.
func save_completed() -> void:
	var data := SaveFile.read()
	if data.level:
		data.completed = completed
		data.openings = openings
		if not SaveFile.write(data):
			toast.emit(SAVE_FAILED, &"warning")

## Not while a level is loading: that one would come up with another place in the story.
func read_save() -> bool:
	if _busy:
		return false
	var data := SaveFile.read()
	if not data.level:
		return false
	# What was watched in another game, one player's or two's, was not watched in this one.
	openings = {}
	restore(data)
	return true
