class_name PhraseVoice extends Node3D
# Plays phrases, listens for them and answers them.
#   voice.play(&"hello")                 sings it now; await voice.finished for the end
#   voice.play_on_beat(&"hello")         waits for its place after the next thump
#   voice.listen([&"hello", &"please"])  then voice.hear(note) for every note the player makes
#   voice.heard.connect(func(word): voice.answer(word))
#   voice.chorus()                       all five woven together, five thumps long
# Notes are single recordings, so anything may be sung in any voice: brass, wall, stone, garden, her.

signal note_sung(note: StringName, index: int)
signal finished
## A whole phrase was made by the player.
signal heard(word: StringName)
## The player stopped, and what they made was no phrase. The run is what they made.
signal lost_thread(run: Array[StringName])

## Silence after the last note before a run is judged. They may not have finished.
const PAUSE := 1.1

@export var voice := &"wall"
@export var volume_db := 0.0
## 1 is as recorded, 0.75 s a note.
@export var pace := 1.0

## Set this longer where the notes stand far apart and there is walking to do between them.
var patience := PAUSE
## A note this voice does not have: it keeps the time for it and is silent.
var without := &""
var singing := false
var run: Array[StringName] = []
## The run judged last. The right next note carries it on, however long that takes to find: slow hands are not wrong ones.
var judged: Array[StringName] = []

var _listening: Array[StringName] = []
var _quiet := 0.0
var _token := 0

func _process(delta: float) -> void:
	if run.is_empty() or singing:
		return
	_quiet += delta
	if _quiet >= patience:
		judge()

# ---- singing -----------------------------------------------------------

func note(id: StringName, octave := 0, soft := 0.0) -> void:
	PuzzleSound.note(voice, id, global_position, volume_db - soft, octave)

func play(word: StringName, octave := 0) -> void:
	await play_notes(Phrases.notes(word), Phrases.lengths(word), octave)

## Any run of notes. Lengths are in beats; missing ones are one beat.
func play_notes(list: Array[StringName], lengths: Array[float] = [], octave := 0) -> void:
	_token += 1
	var mine := _token
	singing = true
	for i in list.size():
		if list[i] != without:
			note(list[i], octave)
			note_sung.emit(list[i], i)
		var beats := lengths[i] if i < lengths.size() else 1.0
		await get_tree().create_timer(beats * Phrases.beat() / pace, false).timeout
		if mine != _token:
			return
	singing = false
	finished.emit()

## Waits for the phrase's own place in the nine seconds, at its written pace.
func play_on_beat(word: StringName, octave := 0) -> void:
	await get_tree().create_timer(until_beat(Phrases.offset(word)), false).timeout
	var usual := pace
	pace = 1.0
	await play(word, octave)
	pace = usual

## Seconds until this many beats after a thump.
static func until_beat(beats: float) -> float:
	var world := WorldFx.current
	var since := world.since if world and world.beating else 0.0
	return fposmod(beats * Phrases.beat() - since, 9.0)

func stop() -> void:
	_token += 1
	singing = false

## The five phrases as they fit together. Starts on the next thump, or at once in silence.
func chorus() -> void:
	_token += 1
	var mine := _token
	var events: Array = []
	for row: Array in Phrases.data().chorus:
		var at := float(row[1])
		var word := StringName(row[0])
		var list := Phrases.notes(word)
		var lengths := Phrases.lengths(word)
		for i in list.size():
			events.append([at, list[i], int(row[2]), i])
			at += lengths[i]
	events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	singing = true
	await get_tree().create_timer(until_beat(0.0), false).timeout
	var now := 0.0
	for e: Array in events:
		if e[0] > now:
			await get_tree().create_timer((e[0] - now) * Phrases.beat(), false).timeout
			now = e[0]
		if mine != _token:
			return
		note(e[1], e[2], 4.0 if e[2] else 0.0)
		note_sung.emit(e[1], e[3])
	singing = false
	finished.emit()

# ---- listening ---------------------------------------------------------

func listen(words: Array[StringName] = Phrases.WORDS) -> void:
	_listening = words
	run.clear()
	judged.clear()

func deaf() -> void:
	_listening = []
	run.clear()
	judged.clear()

## Tell the voice of a note the player made. Interrupts its own singing: people come first.
func hear(id: StringName) -> void:
	if _listening.is_empty():
		return
	if singing:
		stop()
	if run.is_empty():
		run = _before(id)
	run.append(id)
	if run.size() > 12:
		run.pop_front()
	_quiet = 0.0

## The beginning of a phrase that was judged already, if this is the note that comes next in it.
func _before(id: StringName) -> Array[StringName]:
	for word in _listening:
		var want := Phrases.notes(word)
		var had := Phrases.progress(judged, word)
		if had > 0 and had < want.size() and want[had] == id:
			return want.slice(0, had)
	return []

## Decide what the run was. Called after a pause, or at once if you know they have finished.
func judge() -> void:
	var made := run.duplicate()
	run.clear()
	judged = made
	_quiet = 0.0
	var word := Phrases.recognise(made, _listening)
	if word:
		heard.emit(word)
	else:
		lost_thread.emit(made)

## Say it back, a little lower and softer, the way she does.
func answer(word: StringName) -> void:
	await get_tree().create_timer(0.5, false).timeout
	if run.is_empty():
		await play(word)
