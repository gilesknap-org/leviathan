extends Node
# The first listening post says when it is over: nothing after a plain echo or a part of the phrase, and after the whole of it words on
# the screen, with the button that shows it again, and a strip of paper that stays in the room, also after Continue.
# The second post and the ring of stones say it with the same words.
#   run.sh test post_told

var bad: Array[String] = []
var stage: PuzzleStage
var post: QuietPuzzle

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func open(flags := {}, state := {}, id := "post_1") -> void:
	Game.difficulty = Tuning.STANDARD
	Game.flags = {warden_truce = false, revealed = false}
	Game.flags.merge(flags, true)
	Game.checkpoint_id = ""
	Game.level_states = {puzzle_stage = state} if state else {}
	Game.level_id = &"puzzle_stage"
	Game.reached = ["x"]
	PuzzleStage.wanted = id
	stage = load("res://puzzles/test/stage.tscn").instantiate()
	add_child(stage)
	for i in 5:
		await get_tree().physics_frame
	post = stage.puzzle()
	stage.player.global_position = post.to_global(Vector3(0, 0.05, -2.0))
	stage.player.reset_physics_interpolation()
	await wait(0.4)

func close() -> void:
	for strip in get_tree().get_nodes_in_group(&"phrase_strip"):
		strip.queue_free()
	stage.queue_free()
	await wait(0.1)

## Strike these, and hear the wall out.
func play(notes: Array[StringName]) -> void:
	for n in notes:
		(post.instrument.keys[n] as KeyPiece).press()
		await wait(0.3)
	await wait(PhraseVoice.PAUSE + 0.6)
	await post._until_still()
	await wait(1.4)

## The words on the screen: [all of them, the buttons drawn beside them].
static func shown(tree: SceneTree) -> Array:
	var words := ""
	var buttons: Array[StringName] = []
	for strip: Node in tree.get_nodes_in_group(&"phrase_strip"):
		if strip.is_queued_for_deletion():
			continue
		words += " | strip"
		for n: Node in strip.find_children("*", "Control", true, false):
			if n is Label:
				words += " | " + n.text
			elif n is Glyph:
				buttons.append(n.action)
	return [words, buttons]

static func _use() -> String:
	return QuietPuzzle.words().shared.phrase_kept

## Seconds of the game's own time until the heading stands on the screen.
func _until_told() -> float:
	var seconds := 0.0
	while seconds < 10.0 and not "Phrase learned" in shown(get_tree())[0]:
		await get_tree().process_frame
		seconds += get_process_delta_time()
	return seconds

static func kept(p: QuietPuzzle) -> bool:
	var paper := p.find_child("Kept", true, false) as Node3D
	return paper != null and paper.is_visible_in_tree() and paper.get_children().filter(func(n: Node) -> bool:
		return n is MeshInstance3D and _faces(n, paper.global_basis.z)).size() == Phrases.notes(&"hello").size()

## Ink that is wound the other way is not drawn.
static func _faces(ink: MeshInstance3D, reader: Vector3) -> bool:
	var m := ink.material_override as BaseMaterial3D
	var v: PackedVector3Array = ink.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var front := ink.global_basis * (v[2] - v[0]).cross(v[1] - v[0])
	return m.cull_mode == BaseMaterial3D.CULL_DISABLED or front.dot(reader) > 0.0

## The heading, and the bare strips, stand under the objective and on the screen, whatever the size of the text.
func _clear_of_the_objective() -> void:
	var was := Settings.num(&"hud_size")
	var hud := stage.hud as Hud
	var screen := get_viewport().get_visible_rect()
	Game.objective = "Use the boiler below the main switch to thaw the shaft door"
	for size: float in [0.9, 1.25, 1.7]:
		Settings.put(&"hud_size", size)
		for way: String in ["the heading", "the heading over a strip with its word", "the strip"]:
			Game.flags[&"puzzle_cards"] = "word" in way
			if "heading" in way:
				PhraseStrip.show_learned(post, &"hello", true)
			else:
				PhraseStrip.show_known(post)
			hud._show_objective(8.0)
			await wait(1.0)
			var strip: Node = get_tree().get_nodes_in_group(&"phrase_strip").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
			var box := (strip.get_child(0) as Control).get_global_rect()
			var line := hud._objective.get_global_rect()
			var what := "%s at text size %s" % [way, size]
			print("      %s: %s, the objective %s, the screen %s" % [what, box, line, screen.size])
			check(hud._objective.modulate.a > 0.9 and not box.intersects(line), "%s lies over the objective: %s, %s" % [what, box, line])
			check(screen.grow(-20.0).encloses(box), "%s runs off the screen: %s" % [what, box])
			check(box.end.y < 540.0, "%s covers the crosshair: it ends at %.0f" % [what, box.end.y])
	Game.flags.erase(&"puzzle_cards")
	Settings.put(&"hud_size", was)
	Game.objective = ""

func run() -> Array[String]:
	Settings.volatile = true
	var old := SaveFile.path
	SaveFile.path = "user://test_post_told.json"
	SaveFile.erase()
	var notes := Phrases.notes(&"hello")
	await open()
	for part: Array in [["a plain echo", [&"G"]], ["a part of the phrase", notes.slice(0, 1)], ["all but the last note", notes.slice(0, 2)]]:
		await play(Array(part[1], TYPE_STRING_NAME, &"", null))
		check(not post.is_solved and shown(get_tree())[0] == "" and not kept(post), "%s looks like the end of it: %s" % [part[0], shown(get_tree())])
	var late := [INF]
	post.voice.note_sung.connect(func(_n: StringName, i: int) -> void:
		if i == notes.size() - 1:
			late[0] = await _until_told())
	await play(notes)
	check(late[0] < 1.0, "the words come %.1f s after the wall's last note, and until then nothing says that it is over" % late[0])
	check(post.is_solved and Phrases.knows(&"hello"), "the whole phrase does not solve it")
	var said := shown(get_tree())
	check("Phrase learned" in said[0], "nothing on the screen says that the phrase is learned: '%s'" % said[0])
	check(_use() in said[0], "nothing on the screen says what a phrase is good for")
	check(&"sense" in said[1], "nothing on the screen says how to see it again")
	check(kept(post), "nothing in the room shows that it is over")
	await _clear_of_the_objective()
	PhraseStrip.show_learned(post, &"hello", true)
	await wait(8.0)
	check("Phrase learned" in shown(get_tree())[0], "the words are gone before one has read them")
	await play([&"G"] as Array[StringName])
	check(kept(post), "playing on takes away what shows that it is over")
	# As a save has it, and back
	var state: Dictionary = JSON.parse_string(JSON.stringify(stage.save_state()))
	var flags := Game.flags.duplicate()
	await close()
	await open(flags, state)
	check(post.is_solved and kept(post), "after Continue nothing in the room shows that it is over")
	check(shown(get_tree())[0] == "", "after Continue it is announced again")
	Input.action_press(&"sense")
	await wait(0.2)
	Input.action_release(&"sense")
	await wait(0.3)
	check("strip" in shown(get_tree())[0], "after Continue the button does not show the phrase")
	await close()
	for id: String in ["post_2", "ring"]:
		await open({}, {}, id)
		post._finish(false)
		var until := Time.get_ticks_msec() + 20000
		while shown(get_tree())[0] == "" and Time.get_ticks_msec() < until:
			await wait(0.2)
		said = shown(get_tree())
		check("Phrase learned" in said[0] and _use() in said[0] and &"sense" in said[1], "%s does not say that a phrase is learned, what it is good for and how to see it again: %s" % [id, said])
		await close()
	Game.reached = []
	Game.level_states = {}
	Game.flags = {warden_truce = false, revealed = false}
	SaveFile.erase()
	SaveFile.path = old
	return bad
