class_name HouseSound
# Small sounds of the Kettle and its games: res://people/sounds/<name>.ogg, else the shared
# res://audio/sfx at the loudness its list suggests. Missing ones are silent.

## The shared domino has set-downs first and shuffles last.
const PART := {&"domino": [1, 3], &"domino_shuffle": [4, 5]}

static func play(sound: StringName, at: Node3D, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	if not at.is_inside_tree():
		return null
	var path := "res://people/sounds/%s.ogg" % sound
	var own := ResourceLoader.exists(path)
	var stream: AudioStream
	if own:
		stream = load(path)
	elif PART.has(sound):
		stream = load("res://audio/sfx/domino_%d.ogg" % randi_range(PART[sound][0], PART[sound][1]))
	else:
		stream = Sfx.pick(sound)
	if not stream:
		return null
	if not own:
		volume_db += Sfx.level(&"domino" if PART.has(sound) else sound)
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"Sfx"
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.unit_size = 3.0
	p.max_distance = 22.0
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p

static func loop(sound: StringName, at: Node3D, volume_db := 0.0) -> AudioStreamPlayer3D:
	var p := play(sound, at, volume_db)
	if p:
		p.pitch_scale = 1.0
		p.finished.disconnect(p.queue_free)
		p.stream = Sfx.looped(p.stream)
		p.play(randf() * p.stream.get_length())
	return p
