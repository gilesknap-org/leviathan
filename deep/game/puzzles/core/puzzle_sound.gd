class_name PuzzleSound
# Sounds of the quiet puzzles, in res://puzzles/audio/<name>_<n>.ogg, and the notes, <voice>_<note>.ogg.
# Names not found there are asked of Sfx, so the game's own recordings can be used too.

const DIR := "res://puzzles/audio/"
const FILES := {&"D": "d", &"F": "f", &"F#": "fs", &"G": "g", &"A": "a", &"Bb": "bb", &"C": "c", &"D2": "d2"}

static var _found := {}
static var _last := {}

static func note(voice: StringName, id: StringName, at: Vector3, volume_db := 0.0, octave := 0) -> AudioStreamPlayer3D:
	var path := "%s%s_%s.ogg" % [DIR, voice, FILES[id]]
	if not ResourceLoader.exists(path):
		return null
	return _play(load(path), at, volume_db, 2.0 ** (octave / 12.0), 7.0)

## A whole phrase in her own recorded voice, 0.75 s a note, never detuned.
static func phrase(word: StringName, at: Vector3, volume_db := 0.0) -> AudioStreamPlayer3D:
	var path := "res://audio/sfx/%s_1.ogg" % Phrases.data().words[String(word)].sound
	return _play(load(path), at, volume_db, 1.0, 9.0) if ResourceLoader.exists(path) else null

static func has(sound: StringName) -> bool:
	return not _variants(sound).is_empty()

## Play once at a place. `pitch` moves it; a little chance is added to hide repeats.
static func play(sound: StringName, at: Vector3, volume_db := 0.0, pitch := 1.0, reach := 4.0) -> Node:
	var list := _variants(sound)
	if list.is_empty():
		return Sfx.play(sound, at, volume_db, pitch) if Sfx.has(sound) else null
	var index := randi() % list.size()
	if list.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % list.size()
	_last[sound] = index
	return _play(list[index], at, volume_db, pitch * randf_range(0.97, 1.03), reach)

## A loop attached to a node, silent until you raise volume_db. Free it to stop it.
static func loop(sound: StringName, parent: Node3D, volume_db := -60.0, reach := 4.0) -> AudioStreamPlayer3D:
	var list := _variants(sound)
	if list.is_empty():
		return Sfx.loop(sound, parent, volume_db)
	var p := _player(Sfx.looped(list[0]), volume_db, 1.0, reach)
	parent.add_child(p)
	p.play(randf() * list[0].get_length())
	return p

static func _variants(sound: StringName) -> Array:
	if not _found.has(sound):
		var list := []
		for n in range(1, 9):
			var path := "%s%s_%d.ogg" % [DIR, sound, n]
			if not ResourceLoader.exists(path):
				break
			list.append(load(path))
		_found[sound] = list
	return _found[sound]

static func _play(stream: AudioStream, at: Vector3, volume_db: float, pitch: float, reach: float) -> AudioStreamPlayer3D:
	var root := Game.get_tree().current_scene if Game.get_tree().current_scene else Game.get_tree().root as Node
	var p := _player(stream, volume_db, pitch, reach)
	root.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
	return p

static func _player(stream: AudioStream, volume_db: float, pitch: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = &"Sfx"
	p.unit_size = reach
	p.max_distance = reach * 10.0
	p.attenuation_filter_cutoff_hz = 9000.0
	return p
