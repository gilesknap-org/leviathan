class_name HelmSound extends Node
# Weather heard through a wheelhouse, and in the open. The loops keep their places in the scene; at a cut only the wall
# between them and the ear comes or goes, and with it how loud each of them is.

const BUS := &"LandingWeather"
## How much gets through: highest sound in hertz, and loudness in decibels.
const INSIDE := Vector2(1100.0, -4.0)
const BROKEN := Vector2(5200.0, 0.0)
const OUTSIDE := Vector2(20000.0, 0.0)
const NEVER := -80.0

var _wall := AudioEffectLowPassFilter.new()
var _now := INSIDE
## [voice, its own loudness, more or less of it inside, more or less of it outside]
var _voices: Array[Array] = []
var _open := 0.0
var _begun := false

func _enter_tree() -> void:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Sfx")
	AudioServer.add_bus_effect(i, _wall)

func _exit_tree() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.remove_bus(i)

## Wind and sea, the same wherever the camera is; or, with a place, something heard from where it is.
func add(voice: AudioStreamPlayer3D, inside: float, outside: float, placed := false) -> void:
	if not voice:
		return
	if not placed:
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.max_distance = 0.0
		voice.panning_strength = 0.4
	voice.bus = BUS
	_voices.append([voice, voice.volume_db, inside, outside])

func at(outside: bool, broken: bool, delta: float) -> void:
	# A few hundredths of a second, so that a cut does not click.
	var step := 1.0 - exp(-delta * 45.0) if _begun else 1.0
	_begun = true
	_now = _now.lerp(OUTSIDE if outside else (BROKEN if broken else INSIDE), step)
	_open = lerpf(_open, float(outside), step)
	_wall.cutoff_hz = _now.x
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), _now.y)
	for v in _voices:
		if is_instance_valid(v[0]):
			(v[0] as AudioStreamPlayer3D).volume_db = v[1] + linear_to_db(maxf(lerpf(db_to_linear(v[2]), db_to_linear(v[3]), _open), 0.0001))
