class_name SharedValve extends Interactable
# The example for docs/COOP_API.md: a wheel either player can turn, a quarter at a time. After
# a full turn it opens its door; it can be knocked shut again by a level script.

signal opened

@export var door: Door

var quarters := 0
var _wheel: Node3D

func _ready() -> void:
	super()
	add_to_group(&"persistent")
	verb = "Turn"
	_wheel = Build.joint(self, "Wheel")
	Build.part(_wheel, Build.tube(0.2, 0.2, 0.05, 20), Build.paint("a03224", 0.3, 0.5), Vector3.ZERO, Vector3(90, 0, 0))
	Build.part(_wheel, Build.block(Vector3(0.06, 0.36, 0.07)), Build.paint("4a5055", 0.75, 0.5))

# 1. Pressing it. In co-op this runs on the host only, whoever pressed. Nothing to write.
func can_use(player: Player) -> bool:
	return quarters < 4 and super(player)

func _use(_player: Player) -> void:
	_turn()

# 2. Anything else a player does to it is asked for, here by kicking it. The host answers.
func kick() -> void:
	Coop.ask(self, &"kick")

func coop_asked(player: Player, what: StringName, _value: Variant) -> void:
	if what == &"kick" and quarters < 4 and player.global_position.distance_to(global_position) < 4.0:
		_turn()

func _turn() -> void:
	quarters += 1
	_show()
	# 3. A moment both should notice.
	Coop.tell(self, &"creak", quarters)
	if quarters == 4:
		if door:
			door.open()
		opened.emit()

func coop_told(what: StringName, value: Variant) -> void:
	if what == &"creak":
		Sfx.play(&"switch", global_position, 0.0, 0.7 + value * 0.1)

func reset() -> void:
	quarters = 0
	_show()

func _show() -> void:
	create_tween().tween_property(_wheel, "rotation:z", quarters * -PI / 2, 0.3)

# 4. What lasts: saved, given to someone who joins late, and kept in step while playing.
func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return quarters if quarters else null

## From a save, or on joining: at once, without a show.
func load_state(value: Variant) -> void:
	quarters = int(value)
	_wheel.rotation.z = quarters * -PI / 2

## On the guest, each time it changes on the host. `value` is null when it is back to the start.
func show_state(value: Variant) -> void:
	quarters = int(value) if value != null else 0
	_show()
