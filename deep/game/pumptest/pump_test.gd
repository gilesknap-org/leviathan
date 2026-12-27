extends Node
# The pump hall test only (branch test/pump, never merged): puts the player at the hall's checkpoint as if they had played there,
# and writes one line about each fight and each death beside the save. Nothing is sent anywhere.

const START := "res://pumptest/start.json"
const NOTES := "user://pump test.txt"

var _fight: EncounterZone
var _seconds := 0.0

func _ready() -> void:
	Game.level_started.connect(_on_level)

func _process(delta: float) -> void:
	if is_instance_valid(_fight) and _fight.running:
		_seconds += delta

func begin(difficulty: int) -> bool:
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(START))
	save.difficulty = difficulty
	if not SaveFile.write(save):
		return false
	Game.continue_game()
	return true

func _on_level(level: Level) -> void:
	_fight = level.find_child("PumpFight", true, false) as EncounterZone
	_seconds = 0.0
	if _fight:
		_fight.completed.connect(_note.bind(level, "won"))
	level.player.died.connect(_note.bind(level, "died").unbind(1))

func _note(level: Level, what: String) -> void:
	var pack := Game.loadout
	var where := "in %s" % level.title
	if is_instance_valid(_fight):
		where = "before the fight" if _fight.wave < 0 else ("after the fight" if _fight.done and what == "died" else
			"wave %d of %d, %d s into the fight" % [_fight.wave + 1, _fight.waves.size(), roundi(_seconds)])
	var line := "%s  %s: %s, %s; health %d, rivets %d in the gun and %d more, injectors %d" % [
		Time.get_datetime_string_from_system(false, true), Tuning.NAMES[Game.difficulty], what, where, ceili(level.player.health),
		int(pack.loaded.get(&"rivet_gun", 0)), int(pack.reserve.get(&"rivets", 0)), pack.injectors]
	var file := FileAccess.open(NOTES, FileAccess.READ_WRITE if FileAccess.file_exists(NOTES) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(line)
	print("PUMP TEST ", line)
