class_name Spring
# Damped springs for things that kick and settle. Steps finely, because one long frame would
# otherwise throw them off to infinity.

const STEP := 1.0 / 90.0

## Returns [position, speed] after `delta` seconds. Floats or vectors.
static func settle(at: Variant, speed: Variant, stiffness: float, damping: float, delta: float) -> Array:
	var steps := clampi(ceili(delta / STEP), 1, 24)
	var dt := minf(delta, steps * STEP) / steps
	for i in steps:
		speed += (at * -stiffness - speed * damping) * dt
		at += speed * dt
	return [at, speed]
