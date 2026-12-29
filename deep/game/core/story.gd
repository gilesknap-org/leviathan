extends Node
# Speech. `direct` is the rare in-play line, `cutscene` everything else, `recording` found audio.
# The words are in res://core/script.json; voices in res://audio/voice/<id>.ogg.

signal line_started(id: StringName)
## Broken off in the middle: whoever listened has walked away, or a fight began.
signal line_cut
## Tully has just given a clue, which can be heard again from now on.
signal clue_given
signal cutscene_started(id: StringName)
signal cutscene_finished(id: StringName)

## Silence while the player takes in a new place.
const QUIET := 25.0
## A direct line that has waited this long is no longer worth saying.
const STALE := 45.0
const AFTER_COMBAT := 4.0
## A clue stays to be read for this long after the voice.
const LINGER := 2.5

var script_data := {}
var in_cutscene := false
var _zone_clock := QUIET
var _pending := &""
var _pending_age := 0.0
var _pending_soon := false
var _speaking := false
var _recording := &""
var _token := 0
var _voice := AudioStreamPlayer.new()
var _captions: Captions
var _player: CutscenePlayer
var _places := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_voice.bus = &"Voice"
	add_child(_voice)
	_captions = Captions.new()
	add_child(_captions)
	_player = CutscenePlayer.new()
	add_child(_player)
	var file := FileAccess.get_file_as_string("res://core/script.json")
	var data: Variant = JSON.parse_string(file) if file else null
	if data is Dictionary:
		script_data = data
	else:
		push_warning("core/script.json is missing or invalid")

func _process(delta: float) -> void:
	_zone_clock += delta
	if not _pending:
		return
	_pending_age += delta
	if _pending_age > STALE:
		_pending = &""
	elif can_direct():
		var id := _pending
		_pending = &""
		Game.set_flag("said_" + id)
		_say(id, line("direct", id))

## Whether an in-play line may be spoken now.
func can_direct() -> bool:
	return (_zone_clock >= QUIET or _pending_soon and _pending) and not _speaking and not in_cutscene and not _recording \
		and not Game.in_combat() and Game.calm_for() >= AFTER_COMBAT

func line(section: String, id: StringName) -> Dictionary:
	return script_data.get(section, {}).get(String(id), {})

## A line by its name alone, wherever it stands: in play, a scene or a chat.
func find_line(id: StringName) -> Dictionary:
	if _places.is_empty():
		_places = QuietPuzzle.hint_lines()
		for scene: Array in script_data.get("cutscenes", {}).values():
			for entry: Dictionary in scene:
				_places[StringName(entry.get("id", ""))] = entry
		for who: Dictionary in script_data.get("chatter", {}).values():
			for stage: Array in who.values():
				for talk: Array in stage:
					for entry: Dictionary in talk:
						_places[StringName(entry.get("id", ""))] = entry
	var found := line("direct", id)
	return found if found else _places.get(id, {})

func who_name(who: String) -> String:
	return script_data.get("names", {}).get(who, who.to_upper())

# ---- in play -----------------------------------------------------------

## Ask for one in-play line. It is said once per game, after the quiet window and out of
## combat, or not at all. A newer request replaces one still waiting.
## `soon`: advice that is no use later. It waits for a voice, a scene or a fight, but not for the quiet after a door.
func direct(id: StringName, soon := false) -> void:
	if Coop.guest or Game.level is Level and Game.level.peace:
		return
	if line("direct", id).is_empty():
		push_warning("No direct line '%s'" % id)
		return
	if Game.flag("said_" + id) or id == _pending:
		return
	_pending = id
	_pending_soon = soon
	_pending_age = 0.0

func cancel(id: StringName) -> void:
	if _pending == id:
		_pending = &""

## Somebody is in the middle of a line, or a recording runs.
func speaking() -> bool:
	return _speaking or _recording != &""

## The number of the line now spoken: whoever began one can tell by it whether it is still theirs that is heard.
func turn() -> int:
	return _token

func pending() -> StringName:
	return _pending

## Zones call this; it opens a new quiet window.
func enter_zone() -> void:
	_zone_clock = 0.0

## Play a found recording: voice and captions, no letterbox. Stops an earlier one.
func recording(id: StringName) -> void:
	if Coop.guest and not Coop.telling:
		return
	stop_recording()
	var entry := line("recordings", id)
	if entry.is_empty():
		return
	_recording = id
	Music.duck(true)
	await _say(id, entry)
	if _recording == id:
		_recording = &""
		Music.duck(false)

func stop_recording() -> void:
	if _recording:
		_recording = &""
		_token += 1
		_speaking = false
		_voice.stop()
		_captions.clear()
		Music.duck(false)

func playing_recording() -> StringName:
	return _recording

# ---- cutscenes ---------------------------------------------------------

## The scene that has just been asked for is over at once.
var passing := false

## Play a cutscene to its end: `await Story.cutscene(&"cs_power")`. With `seen` it is over at once, as if skipped.
func cutscene(id: StringName, seen := false) -> void:
	# Only the host's word begins one there, not what a level's script makes of a flag that has come from the host
	if Coop.guest and not Coop.tale.showing:
		await Coop.tale.scene(id)
		return
	if in_cutscene:
		push_warning("Cutscene '%s' asked for during another" % id)
		return
	stop_recording()
	_pending = &""
	in_cutscene = true
	passing = seen
	cutscene_started.emit(id)
	Music.duck(true)
	await _player.play(id, script_data.get("cutscenes", {}).get(String(id), []), seen)
	Music.duck(false)
	in_cutscene = false
	_captions.clear()
	# The scene just spoke; let the player breathe.
	_zone_clock = minf(_zone_clock, QUIET - 8.0)
	cutscene_finished.emit(id)

## A scene is running, and just now there is nothing to be seen.
func in_black() -> bool:
	return in_cutscene and _player.is_black()

## End the running cutscene as if it had been skipped.
func end_cutscene() -> void:
	_player.abort()

## See CutscenePlayer.prepare.
func prepare(level: Level) -> void:
	_player.prepare(level)

## The scripts of the cutscenes this level can show.
func cutscene_scripts() -> Array[GDScript]:
	return _player.scripts()

## Say one line and wait for it to finish.
func say_line(entry: Dictionary) -> void:
	await _say(StringName(entry.get("id", "")), entry)

## Tully's last clue once more, for this player alone. It is no new line to anybody: nothing is told to the partner's machine,
## and nothing moves on. Not over somebody who is speaking.
func say_again() -> void:
	var id := StringName(Clues.last())
	if id and not _speaking and not in_cutscene and not _recording:
		_say(id, find_line(id), true)

## Cut speech short, on skipping or leaving a level.
func stop() -> void:
	_token += 1
	_speaking = false
	if _recording:
		_recording = &""
		Music.duck(false)
	_pending = &""
	_voice.stop()
	_captions.clear()
	_player.abort()

func hush() -> void:
	if _speaking:
		line_cut.emit()
	_token += 1
	_speaking = false
	_voice.stop()
	_captions.clear()

func voice_length(id: StringName, text: String) -> float:
	var stream := _stream(id)
	return stream.get_length() if stream else 1.1 + text.length() * 0.055

## How far the voice is into its line, in seconds; -1 when it is silent.
func voice_at() -> float:
	return _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() if _voice.playing else -1.0

func _stream(id: StringName) -> AudioStream:
	var path := "res://audio/voice/%s.ogg" % id
	return load(path) if id and ResourceLoader.exists(path) else null

func _say(id: StringName, entry: Dictionary, again := false) -> void:
	_token += 1
	var mine := _token
	_speaking = true
	var text: String = entry.get("text", "")
	var stream := _stream(id)
	var length := voice_length(id, text)
	_captions.show_line(entry.get("label", who_name(entry.get("who", ""))), text, length, entry.get("who", ""),
		again or stream == null and entry.get("asked", false))
	if stream:
		_voice.stream = stream
		_voice.play()
	var clue := again
	if not again:
		clue = Clues.hear(id)
		line_started.emit(id)
		if clue:
			clue_given.emit()
	await get_tree().create_timer(length + 0.15, false, false, false).timeout
	if mine != _token:
		return
	_speaking = false
	if clue:
		await get_tree().create_timer(LINGER, false, false, false).timeout
	if mine == _token:
		_captions.clear()
