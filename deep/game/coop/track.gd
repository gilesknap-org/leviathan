class_name CoopTrack extends RefCounted
# Where something on the other machine has been, for showing it smoothly a moment later.

const GUESS := 0.1
const SILENCE := 0.3

class Mark:
	var time := 0.0
	var at := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	## Standing on this, with `at` measured from it.
	var ride: Node3D

	func place() -> Vector3:
		return ride.global_transform * at if is_instance_valid(ride) else at

var marks: Array[Mark] = []
## True when the last step was a jump rather than a movement.
var jumped := false

var _asked := 0.0
var _shown := Vector3.ZERO
var _slip := Vector3.ZERO

func add(time: float, at: Vector3, turn := Quaternion.IDENTITY, ride: Node3D = null) -> void:
	if marks and time <= marks[-1].time:
		return
	# Things at rest are seldom spoken of. It has only just begun to move, not crept all this while.
	if marks and time - marks[-1].time > SILENCE:
		add(time - 0.05, marks[-1].at, marks[-1].turn, marks[-1].ride)
	var m := Mark.new()
	m.time = time
	m.at = at
	m.turn = turn
	m.ride = ride
	# Shown by guesswork at the moment: what was wrong about it is worked off, not jumped over.
	var guessed := marks.size() > 1 and _asked > marks[-1].time
	var before := _at(_asked).origin if guessed else Vector3.ZERO
	marks.append(m)
	if marks.size() > 24:
		marks.pop_front()
	if guessed:
		_slip = (_slip + before - _at(_asked).origin).limit_length(3.0)

func empty() -> bool:
	return marks.is_empty()

func last() -> Mark:
	return marks[-1]

func clear() -> void:
	marks.clear()
	_slip = Vector3.ZERO
	_asked = 0.0

func sample(time: float) -> Transform3D:
	var step := time - _asked
	var hitch := _asked > 0.0 and (step < -0.02 or step > 0.1)
	_slip *= exp(-8.0 * clampf(step, 0.0, 1.0))
	_asked = time
	var out := _at(time)
	if hitch and out.origin.distance_to(_shown) < 6.0:
		# This machine stood still for a moment, or its clock was put right. Catch up on foot.
		_slip = (_shown - out.origin).limit_length(3.0)
	if jumped:
		_slip = Vector3.ZERO
	out.origin += _slip
	_shown = out.origin
	return out

func _at(time: float) -> Transform3D:
	jumped = false
	while marks.size() > 2 and marks[1].time <= time:
		marks.pop_front()
	var a := marks[0]
	if marks.size() == 1 or time <= a.time:
		return Transform3D(Basis(a.turn), a.place())
	var b := marks[1]
	var from := a.place()
	var to := b.place()
	# A respawn or a lift through the floor is shown as what it is.
	if from.distance_to(to) > maxf(3.0, (b.time - a.time) * 45.0):
		jumped = true
		return Transform3D(Basis(b.turn), to)
	var t := (time - a.time) / (b.time - a.time)
	if t > 1.0:
		t = 1.0 + minf(time - b.time, GUESS) / (b.time - a.time)
	return Transform3D(Basis(a.turn.slerp(b.turn, minf(t, 1.0))), from.lerp(to, t))
