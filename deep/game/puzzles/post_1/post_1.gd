class_name Post1Puzzle extends QuietPuzzle
# The first listening post. A brass horn is pointed at a bare wall. Play a note, wait, and the wall gives it back.
# If it was the right first note, it gives back one more than it was given. Give it that, and it gives one more again.
# When there is nothing left to add, the player has learned a phrase, and has been taught it by a wall.

const WORD := &"hello"
## Beats after the wall's last note until it is over. The note rings on for two more, and in that silence they would wonder.
const OVER := 0.65

var board: EchoBoard
var voice: PhraseVoice
var instrument: VanceInstrument
## The phrase on a strip of paper, pegged under the slate once it is learned. It stays, whatever is played afterwards.
var kept: Node3D
var _made: Array[StringName] = []
## The longest beginning of the phrase the wall has had from the player.
var reached := 0
var _column := 0
var _waiting := false
## Which answer this is: one that was broken off does not end the next.
var _turn := 0

func _build() -> void:
	play_on = true
	var m := Mold.new()
	Shell.station(m, size, {lower = "paint_teal", upper = "paint_cream", trim = "wood_dark", floor = "wood", boards = true, surface = &"wood", dado = 1.1, rib = 0.0, beams = true, open = ["back"]})
	_back(m)
	m.build(self, "Shell")
	_horn()
	board = EchoBoard.new()
	board.width = 1.75
	board.height = 1.05
	board.columns = 5
	board.position = Vector3(0, 2.38, -5.05)
	board.rotation_degrees.x = 7
	add_child(board)
	var cords := Mold.new()
	for s: float in [-0.8, 0.8]:
		cords.tube("rope", [Vector3(s, 2.92, -5.0), Vector3(s, 4.0, -5.0)], 0.006, 6, false)
	cords.build(self, "Cords")
	_strip()
	instrument = VanceInstrument.new()
	instrument.name = "Instrument"
	instrument.position = Vector3(0, 0, -3.35)
	add_child(instrument)
	instrument.setup(self)
	instrument.played.connect(_played)
	voice = PhraseVoice.new()
	voice.voice = &"wall"
	voice.volume_db = 3.0
	voice.position = Vector3(0, 1.7, -5.95)
	add_child(voice)
	voice.listen([WORD] as Array[StringName])
	voice.note_sung.connect(_sung)
	voice.heard.connect(func(_w: StringName) -> void: _judge(Phrases.notes(WORD)))
	voice.lost_thread.connect(_judge)
	_furnish()

# ---- the wall ----------------------------------------------------------

func _played(note: StringName) -> void:
	var fresh := voice.singing or _made.is_empty()
	voice.hear(note)
	if fresh:
		# What it carries on, if it does, stands before it.
		board.wipe()
		_made = voice.run.slice(0, -1)
		for i in _made.size():
			board.mark(_made[i], i, false)
	board.mark(note, _made.size() % board.columns, false)
	_made.append(note)

## How much of the phrase this is the beginning of. Whoever began rightly, and then once more in the same breath, is as far as
## the second time took them: round, round, triangle is two.
static func beginning(run: Array[StringName]) -> int:
	var want := Phrases.notes(WORD)
	var n := 0
	while n < run.size() and n < want.size() and run[n] == want[n]:
		n += 1
	return maxi(n, Phrases.progress(run, WORD)) if n else 0

## What the wall gives back: what it was given, and one more. A wrong beginning is only an echo.
static func reply(run: Array[StringName]) -> Array[StringName]:
	var want := Phrases.notes(WORD)
	var n := beginning(run)
	if n == 0:
		return run.duplicate()
	return want.slice(0, mini(n + 1, want.size()))

func _judge(run: Array[StringName]) -> void:
	_made.clear()
	var n := beginning(run)
	if n > reached:
		reached = n
		changed.emit()
	_waiting = true
	_turn += 1
	var mine := _turn
	await get_tree().create_timer(0.35 if n else 0.15, false).timeout
	if not _made.is_empty():
		# They went on playing: listen first.
		_waiting = false
		check()
		return
	_column = 0
	voice.volume_db = 3.0 if n else -9.0
	var lengths: Array[float] = []
	if n:
		lengths = Phrases.lengths(WORD)
		if n == lengths.size():
			lengths[-1] = OVER
	await voice.play_notes(reply(run), lengths)
	if mine != _turn:
		return
	voice.volume_db = 3.0
	_waiting = false
	check()

func _sung(note: StringName, index: int) -> void:
	board.mark(note, index % board.columns, true)

func _is_right() -> bool:
	return reached >= Phrases.notes(WORD).size()

func check() -> void:
	if not _waiting:
		super()

func next_move() -> Array:
	var want := Phrases.notes(WORD)
	if voice.singing or _waiting or _made.size() >= want.size() or beginning(_made) < _made.size():
		return []
	return [instrument.keys[want[_made.size()]], 0]

func _until_still() -> void:
	while is_inside_tree() and (voice.singing or _waiting):
		await get_tree().process_frame

func _celebrate(now: bool) -> void:
	reached = Phrases.notes(WORD).size()
	kept.visible = true
	if now:
		Phrases.learn(WORD)
		board.write(Phrases.notes(WORD))
		return
	# No echo does any of this.
	Sfx.play(&"objective")
	if _made.is_empty():
		board.write(Phrases.notes(WORD))
	PuzzleSound.play(&"paper", kept.global_position)
	create_tween().tween_property(kept, "scale", Vector3.ONE, 0.45).from(Vector3(1.0, 0.02, 1.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PhraseStrip.show_learned(self, WORD, true)
	await get_tree().create_timer(0.45, false).timeout
	PuzzleSound.play(&"peg", kept.global_position)

func _hint_branch() -> String:
	return "_b" if reached > 0 else ""

func _more() -> Dictionary:
	return {reached = reached}

func _more_back(data: Dictionary) -> void:
	reached = int(data.get("reached", 0))
	if data and voice and (voice.run or voice.judged):
		# The host's news while this wall is being played to: it has heard the same notes, and goes on with them.
		return
	_made.clear()
	if voice:
		voice.run.clear()
		voice.judged = Phrases.notes(WORD).slice(0, reached)
	if board:
		board.wipe()
		if reached and not is_solved:
			var list := reply(Phrases.notes(WORD).slice(0, reached))
			for i in list.size():
				board.mark(list[i], i, true)

# ---- the room ----------------------------------------------------------

## Like the strips on the screen: ink on paper, a shape for each note at its height.
func _strip() -> void:
	const WIDE := 0.8
	const TALL := 0.34
	kept = Node3D.new()
	kept.name = "Kept"
	kept.position = Vector3(-0.44, -board.height * 0.5 - 0.05, 0.035)
	kept.visible = false
	board.add_child(kept)
	var m := Mold.new()
	m.grime = 0.0
	m.block("paper", Vector3(WIDE, TALL, 0.004), Vector3(0, -TALL * 0.5, 0), 0.0)
	for s: float in [-0.32, 0.32]:
		m.block("wood", Vector3(0.022, 0.08, 0.02), Vector3(s, 0.0, 0.006), 0.004)
	m.build(kept, "Paper", {"paper": Build.paint("d6cbac", 0.0, 0.95)})
	var ink: StandardMaterial3D = Build.paint("2a2430", 0.0, 0.9).duplicate()
	# The shapes are wound to be seen from behind.
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var notes := Phrases.notes(WORD)
	for i in notes.size():
		var shape := MeshInstance3D.new()
		shape.mesh = NoteShape.mesh(notes[i], 0.13)
		shape.material_override = ink
		shape.position = Vector3((i - (notes.size() - 1) * 0.5) * 0.23, lerpf(0.09 - TALL, -0.09, Phrases.height(notes[i])), 0.004)
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kept.add_child(shape)

## The back wall was panelled once. She had the panels taken off.
func _back(m: Mold) -> void:
	var w := size.x
	var h := size.y
	Shell.rock_face(m, "old_stone", Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, -6.02)), Vector2(w + 0.2, h + 0.1), 0.3, 4)
	# What is left of the panelling: a torn edge at each side, studs, and a sill.
	for s: float in [-1.0, 1.0]:
		m.grime = 0.4
		m.block("paint_teal", Vector3(0.5, 1.1, 0.03), Vector3(s * 2.76, 0.55, -5.985), 0.004)
		m.block("paint_cream", Vector3(0.36, 1.9, 0.03), Vector3(s * 2.83, 2.05, -5.985), 0.004)
		m.block("wood_dark", Vector3(0.09, h, 0.09), Vector3(s * 2.46, h * 0.5, -5.97), 0.01)
	m.grime = 0.3
	m.block("wood_dark", Vector3(5.0, 0.09, 0.09), Vector3(0, h - 0.05, -5.97), 0.01)
	m.block("wood_dark", Vector3(5.0, 0.07, 0.1), Vector3(0, 0.035, -5.96), 0.01)
	# The panels themselves, stacked by the door.
	for i in 4:
		m.block("paint_teal" if i % 2 else "paint_cream", Vector3(0.03, 1.55, 0.95), Mold.turned(Vector3(2.62 + i * 0.045, 0.77, -0.78 - i * 0.03), 0, 0, -9 + i), 0.004)

## Her horn: it takes the note to the wall, and the wall's back to the slate.
func _horn() -> void:
	var m := Mold.new()
	m.grime = 0.05
	var mouth := Vector3(0, 1.12, -5.42)
	var bell := []
	for i in 15:
		var t := i / 14.0
		bell.append(Vector2(0.03 + 0.31 * pow(t, 3.2), t * 0.95))
	bell.append(Vector2(0.352, 0.945))
	for i in range(14, -1, -1):
		var t := i / 14.0
		bell.append(Vector2(0.024 + 0.305 * pow(t, 3.2), t * 0.95))
	m.lathe("brass", bell, Mold.along(mouth + Vector3(0, 0, 0.95), Vector3.FORWARD), 36, 60.0)
	m.hoop("brass", 0.345, 0.012, Mold.along(mouth, Vector3.FORWARD), 36, 8)
	# The throat: round once, then up to the slate.
	var loop: Array = [mouth + Vector3(0, 0, 0.94)]
	for i in 15:
		var a := i / 14.0 * TAU
		loop.append(mouth + Vector3(0.02 * i / 14.0 * 3.0, -0.17 + cos(a) * 0.17, 1.02 + sin(a) * 0.17))
	loop.append_array([mouth + Vector3(0.1, 0.02, 1.02), mouth + Vector3(0.22, 0.2, 0.9), mouth + Vector3(0.28, 0.6, 0.62), mouth + Vector3(0.28, 0.76, 0.44)])
	m.tube("brass", loop, 0.026, 12, true, 4)
	# Stand
	m.tube("steel_dark", [Vector3(0, 0.62, -4.62), Vector3(0, 1.08, -4.9)], 0.018, 10)
	m.lathe("brass", [Vector2(0.05, 0), Vector2(0.07, 0.01), Vector2(0.07, 0.03), Vector2(0.03, 0.05)], Vector3(0, 0.6, -4.62), 16)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		m.tube("wood", [Vector3(0, 0.64, -4.62), Vector3(cos(a) * 0.42, 0.0, -4.62 + sin(a) * 0.42)], [0.022, 0.015], 8)
	m.solid_box(Vector3(0.7, 1.5, 1.1), Vector3(0, 0.75, -4.95), &"metal")
	m.build(self, "Horn")

func _furnish() -> void:
	# Her table, on the left, with the lamp on it.
	Shell.prop(self, "vance_desk", Vector3(-2.62, 0, -3.5), 90.0, true)
	Shell.prop(self, "chair", Vector3(-1.75, 0, -3.35), -75.0, true)
	Shell.prop(self, "vance_rug", Vector3(0, 0.0, -2.5), 0.0, false, 1.25)
	Shell.prop(self, "mug", Vector3(-2.5, 0.757, -3.1), 200.0)
	Shell.prop(self, "sketchbook", Vector3(-2.52, 0.757, -3.62), 82.0)
	Shell.prop(self, "plant_pots", Vector3(2.5, 0, -4.9), -20.0)
	Shell.prop(self, "shelf", Vector3(2.68, 0, -3.3), -90.0, true)
	Shell.prop(self, "boots", Vector3(-2.7, 0, -0.5), 100.0)
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(-2.38, 0.757, -3.98)
	lamp.energy = 2.2
	add_child(lamp)
	var hook := PuzzleLamp.new()
	hook.name = "HangingLamp"
	hook.hangs = true
	hook.position = Vector3(1.75, 3.0, -4.6)
	hook.energy = 1.8
	hook.reach = 6.0
	hook.shadow = false
	add_child(hook)
	var arm := Mold.new()
	arm.tube("rope", [Vector3(1.75, 3.0, -4.6), Vector3(1.75, 4.0, -4.6)], 0.006, 6, false)
	# Papers on the left wall, over the table, where one turns to read them.
	var wall := Basis(Vector3.UP, PI * 0.5)
	arm.card("@post_note", Vector2(0.62, 0.8), Transform3D(wall * Basis(Vector3.BACK, 0.03), Vector3(-2.985, 1.72, -3.2)))
	arm.card("@post_shapes", Vector2(0.8, 0.52), Transform3D(wall * Basis(Vector3.BACK, -0.02), Vector3(-2.985, 1.75, -4.1)))
	for p: Vector3 in [Vector3(-2.98, 2.09, -3.2), Vector3(-2.98, 1.98, -4.1)]:
		arm.ball("brass", 0.012, p, 8)
	arm.build(self, "Papers")
	# A little of the wall's own warmth on the rock.
	Shell.light(self, Vector3(0, 0.75, -5.2), Color("ffb070"), 1.0, 3.4)
	Shell.light(self, Vector3(0, 3.3, -2.4), Color("ffd9a8"), 1.2, 6.0)
	# From over the player's shoulder on to the brass.
	Shell.light(self, Vector3(0.5, 2.5, -1.3), Color("ffdcb0"), 1.5, 3.6)

func views() -> Array:
	return [
		["front", Vector3(0, 0, -1.9), 0.0, -4.0, ""],
		["play", Vector3(0.1, 0, -2.55), 0.0, -6.0, "first", 2.6],
		["desk", Vector3(-1.2, 0, -3.0), 78.0, -12.0, ""],
		["horn", Vector3(1.9, 0, -3.6), 48.0, -14.0, ""],
		["out", Vector3(0.4, 0, -5.0), 176.0, -6.0, ""],
		["done", Vector3(0, 0, -2.2), 0.0, 2.0, "solve", 1.2],
	]

func first() -> void:
	(instrument.keys[&"D"] as KeyPiece).press()

## For the tests: a long time of playing anything at all, and then it is still there to be found.
func fuzz(rng: RandomNumberGenerator, presses: int) -> Array[String]:
	var bad: Array[String] = []
	for i in mini(presses, 260):
		if is_solved:
			break
		(instrument.keys.values()[rng.randi() % instrument.keys.size()] as KeyPiece).press()
		await get_tree().create_timer(rng.randf_range(0.05, 2.4) if rng.randf() < 0.3 else 0.2).timeout
	for i in 40:
		await _until_still()
		if is_solved:
			break
		var move := next_move()
		if move:
			(move[0] as KeyPiece).press()
			await get_tree().create_timer(0.3).timeout
		else:
			await get_tree().create_timer(0.5).timeout
	if not is_solved:
		bad.append("lost after random playing")
	return bad
