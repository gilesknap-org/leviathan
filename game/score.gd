extends Node

# Eight pulses per bar. The opening E–B–F# call returns inverted over A at dawn.
const PULSE := [1.12, 0.83, 0.72, 0.39, 1.24]
const HARMONY := [
	[[40, 47, 54, 59], [36, 47, 52, 55], [33, 45, 52, 59], [38, 45, 52, 54]],
	[[33, 52, 59, 61], [37, 47, 56, 64], [38, 49, 57, 64], [40, 47, 54, 61]],
	[[35, 42, 53, 60], [35, 47, 54, 62], [31, 42, 53, 59], [30, 42, 55, 61]],
	[[33, 40, 47, 60], [33, 41, 48, 59], [29, 41, 52, 60], [32, 40, 50, 59]],
	[[33, 45, 52, 61], [38, 45, 54, 61], [40, 47, 56, 59], [33, 49, 56, 64]],
]
const CALL := [
	[64, 0, 71, 78, 0, 0, 0, 0],
	[76, 0, 71, 73, 0, 80, 0, 76],
	[59, 0, 0, 72, 0, 0, 66, 0],
	[57, 64, 0, 71, 0, 64, 72, 71],
	[76, 0, 69, 64, 0, 0, 73, 0],
]

enum { PAD, GLASS, STEP, SURF }
const LENGTH := [8192, 8192, 2304, 49152]
var _clips: Array[AudioStreamWAV] = []
var _pcm := PackedByteArray()
var _cursor := 0
var _rng := RandomNumberGenerator.new()
var _low := Vector2.ZERO
var _foam := Vector2.ZERO
var _stage := 0
var _listening := false
var _beat := 0
var _until := 0.0
var _tide := 0.0
var _waves: Array[AudioStreamPlayer] = []
var _left := false

class Voice extends AudioStreamPlayer:
	var envelope: Tween

	func fade() -> void:
		envelope.kill()
		envelope = create_tween()
		envelope.tween_property(self, "volume_db", -80.0, 1.2)
		envelope.tween_callback(queue_free)

func setup() -> void:
	_rng.seed = 8675309
	set_process(true)

func set_stage(index: int, listening := false) -> void:
	index = clampi(index, 0, 4)
	if index == _stage and listening == _listening:
		return
	_listening = listening
	for child in get_children():
		if child is Voice:
			child.fade()
	_stage = index
	_beat = 0
	_until = 0.0

func footstep(robot := false, source: Node3D = null) -> void:
	if _clips.size() <= STEP:
		return
	_left = not _left
	var rate := _rng.randf_range(0.91, 1.09) * (1.12 if _left else 1.0)
	if robot:
		rate *= 1.64
	if source != null:
		var spatial := AudioStreamPlayer3D.new()
		source.add_child(spatial)
		spatial.stream = _clips[STEP]
		spatial.pitch_scale = rate
		spatial.volume_db = -16.0 if robot else -14.0
		spatial.unit_size = 2.5
		spatial.max_distance = 17.0
		spatial.finished.connect(spatial.queue_free)
		spatial.play()
		return
	var player := _player(STEP, rate)
	player.volume_db = _rng.randf_range(-15.0, -12.0) - (2.0 if robot else 0.0)
	player.finished.connect(player.queue_free)
	player.play()

func _player(kind: int, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _clips[kind]
	player.pitch_scale = pitch
	add_child(player)
	return player

func _note(kind: int, key: int, level: float, attack: float, decay: float) -> void:
	if _listening:
		level -= 12.0
	var voice := Voice.new()
	voice.stream = _clips[kind]
	var reference := 45 if kind == PAD else 69
	voice.pitch_scale = pow(2.0, (key - reference + _rng.randf_range(-0.035, 0.035)) / 12.0)
	voice.volume_db = -80.0
	add_child(voice)
	voice.play()
	voice.envelope = voice.create_tween()
	voice.envelope.tween_property(voice, "volume_db", level, attack).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	voice.envelope.tween_property(voice, "volume_db", -80.0, decay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	voice.envelope.tween_callback(voice.queue_free)

func _play_beat() -> void:
	var pulse: float = PULSE[_stage]
	var slot := _beat % 8
	var bar := (_beat / 8) % 4
	var chord: Array = HARMONY[_stage][bar]
	if slot == 0:
		for i in chord.size():
			_note(PAD, chord[i], -16.0 - i * 2.3, pulse * (1.6 + i * 0.45), pulse * 13.0)
	if _stage == 3 or (_stage == 2 and slot in [0, 3, 6]):
		_note(PAD, chord[slot % 2] + 12, -18.0 if slot % 3 == 0 else -23.0, 0.055, pulse * 1.7)
	var key: int = CALL[_stage][slot]
	if bar % 2 == 1:
		# Answer the call with notes from the new chord, leaving space every fourth bar.
		key = chord[2 + slot % 2] + 12 if slot == 2 or (bar == 1 and slot == 5) else 0
	if key and not _listening and _clips.size() > GLASS:
		_note(GLASS, key, -20.0, 0.085, pulse * 5.0)
		if _beat % 64 >= 32 and slot == 0:
			_note(PAD, key - 12, -26.0, pulse, pulse * 6.0)
	_beat += 1
	_until += pulse

func _process(delta: float) -> void:
	if _clips.size() < LENGTH.size():
		_bake_chunk()
	if _clips.size() <= GLASS:
		return
	_until -= delta
	if _until <= 0.0:
		_play_beat()
	_tide += delta
	for i in _waves.size():
		var swell := sin(_tide * (0.49 + i * 0.17) + i * 2.2)
		_waves[i].volume_db = (-31.0 if _listening else -19.0) + 4.0 * swell - 60.0 * maxf(0.0, 1.0 - _tide / 4.0)

# Bake short, periodic stereo instruments in slices. Godot's mixer handles all
# resampling and looping, so sustained chords cost no per-sample script work.
func _bake_chunk() -> void:
	var kind := _clips.size()
	var frames: int = LENGTH[kind]
	if _cursor == 0:
		_pcm.resize(frames * 4)
	var end := mini(_cursor + 1024, frames)
	for i in range(_cursor, end):
		var t := i / 8192.0
		var a := TAU * t
		var sample: Vector2
		match kind:
			PAD:
				var body := 0.57 * sin(110*a) + 0.16 * sin(220*a) + 0.07 * sin(330*a)
				sample = Vector2(body + 0.12 * sin(219*a), body + 0.12 * sin(221*a))
			GLASS:
				var bell := 0.48 * sin(440*a) + 0.21 * sin(881*a) + 0.09 * sin(1787*a)
				sample = Vector2(bell + 0.13 * sin(1318*a), bell + 0.13 * sin(1322*a))
			STEP, SURF:
				var noise := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
				_low = _low.lerp(noise, 0.043)
				_foam = _foam.lerp(noise, 0.36)
				if kind == STEP:
					var thud := sin(a * 71.0 + 4.0 * (1.0 - exp(-60*t))) * exp(-27*t)
					sample = (Vector2.ONE * thud * 0.62 + _foam * 0.32 * exp(-16*t)) * minf(t * 400, 1)
				else:
					var edge := minf(1.0, minf(t, 6.0 - t) * 3.0)
					sample = (_low * 1.4 + _foam * 0.12) * edge
		_pcm.encode_s16(i*4, int(clampf(sample.x, -1, 1) * 32767))
		_pcm.encode_s16(i*4+2, int(clampf(sample.y, -1, 1) * 32767))
	_cursor = end
	if end < frames:
		return
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = true
	clip.mix_rate = 8192
	clip.data = _pcm
	if kind != STEP:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = frames
	_clips.append(clip)
	_cursor = 0
	_pcm = PackedByteArray()
	if kind == SURF:
		for pitch in [0.73, 1.07]:
			var wave := _player(SURF, pitch)
			wave.volume_db = -80.0
			wave.play()
			_waves.append(wave)
