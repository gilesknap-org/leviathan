class_name Breaker extends Switch
# A circuit's great handle: hangs open and buzzing until it is thrown up, then stays up and hums.

const OPEN := -140.0
const SHUT := -12.0

var _hum := AudioStreamPlayer3D.new()

func _ready() -> void:
	super()
	_hum.stream = Sfx.looped(load("res://levels/l1_station/audio/breaker_hum.ogg"))
	_hum.bus = &"Sfx"
	_hum.unit_size = 3.0
	_hum.max_distance = 18.0
	add_child(_hum)
	_hum.play(randf() * 2.0)
	_show(true)

func _show(now: bool) -> void:
	# Waiting, it buzzes for attention; thrown, it drops to a low steady note.
	_hum.pitch_scale = 0.62 if is_on else 1.0
	_hum.volume_db = -14.0 if is_on else -4.0
	if not _lever:
		return
	var tilt := deg_to_rad(SHUT if is_on else OPEN)
	if now:
		_lever.rotation.x = tilt
	else:
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_lever, "rotation:x", tilt, 0.3)
