class_name EngineSound
# This level's own sounds, made by sounds.py.

const DIR := "res://levels/l5_engine/audio/"

static func play(id: String, parent: Node, at: Variant = null, volume := 0.0, unit := 14.0, looped := false, bus := &"Sfx") -> Node:
	if not ResourceLoader.exists(DIR + id + ".ogg"):
		return null
	var s: AudioStream = load(DIR + id + ".ogg")
	var p: Node
	if at is Vector3:
		var there := AudioStreamPlayer3D.new()
		there.unit_size = unit
		there.max_distance = 140.0
		p = there
	else:
		p = AudioStreamPlayer.new()
	p.stream = Sfx.looped(s) if looped else s
	p.volume_db = volume
	p.bus = bus
	parent.add_child(p)
	if at is Vector3:
		p.global_position = at
	p.play()
	if not looped:
		p.finished.connect(p.queue_free)
	return p
