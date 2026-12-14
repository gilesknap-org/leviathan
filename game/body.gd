extends RefCounted

# World units are metres. The robot's antenna is its highest point.
const SCALE := [1.0,0.60]
const HEIGHT := [1.85,1.19]
const EYES := [1.62,0.972]

# Riders and the surfaces carrying them must follow snapshots at the same rate.
# Views pass zero when mounting a new or restored checkpoint.
static func motion_blend(delta: float) -> float:
	return 1.0-exp(-18.0*delta) if delta > 0 else 1.0

# Play the three ticks in each snapshot at 60 Hz. Catch up after a late
# packet, but never run ahead while the other player is disconnected.
static func countdown(previous: float, ticks: int, delta: float) -> float:
	if delta <= 0. or ticks == 0 or ticks >= previous:
		return ticks
	var speed := 60.*maxf(1.,(previous-ticks)/3.)
	return move_toward(previous,ticks,speed*delta)

# Negating an elapsed time lets the same interpolation handle increasing
# counters, including snapping back to zero when a replay restarts.
static func countup(previous: float, ticks: int, delta: float) -> float:
	return -countdown(-previous,-ticks,delta)
