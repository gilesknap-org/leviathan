extends Node

# Ambient landmarks only. Never signal a solution or time a player action.
# The source stays on the far side of the opening as the listener turns,
# enters, passes it and looks back. Keep the separate puzzle emitters dry.
enum { LEAVES, WATER, TIMBER, SOUND_COUNT }
const LANDMARKS := {
	"passage": [[WATER, Vector3(-5,4,-27)], [TIMBER, Vector3(6,5,-59)], [WATER, Vector3(-4,6,-85)]],
	"grove": [[LEAVES, Vector3(-11,6,-3.5)], [TIMBER, Vector3(11,5,-20)],
		[LEAVES, Vector3(-4,6,-37)], [LEAVES, Vector3(17,5,-79)], [TIMBER, Vector3(29,-6,-106)]],
	"rain": [[LEAVES, Vector3(0,7,-8)], [WATER, Vector3(0,3,-62)]],
	"prism": [[WATER, Vector3(5,5,-28)], [WATER, Vector3(-5,5,-62)], [WATER, Vector3(5,5,-96)]],
	"wing": [[TIMBER, Vector3(-11,23,-73)]],
	"silk": [[TIMBER, Vector3(0,5,-14)]],
	"loom": [[TIMBER, Vector3(0,-2,-13)], [TIMBER, Vector3(0,-6,-49)]],
	"clock": [[TIMBER, Vector3(4,4,-17)]],
	"highstreet": [[WATER, Vector3(8,11,3)]],
	"tide": [[WATER, Vector3(-3,4,-156)]],
	"lowstreet": [[TIMBER, Vector3(-19,1,-15)]],
	"berth": [[WATER, Vector3(7,-1,-8)]],
	"springs": [[WATER, Vector3(4,2,-18)]],
	"resonance": [[TIMBER, Vector3(-4,3,-42)], [WATER, Vector3(4,5,-81)]],
	"helm": [[TIMBER, Vector3(0,4,-5)]],
}
const REACH := 26.0
var _bus: StringName
var _reverb := AudioEffectReverb.new()
var _source := AudioStreamPlayer3D.new()
var _clips: Array[AudioStreamWAV] = []
var _rng := RandomNumberGenerator.new()
var _region := ""
var _listener := Vector3.ZERO
var _size := 0.0
var _wait := 0.0

func _ready() -> void:
	_rng.seed = 4519
	_source.unit_size = 12.0
	_source.max_distance = 39.0
	_source.panning_strength = 1.35
	_source.attenuation_filter_cutoff_hz = 2400
	_source.attenuation_filter_db = -16.0
	_source.max_db = -12.0
	_source.volume_db = -14.0
	add_child(_source)
	# A private bus per view. Leave speech, music, cues and Master untouched.
	_bus = "Room %s" % get_instance_id()
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _bus)
	_source.bus = _bus
	_reverb.dry = 1.0
	_reverb.wet = 0.0
	_reverb.predelay_msec = 32.0
	AudioServer.add_bus_effect(index, _reverb)

func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(_bus)
	if index > 0:
		AudioServer.remove_bus(index)

func place(region: String, listener: Vector3) -> void:
	if region != _region:
		_source.stop()
		_region = region
		_wait = 0.6
	_listener = listener

func steps() -> StringName:
	return _bus if _region != "" else &"Master"

func _enclosure() -> float:
	match _region:
		"passage":
			# Short reflections under each arch, then the vault opens.
			var arch := absf(fposmod(-_listener.z - 3.0, 32.0) - 16.0)
			return lerpf(0.28, 0.94, smoothstep(3.0, 11.0, arch))
		"grove":
			# Dry upper branches descend into a resonant hollow.
			return lerpf(0.08, 0.83, smoothstep(85.0, 105.0, -_listener.z))
		"prism", "clock", "eclipse", "tide", "resonance": return 0.85
		"lowstreet", "berth", "springs", "loom": return 0.57
		"": return 0.0
		_: return 0.12

func advance(delta: float, listening: bool) -> void:
	if _clips.size() < SOUND_COUNT:
		_bake()
	var size := move_toward(_size, 0.0 if listening else _enclosure(), delta * 2.8)
	if _size != size:
		_size = size
		_reverb.room_size = 0.23 + 0.64 * _size
		_reverb.damping = 0.76 - 0.38 * _size
		_reverb.wet = 0.21 * _size
	if listening:
		if _source.playing:
			_source.stop()
		return
	if _region not in LANDMARKS or _source.playing:
		return
	_wait -= delta
	if _wait > 0.0 or _clips.size() < SOUND_COUNT:
		return
	var nearest := REACH
	var target: Array = []
	for landmark: Array in LANDMARKS[_region]:
		var d := _listener.distance_to(landmark[1])
		if d < nearest:
			nearest = d
			target = landmark
	if target.is_empty():
		return
	_source.position = target[1]
	_source.stream = _clips[target[0]]
	_source.pitch_scale = _rng.randf_range(0.83, 1.13)
	_source.play()
	_wait = _rng.randf_range(6.0, 12.0)

# Short mono transients let the room decay between gusts. Bake in slices,
# independent of the musical clock and its random tuning.
const RATE := 8192
const FRAMES := 12288
var _pcm := PackedByteArray()
var _cursor := 0
var _air := 0.0

func _bake() -> void:
	if _cursor == 0:
		_pcm.resize(FRAMES * 2)
	for i in range(_cursor, _cursor + 1024):
		var t := float(i) / RATE
		var a := TAU * t
		var noise := _rng.randf_range(-1.0, 1.0)
		_air = lerpf(_air, noise, 0.25)
		var sample := 0.0
		match _clips.size():
			LEAVES:
				var gust := sin(PI*t/1.5)
				var flutter := 0.5 + 0.5*sin(12*a + 4.0*sin(1.7*a))
				sample = gust * (0.9*_air + 0.38*(noise - _air)*flutter)
			WATER:
				for start: float in [0.0, 0.34, 0.47, 1.04]:
					var u := t - start
					if u < 0.0:
						continue
					var phase := TAU*u*(430.0 + 180.0*sin(13*start)) - 5.0*exp(-64*u)
					sample += (0.54*sin(phase) + 0.29*sin(2.13*phase) + _air*0.26) * exp(-16*u) * minf(1.0, u*300)
			TIMBER:
				var bend := 98*a + 9.0*sin(0.8*a) + 0.27*sin(19*a)
				sample = (0.44*sin(bend) + 0.18*sin(2.03*bend) + 0.28*_air) * sin(PI*t/1.5)
		_pcm.encode_s16(i*2, int(clampf(sample,-1.0,1.0)*32767))
	_cursor += 1024
	if _cursor < FRAMES:
		return
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = _pcm
	_clips.append(clip)
	_cursor = 0
	_pcm = PackedByteArray()
