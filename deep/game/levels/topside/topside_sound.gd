class_name TopsideSound
# This level's own sounds, made by sounds.py.

const DIR := "res://levels/topside/audio/"

static func stream(id: String) -> AudioStream:
	return load(DIR + id + ".ogg") if ResourceLoader.exists(DIR + id + ".ogg") else null

static func loop(id: String, parent: Node3D, volume := 0.0, unit := 6.0, far := 90.0) -> AudioStreamPlayer3D:
	var p := _make(id, parent, volume, unit, far)
	if p:
		p.stream = Sfx.looped(p.stream)
		p.bus = &"Ambience"
		p.play(randf() * p.stream.get_length())
	return p

static func once(id: String, parent: Node3D, volume := 0.0, unit := 10.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var p := _make(id, parent, volume, unit, 260.0)
	if p:
		p.pitch_scale = pitch
		p.play()
		p.finished.connect(p.queue_free)
	return p

static func _make(id: String, parent: Node3D, volume: float, unit: float, far: float) -> AudioStreamPlayer3D:
	var s := stream(id)
	if not s:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume
	p.unit_size = unit
	p.max_distance = far
	p.bus = &"Sfx"
	parent.add_child(p)
	return p

## Everywhere at once: wind, the sea far down, music.
static func flat(id: String, parent: Node, volume := 0.0, bus := &"Ambience", loops := true) -> AudioStreamPlayer:
	var s := stream(id)
	if not s:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.looped(s) if loops else s
	p.volume_db = volume
	p.bus = bus
	parent.add_child(p)
	p.play()
	return p
