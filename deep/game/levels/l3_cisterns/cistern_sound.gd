class_name CisternSound
# This level's own sounds, made by sounds.py.

const DIR := "res://levels/l3_cisterns/audio/"

static func stream(id: String) -> AudioStream:
	return load(DIR + id + ".ogg") if ResourceLoader.exists(DIR + id + ".ogg") else null

static func loop(id: String, parent: Node3D, volume := 0.0, unit := 6.0, bus := &"Ambience") -> AudioStreamPlayer3D:
	var s := stream(id)
	if not s:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = Sfx.looped(s)
	p.volume_db = volume
	p.unit_size = unit
	p.max_distance = 70.0
	p.bus = bus
	parent.add_child(p)
	p.play(randf() * s.get_length())
	return p

static func once(id: String, parent: Node3D, volume := 0.0, unit := 10.0, bus := &"Sfx") -> AudioStreamPlayer3D:
	var s := stream(id)
	if not s:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume
	p.unit_size = unit
	p.max_distance = 120.0
	p.bus = bus
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p
