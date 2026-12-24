class_name CoopPace extends RefCounted
# Decides how far in the past to show the other machine's things, so that they move evenly:
# as late as the slowest recent message, and a little more. Settles without visible jumps.

## Seconds between messages.
var gap := 0.05
var _late := 0.0
var _delay := -1.0

func _init(gap_ := 0.05) -> void:
	gap = gap_

func note(sent: float) -> void:
	var lag := clampf(Coop.link.clock() - sent, 0.0, 1.0)
	_late = lag if _delay < 0.0 else maxf(lag, lerpf(_late, lag, 0.02))

func time(delta: float) -> float:
	var want := _late + gap * 1.25
	var off := absf(want - _delay)
	# The further off, the quicker, but time shown never stands still nor leaps.
	_delay = want if _delay < 0.0 or off > 2.0 else move_toward(_delay, want, delta * clampf(off * 0.8, 0.1, 0.6))
	return Coop.link.clock() - _delay
