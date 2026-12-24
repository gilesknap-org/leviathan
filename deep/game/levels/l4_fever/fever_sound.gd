class_name FeverSound
# This level's own sounds, made by sounds.py. Falls back to the shared set by the same name; silent if neither has it.

const DIR := "res://levels/l4_fever/audio/"

static func stream(id: String) -> AudioStream:
	return load(DIR + id + ".ogg") if ResourceLoader.exists(DIR + id + ".ogg") else null

static func _player(id: String, parent: Node3D, volume: float, unit: float, bus: StringName) -> AudioStreamPlayer3D:
	var s := stream(id)
	if not s:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume
	p.unit_size = unit
	p.max_distance = 110.0
	p.bus = bus
	parent.add_child(p)
	return p

static func loop(id: String, parent: Node3D, volume := 0.0, unit := 8.0, bus := &"Ambience") -> AudioStreamPlayer3D:
	var p := _player(id, parent, volume, unit, bus)
	if p:
		p.stream = Sfx.looped(p.stream)
		p.play(randf() * p.stream.get_length())
	return p

static func once(id: String, parent: Node3D, volume := 0.0, unit := 12.0, bus := &"Sfx") -> AudioStreamPlayer3D:
	var p := _player(id, parent, volume, unit, bus)
	if p:
		p.play()
		p.finished.connect(p.queue_free)
	return p
