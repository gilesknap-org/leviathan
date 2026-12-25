extends CoopDiver
# A diver standing still for the photograph: one hand on the hip, the other up. Faces -Z.

func stand(number: int) -> void:
	setup(null, number)
	_lamp.visible = false
	_chest.position = Vector3(0, HIP, 0)
	_chest.rotation_degrees.z = 3.0 if number else -3.0
	_head.rotation_degrees = Vector3(4, 0, 5.0 if number else -5.0)
	for side in 2:
		var x := side * 2.0 - 1.0
		_reach("leg%d" % side, Vector3(x * 0.105, HIP - 0.04, 0), Vector3(x * 0.15, 0.07, 0), Vector3(x * 0.4, 0.1, -1))
		var shoulder := _chest.transform * Vector3(0.22 * x, 0.47, 0)
		# The outer hands go up, the inner ones meet in the middle, more or less.
		var up := side != number
		_reach("arm%d" % side, shoulder, shoulder + (Vector3(x * 0.2, 0.5, -0.1) if up else Vector3(x * 0.22, -0.4, -0.12)), Vector3(x, -0.4, 0.3))
