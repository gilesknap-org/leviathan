class_name HelmSound extends Node
# Weather heard through a wheelhouse, and in the open. The loops keep their places in the scene; at a cut only the wall
# between them and the ear comes or goes.

const BUS := &"LandingWeather"
## How much gets through: highest sound in hertz, and loudness in decibels.
const INSIDE := Vector2(1100.0, -4.0)
const BROKEN := Vector2(5200.0, 0.0)
const OUTSIDE := Vector2(20000.0, 4.0)

var _wall := AudioEffectLowPassFilter.new()
var _now := INSIDE
var _room: Array[AudioStreamPlayer3D] = []
var _loud: Array[float] = []

func _enter_tree() -> void:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"Sfx")
	AudioServer.add_bus_effect(i, _wall)
	_apply()

func _exit_tree() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.remove_bus(i)

## Wind and sea: the same wherever the camera is.
func weather(voice: AudioStreamPlayer3D) -> void:
	if voice:
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.max_distance = 0.0
		voice.panning_strength = 0.4
		voice.bus = BUS

## Heard through the wall, but from where it is.
func through(voice: AudioStreamPlayer3D) -> void:
	if voice:
		voice.bus = BUS

## Only heard in the wheelhouse.
func room(voice: AudioStreamPlayer3D) -> void:
	if voice:
		_room.append(voice)
		_loud.append(voice.volume_db)

func at(outside: bool, broken: bool, delta: float) -> void:
	var want := OUTSIDE if outside else (BROKEN if broken else INSIDE)
	# A few hundredths of a second, so that a cut does not click.
	_now = _now.lerp(want, 1.0 - exp(-delta * 45.0))
	_apply()
	for i in _room.size():
		_room[i].volume_db = -80.0 if outside else _loud[i]

func _apply() -> void:
	_wall.cutoff_hz = _now.x
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, _now.y)
