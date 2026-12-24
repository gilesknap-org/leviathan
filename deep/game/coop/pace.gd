class_name CoopPace extends RefCounted
# Decides how far in the past to show the other machine's things, so that they move evenly:
# as late as the slowest recent message, and a little more. Settles without visible jumps.

## Not hearing from this machine's own clock for so long means that it stood still.
const HITCH := 0.1

## Seconds between messages.
var gap := 0.05
var _late := 0.0
var _delay := -1.0
# When time() was last asked for, and until when lateness is this machine's own fault.
var _asked := -1.0
var _excused := -1.0

func _init(gap_ := 0.05) -> void:
	gap = gap_

func note(sent: float) -> void:
	var now := Coop.link.clock()
	if now < _excused or _asked > 0.0 and now - _asked > HITCH:
		return
	var lag := clampf(now - sent, 0.0, 1.0)
	_late = lag if _delay < 0.0 else maxf(lag, lerpf(_late, lag, 0.02))

func time(delta: float) -> float:
	var now := Coop.link.clock()
	# What came in meanwhile has lain here, and says nothing about the line.
	if _asked > 0.0 and now - _asked > HITCH:
		_excused = now + HITCH
	_asked = now
	var want := _late + gap * 1.25
	var off := absf(want - _delay)
	# The further off, the quicker, but time shown never stands still nor leaps.
	_delay = want if _delay < 0.0 or off > 2.0 else move_toward(_delay, want, delta * clampf(off * 0.8, 0.1, 0.6))
	return now - _delay
