class_name CarryPiece extends PuzzlePiece
# Something taken in the hand and put somewhere else. Its value is the place it is in; places are shared by a CarrySet.
# Press to take it; look at a place and press to put it there. If something is there already, the two change places.

var carry: CarrySet
## func() for the sound or word it gives when taken.
var on_take := Callable()

var _in_hand: Player
var _from := Transform3D.IDENTITY
var _way_in := 1.0

func _init() -> void:
	super()
	verb = "Take"
	rest_sound = &""
	tick_sound = &"peg"

func take(player: Player, _action: StringName) -> void:
	used.emit(player)
	carry.pick(self, player)

func use(player: Player) -> void:
	take(player, &"interact")

func hold_in(player: Player) -> void:
	_in_hand = player
	_from = body.global_transform
	_way_in = 0.0 if player else _way_in
	if not player:
		_from = body.global_transform
		_way_in = 0.0
	set_process(true)

func try_value(to: int) -> bool:
	if to < 0 or to >= count or to == value:
		return to == value
	var other := carry.at(to)
	var before := value
	_from = body.global_transform
	_way_in = 0.0
	value = to
	if other:
		other._from = other.body.global_transform
		other._way_in = 0.0
		other.value = before
		other.set_process(true)
	PuzzleSound.play(tick_sound, carry.global_transform * carry.places[to].origin, -5.0, pitch)
	Settings.rumble(0.0, 0.3, 0.05)
	set_process(true)
	moved.emit(self)
	set_down.emit(self)
	return true

func place(to: int, now := true) -> void:
	value = clampi(to, 0, count - 1)
	if now:
		_way_in = 1.0
		_pose(0.0)
	else:
		_from = body.global_transform
		_way_in = 0.0
	set_process(true)

func _home() -> Transform3D:
	return carry.global_transform * carry.places[value]

func _process(delta: float) -> void:
	_way_in = minf(_way_in + delta * 4.0, 1.0)
	_pose(0.0)
	if not _in_hand and _way_in >= 1.0:
		set_process(false)

func _pose(_at: float) -> void:
	if not carry or not is_inside_tree():
		return
	var goal := _home()
	if _in_hand and is_instance_valid(_in_hand):
		var eye := _in_hand.view.camera.global_transform
		goal = eye * Transform3D(Basis.from_euler(carry.hand_turn), carry.hand)
	global_transform = _home()
	var t := ease(_way_in, 0.35)
	var arc := Vector3.UP * sin(t * PI) * 0.06
	body.global_transform = Transform3D(_from.basis.orthonormalized().slerp(goal.basis.orthonormalized(), t), _from.origin.lerp(goal.origin, t) + arc) if _way_in < 1.0 else goal
