extends RefCounted

# World units are metres. The robot's antenna is its highest point.
const SCALE := [1.0,0.60]
const HEIGHT := [1.85,1.19]
const EYES := [1.62,0.972]

# Riders and the surfaces carrying them must follow snapshots at the same rate.
# Views pass zero when mounting a new or restored checkpoint.
static func motion_blend(delta: float) -> float:
	return 1.0-exp(-18.0*delta) if delta > 0 else 1.0
