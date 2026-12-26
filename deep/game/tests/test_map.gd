extends Node
# The map: every level has one with every name on it, it shows what was walked and nothing else, it is kept, and
# a pad alone or the keys alone can do everything with it.

const L1 := "res://levels/l1_station/l1_station.tscn"

var bad: Array[String] = []
var level: Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func open(path: String, states := {}) -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.checkpoint_id = ""
	Game.objective = ""
	Game.step = 0
	Game.level_states = states
	Game.loadout = Loadout.from_dict({weapons = ["spanner"]})
	Game.reached = ["x"]
	level = load(path).instantiate()
	level.intro_cutscene = &""
	add_child(level)
	await ticks(4)
	level.player.invulnerable = true

func close() -> void:
	Story.stop()
	get_tree().paused = false
	level.queue_free()
	await ticks(2)
	Game.reached = []
	Game.level_states = {}
	Game.objective = ""
	Game.flags = {warden_truce = false, revealed = false}

func run() -> Array[String]:
	_plans()
	_joined()
	await _old_save()
	await _walking()
	await _course()
	return bad

# ---- what was baked ----------------------------------------------------

func _plans() -> void:
	for id: StringName in WholeView.PLACES.keys() + [&"topside"]:
		check(Game.LEVELS.any(func(l: Dictionary) -> bool: return l.id == id), "%s is no level" % id)
	check(LevelPlan.of(&"induction") == null, "the course has a map")
	for chapter in Game.LEVELS:
		var id: StringName = chapter.id
		if not Game.has_level(id):
			continue
		var plan := LevelPlan.of(id)
		check(plan != null, "%s has no map: run deep/tools/map/map.sh" % id)
		if plan:
			_plan(plan)
			_zones(plan)

func _plan(plan: LevelPlan) -> void:
	var known := MapKnown.new(plan)
	var view := MapView.new()
	add_child(view)
	view.show_level(known)
	check(view.storeys().is_empty() and view.labels().is_empty() and known.share() == 0.0, "%s: something shows before anybody was there" % plan.id)
	# Everything entered and walked, no hidden place found.
	for z: Dictionary in plan.zones:
		known.zones[z.name] = true
	known.seen.fill(1)
	var said := {}
	view.show_level(known)
	for storey: int in view.storeys():
		view.storey = storey
		for l: Dictionary in view.labels():
			said[l.text] = true
	var rooms := plan.rooms.map(func(r: Dictionary) -> String: return r.title)
	var a_room := func(text: String) -> bool: return rooms.any(func(r: String) -> bool: return r.nocasecmp_to(text) == 0)
	for text: String in said:
		check(text in rooms or not a_room.call(text), "%s: %s is written in its room and outside it" % [plan.id, text])
	for z: Dictionary in plan.zones:
		var home := plan.patches.filter(func(p: Dictionary) -> bool: return p.zone == plan.zones.find(z) and p.secret < 0)
		if z.announce and z.title:
			check(not home.is_empty() and (said.has(MapView.short(z.title, plan.title)) or a_room.call(MapView.short(z.title, plan.title)) or home.all(func(p: Dictionary) -> bool: return p.named)), "%s: no name for %s" % [plan.id, z.title])
	for r: Dictionary in plan.rooms:
		check(said.has(r.title), "%s: no name for the room %s" % [plan.id, r.title])
	for i in plan.secrets.size():
		var s: Dictionary = plan.secrets[i]
		check(not said.has(s.title), "%s: %s is named before it is found" % [plan.id, s.title])
		check(s.open or plan.patches.any(func(p: Dictionary) -> bool: return p.secret == i), "%s: %s has no floor" % [plan.id, s.title])
	for i in plan.patches.size():
		check(known.shows(i) == (plan.patches[i].secret < 0), "%s: patch %d shows a hidden place, or not itself" % [plan.id, i])
	# Found, it is there.
	known.found.fill(1)
	for i in plan.secrets.size():
		check(not view._secret_at(i).is_empty(), "%s: nowhere to write %s" % [plan.id, plan.secrets[i].title])
	view.queue_free()
	# Written down and read again.
	var text := known.write()
	check(text.length() < 8000, "%s: %d letters in the save" % [plan.id, text.length()])
	var again := MapKnown.new(plan)
	again.found.fill(1)
	again.read(text)
	check(absf(again.share() - known.share()) < 0.03, "%s: %.2f of the map kept of %.2f" % [plan.id, again.share(), known.share()])
	var from := Time.get_ticks_usec()
	for i in 400:
		var at: Array = plan.patches[i % plan.patches.size()].at
		plan.patch_at(Vector3(at[0], at[1], at[2]))
	check(Time.get_ticks_usec() - from < 400 * 400, "%s: looking where the player is takes %d us" % [plan.id, (Time.get_ticks_usec() - from) / 400])

## The plan is of the level as it is now.
func _zones(plan: LevelPlan) -> void:
	var state := (load(Game.level_path(StringName(plan.id))) as PackedScene).get_state()
	var titles := {}
	for i in range(1, state.get_node_count()):
		for k in state.get_node_property_count(i):
			if state.get_node_property_name(i, k) == &"title":
				titles[String(state.get_node_name(i))] = state.get_node_property_value(i, k)
	for z: Dictionary in plan.zones:
		check(titles.get(z.name, "") == z.title, "%s: the zone %s is another now: run deep/tools/map/map.sh" % [plan.id, z.name])

func _joined() -> void:
	var view := WholeView.new()
	add_child(view)
	view.size = Vector2(1600, 850)
	for id: StringName in WholeView.PLACES:
		var known := MapKnown.new(LevelPlan.of(id))
		known.seen.fill(1)
		view.known[id] = known
	var topside := MapKnown.new(LevelPlan.of(&"topside"))
	topside.seen.fill(1)
	view.known[&"topside"] = topside
	view.show_all()
	var drawn := view.parts()
	for i in range(4, drawn.size()):
		check(drawn[i] == 0.0, "before the Eye the %s is drawn" % WholeView.PARTS[i])
	check(drawn[3] <= 0.5, "too much of the neck before the Eye")
	view.revealed = true
	view.show_all()
	check(Array(view.parts()).all(func(p: float) -> bool: return p == 1.0), "at the end something is not drawn")
	check(view._places.get_child_count() == WholeView.PLACES.size(), "a place is missing")
	view.queue_free()

# ---- in the level ------------------------------------------------------

func _shown(name_: String) -> int:
	var plan := level.walked.known.plan
	var count := 0
	for i in plan.patches.size():
		var p: Dictionary = plan.patches[i]
		count += int(p.zone >= 0 and plan.zones[p.zone].name == name_ and level.walked.known.shows(i))
	return count

## A save from before there was a map has only its zones.
func _old_save() -> void:
	await open(L1, {l1_station = {zones = {Yard = true, Reception = true, Canteen = true}, items = {}, objective = "", more = {}}})
	for z: String in ["Yard", "Reception", "Canteen"]:
		check(_shown(z) > 0, "old save: %s is not on the map" % z)
	for z: String in ["Dormitories", "Workshop", "PumpHall", "Shaft", "LiftStation", "Gallery"]:
		check(_shown(z) == 0, "old save: %s is on the map" % z)
	await close()

func _tap(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := event.duplicate()
	if up is InputEventJoypadMotion:
		up.axis_value = 0.0
	else:
		up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame

func _button(index: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index as JoyButton
	event.pressed = true
	await _tap(event)

func _push(axis: int, value := 1.0, frames := 12) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis as JoyAxis
	event.axis_value = value
	Input.parse_input_event(event)
	for i in frames:
		await get_tree().process_frame
	event = event.duplicate()
	event.axis_value = 0.0
	Input.parse_input_event(event)
	await get_tree().process_frame

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	await _tap(event)

func _book() -> Notebook:
	var on: Control = level.hud._open
	return on as Notebook if is_instance_valid(on) and not on.is_queued_for_deletion() else null

func _walking() -> void:
	await open(L1)
	check(level.walked != null, "no map in Station Nine")
	await ticks(20)
	check(_shown("Shore") > 0, "the shore is not drawn where the player stands")
	for z: String in ["Yard", "Reception", "Canteen", "Dormitories"]:
		check(_shown(z) == 0, "%s is drawn from the jetty" % z)
	level.player.global_position = Vector3(2, 0.1, -30)
	level.player.velocity = Vector3.ZERO
	await ticks(40)
	check(_shown("Canteen") > 0, "the canteen is not drawn after standing in it")
	for z: String in ["Reception", "Dormitories", "Workshop", "Overlook"]:
		check(_shown(z) == 0, "%s is drawn from the canteen" % z)
	var state := level.save_state()
	var again := MapKnown.from_state(level.walked.known.plan, state)
	check(again.seen == level.walked.known.seen, "the map is not kept as it was")
	for layout in 2:
		Settings.put(&"pad_style", layout)
		await _with_pad()
	Settings.put(&"pad_style", 0)
	await _with_keys()
	# A replay: what comes later stays away until the Eye opens.
	Game.level_states = {l2_workings = {zones = {}, items = {}, map = ""}, l1_station = state}
	check(MapWalk.places().keys() == [&"l1_station"], "a replay shows later places")
	Game.set_flag(&"revealed")
	check(MapWalk.places().size() == 2, "after the Eye the later places stay away")
	await close()

func _with_pad() -> void:
	level.player.view.yaw = 1.2
	await _button(JOY_BUTTON_BACK)
	var book := _book()
	check(book != null and book.page == Notebook.MAP and get_tree().paused, "the pad does not open the map")
	if not book:
		return
	await get_tree().process_frame
	var map: MapView = book._leaf._map
	check(is_equal_approx(map.player.yaw, 1.2), "the arrow on the map does not point where the player looks")
	var said := map.labels().map(func(l: Dictionary) -> String: return l.text)
	check("Canteen" in said and "Dormitories" not in said and "Washroom" not in said, "on the map stands %s" % [said])
	var was := map.zoom
	await _push(JOY_AXIS_TRIGGER_LEFT)
	check(map.zoom < was, "the left trigger does not zoom out")
	was = map.zoom
	await _push(JOY_AXIS_TRIGGER_RIGHT)
	check(map.zoom > was, "the right trigger does not zoom in")
	var centre := map.centre
	await _push(JOY_AXIS_LEFT_X)
	check(map.centre != centre, "the stick does not move the map")
	await _button(JOY_BUTTON_Y)
	var home := map.centre
	map.find_player()
	check(map.centre.is_equal_approx(home), "the pad does not go back to the player")
	var storey := map.storey
	for i in map.storeys().size():
		await _button(JOY_BUTTON_DPAD_UP)
	check(map.storey == map.storeys()[0], "the pad does not go up")
	for i in map.storeys().size():
		await _button(JOY_BUTTON_DPAD_DOWN)
	check(map.storey == map.storeys()[-1] and map.storeys().size() > 1, "the pad does not go down")
	map.storey = storey
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	check(book.page == Notebook.PLACES and book._leaf is WholeScreen, "the pad does not turn to all places")
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	check(book.page == Notebook.JOURNAL and book._leaf is JournalScreen, "the pad does not turn to the journal")
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	check(book.page == Notebook.PLACES, "the pad does not turn back")
	await _button(JOY_BUTTON_B)
	await ticks(2)
	check(_book() == null and not get_tree().paused, "the pad does not close the map")
	await _button(JOY_BUTTON_BACK)
	await _button(JOY_BUTTON_BACK)
	await ticks(2)
	check(_book() == null and not get_tree().paused, "the button that opened the map does not close it")

func _with_keys() -> void:
	await _key(KEY_M)
	var book := _book()
	check(book != null and book.page == Notebook.MAP, "M does not open the map")
	if not book:
		return
	await _key(KEY_E)
	check(book.page == Notebook.PLACES, "E does not turn the page")
	await _key(KEY_J)
	check(book.page == Notebook.JOURNAL, "J does not turn to the journal")
	await _key(KEY_ESCAPE)
	await ticks(2)
	check(_book() == null and not get_tree().paused, "Esc does not close the notebook")
	await _key(KEY_J)
	check(_book() != null and _book().page == Notebook.JOURNAL, "J does not open the journal")
	await _key(KEY_J)
	await ticks(2)
	check(_book() == null, "J does not close the journal")

## Where there is no plan there is only the journal.
func _course() -> void:
	await open("res://tests/arena.tscn")
	check(level.walked == null and not level.save_state().has("map"), "a map where there is none")
	await _button(JOY_BUTTON_BACK)
	var book := _book()
	check(book != null and book.page == Notebook.JOURNAL and not book._tabs.visible, "without a plan the button does not open the journal")
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	check(book != null and book.page == Notebook.JOURNAL, "without a plan the journal has other pages")
	await _button(JOY_BUTTON_B)
	await ticks(2)
	check(_book() == null, "the journal does not close")
	await close()
