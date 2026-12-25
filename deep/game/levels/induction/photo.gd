class_name InductionPhoto extends CoopPiece
# A camera that goes off when both players stand still on its marks, one on each.

signal done

const WAIT := 2.4
const NEAR := 0.75
## From the flash to what comes after it.
const AFTER := 2.5

var marks: Array[Vector3] = []
## Seconds both have stood there.
var held := 0.0
var taken := false
var _since := 0.0

func state() -> Variant:
	return [snappedf(held, 0.1), taken]

func save_state() -> Variant:
	return null

func take(value: Variant, now: bool) -> void:
	held = value[0]
	if value[1] and not taken:
		taken = true
		if not now:
			_flash()

func posed() -> bool:
	var both := Pair.players()
	if both.size() < 2:
		return false
	var on := [false, false]
	for p in both:
		if not Pair.is_up(p) or p.velocity.length() > 0.6:
			return false
		for i in 2:
			on[i] = on[i] or to_global(marks[i]).distance_to(p.global_position) < NEAR
	return on[0] and on[1]

func run(delta: float) -> void:
	if taken:
		_since += delta
		if _since >= AFTER and _since - delta < AFTER:
			done.emit()
		return
	held = held + delta if posed() else 0.0
	if held >= WAIT:
		taken = true
		_flash()

func _flash() -> void:
	var eye := to_global((marks[0] + marks[1]) * 0.5 + Vector3(0, 1.8, -3.5))
	Fx.flash(eye, Color("fff6e0"), 14.0, 16.0, 0.6)
	Sfx.play(&"switch", eye)
	Sfx.play(&"secret")
	feel(0.3, 0.7, 0.2, 20.0)
