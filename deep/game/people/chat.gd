class_name Chat extends Node
# One conversation at a time, started by the player and never in the way: walk off and it ends,
# press again and it moves on. Words and voices go through Story.

signal ended
## Heard to the end, not walked away from. Comes before `ended`.
signal finished

const FIRST_WAIT := 0.12

static var current: Chat

## Metres the two may be apart before it lapses.
var reach := 6.5
var partner: Survivor
var player: Player
var speaker: Survivor
## 0 to 1, how loud the voice is now.
var loudness := 0.0
## Asked with a line that is about to be said: true while somebody is not where they say it.
var not_yet := Callable()

var _lines: Array = []
var _index := -1
var _left := 0.0
var _speaking := false
var _clock := 0.0
var _voiced := false
var _turn := 0

static func busy() -> bool:
	return is_instance_valid(current)

static func start(with: Survivor, to: Player, lines: Array) -> Chat:
	if busy() or lines.is_empty() or Story.in_cutscene:
		return null
	var chat := Chat.new()
	chat.partner = with
	chat.player = to
	chat._lines = lines
	current = chat
	with.get_tree().root.add_child(chat)
	chat._step()
	return chat

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Story.cutscene_started.connect(_on_cutscene)

func _exit_tree() -> void:
	if current == self:
		current = null

func _on_cutscene(_id: StringName) -> void:
	_finish(false)

## Cut the present line short and go to the next.
func next() -> void:
	if _speaking and _clock > 0.25:
		_hush()
		_left = 0.0

func stop() -> void:
	_finish(true)

func _process(delta: float) -> void:
	_clock += delta
	_left -= delta
	loudness = _loudness(delta)
	if not is_instance_valid(partner) or not is_instance_valid(player) or not player.alive:
		_finish(true)
	elif player.global_position.distance_to(partner.global_position) > reach:
		_finish(true)
	elif _left <= 0.0:
		if not (not_yet and not _speaking and _index >= 0 and not_yet.call(_lines[_index])):
			_step()

## The line being said, or the next one.
func line_now() -> StringName:
	return StringName(_lines[_index].get("id", "")) if _index >= 0 and _index < _lines.size() else &""

func speaking() -> bool:
	return _speaking

func _step() -> void:
	if _speaking or _index < 0:
		_speaking = false
		speaker = null
		_index += 1
		if _index >= _lines.size():
			finished.emit()
			_finish(false)
			return
		_left = FIRST_WAIT if _index == 0 else float(_lines[_index].get("wait", 0.4))
		return
	var line: Dictionary = _lines[_index]
	var id := StringName(line.get("id", ""))
	_speaking = true
	_clock = 0.0
	_left = Story.voice_length(id, line.get("text", "")) + 0.1
	_voiced = ResourceLoader.exists("res://audio/voice/%s.ogg" % id)
	speaker = People.find(get_tree(), StringName(line.get("who", "")))
	Story.say_line(line)
	_turn = Story.turn()

func _finish(cut: bool) -> void:
	if is_queued_for_deletion():
		return
	if cut and _speaking:
		_hush()
	speaker = null
	current = null
	queue_free()
	ended.emit()

## Not when a recording that somebody has started meanwhile is heard instead.
func _hush() -> void:
	if Story.turn() == _turn:
		Story.hush()

func _loudness(delta: float) -> float:
	return follow(loudness, level(_voiced, _clock, _left) if _speaking else 0.0, delta)

## How far a mouth should be open now: from the recording, or, without one, at about the pace of syllables.
static func level(voiced: bool, clock: float, left: float) -> float:
	if voiced:
		var bus := AudioServer.get_bus_index(&"Voice")
		var peak := maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0))
		return clampf(inverse_lerp(-34.0, -9.0, peak), 0.0, 1.0)
	if left < 0.35:
		return 0.0
	return clampf(0.45 + 0.5 * sin(clock * 23.0) * sin(clock * 5.3 + 1.0) + 0.15 * sin(clock * 41.0), 0.0, 1.0)

static func follow(now: float, want: float, delta: float) -> float:
	return lerpf(now, want, 1.0 - exp(-(30.0 if want > now else 16.0) * delta))
