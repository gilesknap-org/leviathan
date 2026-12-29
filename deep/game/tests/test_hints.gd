extends Node
# Journal, Hints: how things are done and what Tully has said, kept and shown; his last clue again at one button; and first
# instructions that stay up and take turns.

const L1 := "res://tests/example_level.tscn"

var bad: Array[String] = []
var level: Level:
	get: return Game.level as Level

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout

func settle() -> void:
	while Game.is_busy() or not is_instance_valid(level) or not level.player.controlled:
		await get_tree().process_frame

func send(event: InputEvent, on: bool) -> void:
	event.set("pressed", on)
	Input.parse_input_event(event.duplicate())
	await get_tree().process_frame
	await get_tree().process_frame

func pad(button: JoyButton) -> InputEvent:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event

func key(code: Key) -> InputEvent:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	return event

func tap(event: InputEvent) -> void:
	await send(event, true)
	await send(event, false)

func book() -> Notebook:
	var on: Control = level.hud._open
	return on as Notebook if is_instance_valid(on) and not on.is_queued_for_deletion() else null

func words(of: Node) -> String:
	var out := ""
	for l: Control in of.find_children("*", "Control", true, false):
		if l.is_visible_in_tree() and (l is Label or l is Button):
			out += str(l.get("text")) + "\n"
	return out

func say(id: StringName) -> void:
	Story._say(id, Story.find_line(id))

func run() -> Array[String]:
	var old := SaveFile.path
	SaveFile.path = "user://test_hints.json"
	SaveFile.erase()
	Game.level_paths = {&"l1_station": L1}
	_lines()
	_prompts()
	Game.new_game(Tuning.STANDARD)
	await settle()
	await _nothing_yet()
	await _given()
	await _again()
	await _kept()
	await _older()
	_replayed()
	await _first_words()
	Story.stop()
	get_tree().paused = false
	level.queue_free()
	await get_tree().process_frame
	SaveFile.erase()
	SaveFile.path = old
	Game.level_paths = {}
	Controls.pad_active = false
	return bad

## Every line of his is a clue with a place, or known to be none.
func _lines() -> void:
	for id: String in Story.script_data.direct:
		if Story.script_data.direct[id].who == "tully":
			check(Clues.PLACES.has(id) != (id in Clues.REMARKS), "Tully's line %s belongs in core/clues.gd, either in PLACES or in REMARKS" % id)
	for id: String in Clues.PLACES:
		check(Clues.about(id).size() == 2, "%s belongs to no chapter" % id)
	for id: StringName in QuietPuzzle.hint_lines():
		if "_hint_" in id:
			check(Clues.about(id).size() == 2, "%s has no place" % id)
	for part: String in HowTo.PARTS:
		for id: String in HowTo.PARTS[part][1]:
			check(HowTo.text(id) != "", "nothing says how to %s" % id)
	for id in CoopCoach.ORDER:
		check(HowTo.PARTS.values().any(func(part: Array) -> bool: return id in part[1]), "the prompt '%s' is not in ui/how_to.gd" % id)

## Buttons that say how a table game or a door is used, there and then. Every other button is explained in how_to.gd.
const AT_HAND: Array[String] = ["interact", "fire", "move_left", "move_right", "weapon_prev", "pause"]

## Nobody explains a button, or teaches at all, in words of their own: they would not be in the journal.
func _prompts() -> void:
	var quoted := RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	var button := RegEx.create_from_string("\\{(\\w+)\\}")
	var drawn := RegEx.create_from_string("(?<!set)_text\\(")
	var files := _scripts("res://")
	var teachers := 0
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		var teaches := "\nfunc sign_up(" in text
		teachers += int(teaches)
		for line in text.split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for q in quoted.search_all(line):
				var said := q.get_string(1)
				for b in button.search_all(said):
					check(not Controls.TABLE.has(b.get_string(1)) or b.get_string(1) in AT_HAND,
						"%s explains a button by itself; the words belong in ui/how_to.gd: %s" % [path, said])
				# What the two-player display draws tells how things stand.
				check(not teaches or not " " in said.strip_edges() or drawn.search(line) != null, "%s teaches in words of its own; they belong in ui/how_to.gd: %s" % [path, said])
	check(files.size() > 300 and teachers >= 3, "the scripts were not looked through: %d, %d that teach" % [files.size(), teachers])

func _scripts(at: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for d in DirAccess.get_directories_at(at):
		if d not in ["test", "tests", ".godot"]:
			out.append_array(_scripts(at.path_join(d)))
	for f in DirAccess.get_files_at(at):
		if f.ends_with(".gd") and f != "how_to.gd":
			out.append(at.path_join(f))
	return out

func _nothing_yet() -> void:
	check(Clues.last() == "" and Clues.by_place().is_empty(), "a new game knows clues")
	await tap(key(KEY_T))
	check(not Story._speaking and level.hud._open == null, "the button did something before any clue was given")
	Controls.pad_active = true
	await send(pad(JOY_BUTTON_BACK), true)
	check(book() != null, "with no clue to repeat the map waits for the button to come up")
	await send(pad(JOY_BUTTON_BACK), false)
	check(book() != null, "letting go of the button closed the map")
	await tap(pad(JOY_BUTTON_BACK))
	await wait(0.1)
	check(level.hud._open == null, "the button that opened the map does not close it")
	Controls.pad_active = false
	await tap(key(KEY_J))
	await wait(0.1)
	var said := words(book())
	check("Moving" in said and "None yet." in said, "Hints cannot be opened before a note is found: %s" % said)
	for id: String in Story.script_data.direct:
		check(Story.script_data.direct[id].text not in said, "the journal gives away %s" % id)
	await tap(key(KEY_J))
	await wait(0.1)

func _given() -> void:
	var given := [0]
	var count := func() -> void: given[0] += 1
	Story.clue_given.connect(count)
	say(&"d1_thump")
	check(Clues.last() == "" and given[0] == 0, "a remark counts as a clue")
	say(&"d1_tunnel_two")
	check(Clues.last() == "d1_tunnel_two" and given[0] == 1, "a clue was not kept")
	check(Story._captions._who.text == "TULLY", "the caption does not say who speaks")
	await wait(0.6)
	check(level.hud._again.modulate.a < 0.1, "the button for hearing it again is shown while he is still speaking")
	Story.hush()
	await wait(0.6)
	check(level.hud._again.modulate.a > 0.9, "the button for hearing it again is not shown")
	say(&"d1_valves_two")
	say(&"d1_tunnel_two")
	check(Game.clues.size() == 2 and Clues.last() == "d1_tunnel_two", "a clue heard twice is there twice, or is not the newest")
	say(&"pz_boiler_hint_1")
	say(&"pz_boiler_hint_2")
	say(&"pz_any_offer")
	var all := Clues.by_place()
	check(all.map(func(e: Dictionary) -> String: return e.title) == ["The steam pipes", "Service tunnel", "Valve room"], "the clues are not by place, the newest first: %s" % [all])
	check(all[0].text.find("The door wants four") < all[0].text.find("Turn the pipes") and "The shutters need power." in all[1].text, "the clues are not in his words, the newest first")
	Story.clue_given.disconnect(count)
	Story.hush()
	# On the screen
	await tap(key(KEY_J))
	await wait(0.1)
	var leaf: JournalScreen = book()._leaf
	var shown := words(book())
	check("Service tunnel" in shown and "The shutters need power" not in shown, "looking up how to move shows a clue")
	for b: Button in leaf._list.find_children("*", "Button", true, false):
		b.grab_focus()
		check(leaf._title.text == b.text, "%s is marked and the page shows %s" % [b.text, leaf._title.text])
	leaf._show(all[1])
	check("The shutters need power. The Line carries it. So does water." in words(book()), "the clue cannot be read again")
	check("Listen" in leaf.footer, "the clue cannot be listened to")
	await tap(key(KEY_E))
	check(leaf.tab == JournalScreen.STORY and "Moving" not in words(book()), "the page does not turn to Story")
	check(book()._leaf == leaf, "turning to Story left the journal")
	await tap(key(KEY_Q))
	check(leaf.tab == JournalScreen.HINTS, "the page does not turn back to Hints")
	await tap(key(KEY_J))
	await wait(0.1)

func _again() -> void:
	var told := [0, 0]
	var line := func(_id: StringName) -> void: told[0] += 1
	var clue := func() -> void: told[1] += 1
	Story.line_started.connect(line)
	Story.clue_given.connect(clue)
	var before := Game.clues.duplicate(true)
	var subtitles := Settings.on(&"subtitles")
	Settings.put(&"subtitles", false)
	await tap(key(KEY_T))
	check(Story._speaking and Story._captions._text.text.begins_with("The door wants four"), "one press does not say the last clue again, voice and caption")
	check(told == [0, 0] and Game.clues == before, "saying it again counts as a new line")
	Settings.put(&"subtitles", subtitles)
	Story.hush()
	for layout in 2:
		Settings.put(&"pad_style", layout)
		Controls.pad_active = true
		check(HowTo.again().begins_with("Hold"), "the prompt does not say to hold the shared button")
		await send(pad(JOY_BUTTON_BACK), true)
		check(level.hud._open == null, "the map opens before it is known whether the button is held")
		await wait(0.5)
		check(Story._speaking and level.hud._open == null, "holding the button does not say the clue again")
		await send(pad(JOY_BUTTON_BACK), false)
		check(level.hud._open == null, "the map opens after the clue")
		Story.hush()
		await tap(pad(JOY_BUTTON_BACK))
		check(book() != null and not Story._speaking, "a tap does not open the map")
		await tap(pad(JOY_BUTTON_BACK))
		await wait(0.1)
		check(level.hud._open == null, "the map does not close on the button")
	Settings.put(&"pad_style", 0)
	# On a button of its own a press is enough.
	Settings.bind(&"replay", 1, ["b15"])
	check(HowTo.again().begins_with("{"), "the prompt says to hold a button of its own")
	await tap(pad(JOY_BUTTON_MISC1))
	check(Story._speaking, "a press of its own button does not say the clue again")
	Settings.reset_bindings()
	Story.hush()
	Controls.pad_active = false
	Story.line_started.disconnect(line)
	Story.clue_given.disconnect(clue)

func _kept() -> void:
	Game.checkpoint_id = ""
	Game.save()
	var before := Clues.so_far()
	say(&"d1_hub")
	Story.hush()
	Game.retry()
	await settle()
	check(Clues.so_far() == before + (["d1_hub"] as Array[String]), "going back to the checkpoint forgot a clue")
	Game.save()
	Game.clues = []
	Game.continue_game()
	await settle()
	check(Clues.last() == "d1_hub" and Clues.so_far().size() == 5, "Continue forgot the clues: %s" % [Game.clues])

## A save from before clues were kept has the flags of what was said.
func _older() -> void:
	var data := SaveFile.read()
	data.erase("clues")
	data.flags = {said_d1_tunnel_two = true, said_d1_airlock = true, said_d1_thump = true}
	SaveFile.write(data)
	Game.continue_game()
	await settle()
	check(Clues.so_far() == (["d1_airlock", "d1_tunnel_two"] as Array[String]), "an older save opens with %s" % [Game.clues])

## What was said further on stays away on a replay, until it is said again.
func _replayed() -> void:
	Clues.set_back(["d1_airlock"])
	check(Clues.so_far() == (["d1_airlock"] as Array[String]), "a replay shows later clues")
	Clues.hear("d1_tunnel_two")
	check(Clues.last() == "d1_tunnel_two" and Game.clues.size() == 2, "a clue given again on a replay stays away")

## Up for its time whatever is pressed, put by in a fight, and one at a time.
func _first_words() -> void:
	var hints: Hints = level.hud.hints
	hints._left = 0.0
	hints._say(&"hint_swing", HowTo.text("swing"), [&"fire"])
	check(hints._left >= 14.9, "a first instruction does not stay for 15 s")
	await tap(key(KEY_SHIFT))
	Input.action_press(&"fire")
	await wait(0.3)
	Input.action_release(&"fire")
	check(hints._left > 14.0, "the first press cut the instruction short")
	check(level.hud._kept.modulate.a > 0.5, "nothing says where it can be read again")
	# Once more, for somebody who has not done it yet
	hints._say(&"hint_swing", HowTo.text("swing"), [&"fire"])
	var foe := Node.new()
	add_child(foe)
	Game.enter_combat(foe)
	await wait(0.4)
	var left := hints._left
	check(hints.modulate.a < 0.05, "an instruction stays in the way of a fight")
	await wait(0.4)
	check(is_equal_approx(hints._left, left), "a fight uses the instruction up")
	level.player.health = 20.0
	Game.loadout.injectors = 1
	Game.flags.erase("hint_heal")
	await wait(0.4)
	check(hints.modulate.a > 0.5 and hints._source == HowTo.text("heal"), "nothing says how to heal in a fight")
	Game.leave_combat(foe)
	foe.free()
	hints._left = 0.0
	await wait(0.2)
	check(hints._source == HowTo.text("swing") and hints._left > 10.0, "the instruction does not come back after the fight")
	# Somebody more pressing waits for it to end, and goes before the next.
	var other := Sign.new()
	level.hud.teachers.push_front(other)
	check(not level.hud.may_teach(other), "one instruction takes the place of another")
	hints._left = 0.0
	other.next = true
	check(level.hud.may_teach(other) and not level.hud.may_teach(hints), "the more pressing one does not go first")
	level.hud.teachers.erase(other)
	other.free()

class Sign extends Control:
	var next := false
	func sign_up() -> Control:
		return null
	func waits() -> bool:
		return next
