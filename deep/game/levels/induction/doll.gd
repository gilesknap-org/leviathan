extends CoopDiver
# A diver standing still for the photograph: one hand on the hip, the other up. Faces -Z.

var _slot := 0

func stand(number: int) -> void:
	_slot = number
	setup(null, number)
	suit.lit(false)

func _shape() -> void:
	var tilt := 1.0 if _slot else -1.0
	suit.look("head", Basis.from_euler(Vector3(0.07, 0, 0.09 * tilt)))
	for side in 2:
		var x := side * 2.0 - 1.0
		var shoulder := suit.limb("upperarm", side)
		# The hands between them go up, the outer ones rest on the hip.
		if side != _slot:
			suit.reach(&"arm", side, shoulder + Vector3(x * 0.2, 0.46, -0.1), Vector3(x, -0.4, 0.3))
			suit.hold(side, Basis.from_euler(Vector3(1.4, 0, 0)), 1.0, false)
		else:
			suit.reach(&"arm", side, suit.at("hips").origin + Vector3(x * 0.2, 0.06, -0.06), Vector3(x, 0, 0.5))
