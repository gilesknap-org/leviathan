extends Node
# Sound effects by name. res://audio/sfx/<name>_<n>.ogg are random variants of <name>.
# A missing sound is silent.

const DIR := "res://audio/sfx/"
const VOICES := 40
const FLAT_VOICES := 14
const SAME_LIMIT := 5

var _variants := {}
var _last := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Sfx"
		p.max_distance = 70.0
		p.unit_size = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		_pool.append(p)
	for i in FLAT_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Sfx"
		add_child(p)
		_flat.append(p)

func variants(sound: StringName) -> Array:
	if _variants.has(sound):
		return _variants[sound]
	var found := []
	for extension: String in ["ogg", "wav"]:
		if ResourceLoader.exists("%s%s.%s" % [DIR, sound, extension]):
			found.append(load("%s%s.%s" % [DIR, sound, extension]))
		var misses := 0
		for n in 20:
			var path := "%s%s_%d.%s" % [DIR, sound, n, extension]
			if ResourceLoader.exists(path):
				found.append(load(path))
				misses = 0
			else:
				misses += 1
				if misses > 2:
					break
	_variants[sound] = found
	return found

func has(sound: StringName) -> bool:
	return not variants(sound).is_empty()

func pick(sound: StringName) -> AudioStream:
	var list := variants(sound)
	if list.is_empty():
		return null
	var index := randi() % list.size()
	if list.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % list.size()
	_last[sound] = index
	return list[index]

## Play once. `at` is a world position (Vector3) or null for sounds in the player's head.
## Returns the player node, or null when the sound does not exist.
func play(sound: StringName, at: Variant = null, volume_db := 0.0, pitch := 1.0) -> Node:
	var stream := pick(sound)
	if not stream:
		return null
	pitch *= randf_range(0.96, 1.04)
	if at == null:
		var flat := _free_flat()
		flat.stream = stream
		flat.volume_db = volume_db
		flat.pitch_scale = pitch
		flat.bus = &"UI" if sound.begins_with("ui_") else &"Sfx"
		flat.play()
		return flat
	var p := _free_3d(stream)
	if not p:
		return null
	p.stream = stream
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.attenuation_filter_cutoff_hz = 2200.0 if _blocked(at) else 9000.0
	p.play()
	return p

## A looping sound attached to a node. Free the returned player to stop it. Null when missing.
func loop(sound: StringName, parent: Node3D, volume_db := 0.0, bus := &"Sfx") -> AudioStreamPlayer3D:
	var stream := pick(sound)
	if not stream:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = looped(stream)
	p.volume_db = volume_db
	p.bus = bus
	p.max_distance = 60.0
	p.unit_size = 5.0
	parent.add_child(p)
	p.play(randf() * stream.get_length())
	return p

static func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream

func _free_flat() -> AudioStreamPlayer:
	var best := _flat[0]
	for p in _flat:
		if not p.playing:
			return p
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best

func _free_3d(stream: AudioStream) -> AudioStreamPlayer3D:
	var best: AudioStreamPlayer3D
	var same := 0
	for p in _pool:
		if not p.playing:
			if not best or best.playing:
				best = p
		else:
			if p.stream == stream:
				same += 1
			if not best or (best.playing and p.get_playback_position() > best.get_playback_position()):
				best = p
	return null if same >= SAME_LIMIT else best

func _blocked(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if not camera or not camera.is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, Layers.WORLD)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit and hit.position.distance_to(at) > 0.6
