class_name CisternAnswer extends Interactable
# The pipe that hums. Strike a fork here and, once the note has died, the stone answers a fifth below.

var _hum: AudioStreamPlayer3D
var _busy := false

func _ready() -> void:
	super()
	_hum = CisternSound.loop("hum", self, -9.0, 7.0)

func can_use(who: Player) -> bool:
	return not _busy and super(who)

func _use(_player: Player) -> void:
	Coop.tell(self, &"strike")

func coop_told(_what: StringName, _value: Variant) -> void:
	_busy = true
	CisternSound.once("fork", get_node("UsePoint"), -2.0, 5.0)
	var hush := create_tween()
	if _hum:
		hush.tween_property(_hum, "volume_db", -50.0, 1.2)
	hush.tween_interval(4.6)
	await hush.finished
	CisternSound.once("answer", self, 3.0, 14.0)
	if Coop.host:
		Fx.shake(0.06, global_position, 14.0)
	await get_tree().create_timer(9.0, false).timeout
	if _hum:
		create_tween().tween_property(_hum, "volume_db", -9.0, 3.0)
	_busy = false
