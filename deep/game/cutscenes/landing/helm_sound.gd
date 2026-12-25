class_name HelmSound extends Node
# Weather heard through a wheelhouse, and in the open. The loops keep their places in the scene; between them and the ear
# there is a wall or none, or part of one on the way through the door. High up the water dies away and the wind is thin.

const BUS := &"LandingWeather"
## How much gets through: highest sound in hertz, and loudness in decibels.
const INSIDE := Vector2(1100.0, -4.0)
const BROKEN := Vector2(5200.0, 0.0)
const OUTSIDE := Vector2(20000.0, 0.0)
const NEVER := -80.0

var _wall := AudioEffectLowPassFilter.new()
var _now := INSIDE
## [voice, its own loudness, and more or less of it: inside, outside, high above the water, in a fast flight]
var _voices: Array[Array] = []
var _open := 0.0
var _begun := false
var _high := 0.0
var _fast := 0.0
## Decibels off the weather: the breath it draws before the wave.
var hush := 0.0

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
func add(voice: AudioStreamPlayer3D, inside: float, outside: float, placed := false, high := 0.0, fast := 0.0) -> void:
	if not voice:
		return
	if not placed:
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.max_distance = 0.0
		voice.panning_strength = 0.4
	voice.bus = BUS
	_voices.append([voice, voice.volume_db, inside, outside, high, fast])

## `open` from 0, in the wheelhouse, to 1, in the open; how high the lens is over the water and how fast it flies, in metres.
func at(open: float, broken: bool, height: float, speed: float, delta: float) -> void:
	# A few hundredths of a second, so that a cut does not click.
	var step := 1.0 - exp(-delta * 45.0) if _begun else 1.0
	var slow := 1.0 - exp(-delta * 5.0) if _begun else 1.0
	_begun = true
	var shut := BROKEN if broken else INSIDE
	_now = _now.lerp(Vector2(shut.x * pow(OUTSIDE.x / shut.x, open), lerpf(shut.y, OUTSIDE.y, open)), step)
	_open = lerpf(_open, open, step)
	_high = lerpf(_high, smoothstep(6.0, 45.0, height) * open, slow)
	_fast = lerpf(_fast, smoothstep(7.0, 32.0, speed) * open, slow)
	_wall.cutoff_hz = _now.x
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), _now.y - hush)
	for v in _voices:
		if is_instance_valid(v[0]):
			(v[0] as AudioStreamPlayer3D).volume_db = v[1] + v[4] * _high + v[5] * _fast \
					+ linear_to_db(maxf(lerpf(db_to_linear(v[2]), db_to_linear(v[3]), _open), 0.0001))
