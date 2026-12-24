extends "res://enemies/placeholder/host_rig.gd"
# A host inside a cutting exosuit: hydraulic legs, a circular saw, a claw, three plates.

func _build() -> void:
	gait = 2.2
	clips[&"attack_a"] = [1.5, 0.75]
	clips[&"attack_b"] = [1.8, 1.0]
	clips[&"throw"] = [1.5, 0.9]
	clips[&"charge"] = [2.0, 1.25]
	clips[&"vent"] = [3.0, 0.0]
	clips[&"roar"] = [2.0, 0.0]
	var paint_ := Build.paint("c9861c", 0.35, 0.55)
	var steel := Build.paint("575d61", 0.9, 0.4)
	var skin := Build.paint("9c8f82", 0.0, 0.55)
	var flesh := Build.paint("5c2420", 0.0, 0.3)
	var sac := own_glow("ffa033", 1.8)
	_root.position.y = 1.4
	var hips := add_joint(&"hips", &"root", Vector3.ZERO)
	Build.part(hips, Build.block(Vector3(0.8, 0.34, 0.5), 0.06), steel)
	var chest := add_joint(&"chest", &"hips", Vector3(0, 0.2, 0))
	Build.part(chest, Build.block(Vector3(1.05, 0.95, 0.6), 0.1), steel, Vector3(0, 0.45, 0.08))
	Build.part(chest, Build.ball(Vector3(0.62, 0.7, 0.4)), flesh, Vector3(0, 0.5, -0.24))
	Build.part(chest, Build.ball(Vector3(0.3, 0.36, 0.16)), sac, Vector3(0, 0.48, -0.42))
	var head := add_joint(&"head", &"chest", Vector3(0, 0.95, -0.2))
	Build.part(head, Build.ball(Vector3(0.24, 0.3, 0.27)), skin, Vector3(0, 0.12, 0))
	Build.part(head, Build.ball(Vector3(0.3, 0.24, 0.3)), flesh, Vector3(0, 0.24, 0.06))
	Build.part(head, Build.ball(Vector3(0.14, 0.08, 0.06)), sac, Vector3(0, 0.22, -0.13))
	for x: float in [-1.0, 1.0]:
		var side := "l" if x < 0 else "r"
		var plate := add_joint(StringName("plate_" + side), &"chest", Vector3(x * 0.33, 0.5, -0.42))
		Build.part(plate, Build.block(Vector3(0.56, 0.86, 0.08), 0.03), paint_, Vector3.ZERO, Vector3(0, x * -22, 0))
		Build.part(plate, Build.block(Vector3(0.5, 0.08, 0.02), 0.005), Build.paint("1c1c1c", 0.2, 0.6), Vector3(0, 0.2, -0.05), Vector3(0, x * -22, 40))
		var arm := add_joint(StringName("arm_" + side), &"chest", Vector3(x * 0.66, 0.78, 0))
		Build.part(arm, Build.tube(0.15, 0.13, 0.7), paint_, Vector3(0, -0.3, 0))
		var fore := add_joint(StringName("fore_" + side), StringName("arm_" + side), Vector3(0, -0.66, 0), Vector3(40, 0, 0))
		Build.part(fore, Build.tube(0.13, 0.16, 0.62), steel, Vector3(0, -0.28, 0))
		if x > 0:
			Build.part(fore, Build.tube(0.46, 0.46, 0.035, 24), Build.paint("a9adb0", 1.0, 0.25), Vector3(0, -0.86, 0), Vector3(0, 0, 90))
		else:
			for f in 3:
				Build.part(fore, Build.block(Vector3(0.09, 0.42, 0.1), 0.02), steel, Vector3((f - 1) * 0.13, -0.74, 0), Vector3(0, 0, (f - 1) * 10))
		var leg := add_joint(StringName("leg_" + side), &"hips", Vector3(x * 0.32, -0.08, 0))
		Build.part(leg, Build.tube(0.17, 0.13, 0.7), steel, Vector3(0, -0.32, 0))
		var shin := add_joint(StringName("shin_" + side), StringName("leg_" + side), Vector3(0, -0.66, 0))
		Build.part(shin, Build.tube(0.13, 0.17, 0.6), paint_, Vector3(0, -0.28, 0))
		Build.part(shin, Build.block(Vector3(0.36, 0.14, 0.56), 0.04), steel, Vector3(0, -0.6, -0.06))
	var back := add_joint(&"plate_back", &"chest", Vector3(0, 0.55, 0.44))
	Build.part(back, Build.block(Vector3(0.84, 0.86, 0.1), 0.03), paint_)
	var core := add_joint(&"core", &"chest", Vector3(0, 0.5, 0.34))
	Build.part(core, Build.ball(Vector3(0.5, 0.5, 0.16)), sac)
	box(&"hips", Vector3(0, 0.45, 0), Vector3(0.6, 1.5, 0), &"body", 1.0)
	box(&"hips", Vector3(0, -0.75, 0), Vector3(0.4, 1.3, 0), &"legs", 0.7)
	box(&"chest", Vector3(0, 0.48, -0.32), Vector3(0.3, 0, 0), &"parasite", 2.0)
	box(&"core", Vector3(0, 0, 0.1), Vector3(0.34, 0, 0), &"core", 2.4)
	box(&"head", Vector3(0, 0.16, 0), Vector3(0.24, 0, 0), &"head", 2.2)
	box(&"plate_l", Vector3(0, 0, -0.1), Vector3(0.3, 0, 0), &"plate_l", 0.6)
	box(&"plate_r", Vector3(0, 0, -0.1), Vector3(0.3, 0, 0), &"plate_r", 0.6)
	box(&"plate_back", Vector3(0, 0, 0.12), Vector3(0.42, 0, 0), &"plate_back", 0.6)

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	super(p, s, run * 0.7, &"attack_b" if clip == &"attack_b" else (&"attack_a" if clip in [&"attack_a", &"throw"] else (&"stagger" if clip in [&"vent", &"roar", &"stagger"] else &"")), t, c)
	p[&"head"] = (p[&"head"] as Vector3) * 0.5
	if clip == &"charge":
		p[&"chest"] = Vector3(-26, 0, sin(_clock * 60) * 1.5)
		p[&"arm_r"] = Vector3(76, 0, 0)

func _fall_degrees() -> float:
	return 84.0

func _lying_height() -> float:
	return 0.5
