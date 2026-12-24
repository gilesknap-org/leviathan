extends PlaceholderRig
# A mountain of plate and sac with two scything limbs.

func _build() -> void:
	clips[&"attack_a"] = [1.8, 0.95]
	clips[&"attack_b"] = [2.0, 1.15]
	clips[&"spit"] = [1.8, 1.1]
	clips[&"climb"] = [3.0, 0.0]
	clips[&"roar"] = [2.0, 0.0]
	var shell := Build.paint("2e2220", 0.15, 0.4)
	var flesh := Build.paint("6e3028", 0.0, 0.3)
	var bone := Build.paint("b9a88c", 0.0, 0.45)
	var sac := own_glow("ff9a2e", 1.4)
	var body := add_joint(&"body", &"root", Vector3(0, 1.5, 0))
	Build.part(body, Build.ball(Vector3(3.6, 2.8, 4.2)), flesh, Vector3(0, 0, 0.7))
	for i in 6:
		Build.part(body, Build.ball(Vector3(3.5 - i * 0.3, 0.7, 1.1)), shell, Vector3(0, 1.3 - i * i * 0.05, -0.7 + i * 0.75), Vector3(-14 + i * 13, 0, 0))
	var neck := add_joint(&"neck", &"body", Vector3(0, 1.0, -1.2))
	Build.part(neck, Build.tube(0.5, 0.8, 1.6), shell, Vector3(0, 0.6, -0.2), Vector3(-16, 0, 0))
	var head := add_joint(&"head", &"neck", Vector3(0, 1.4, -0.4))
	Build.part(head, Build.ball(Vector3(0.95, 0.7, 1.3)), shell, Vector3(0, 0, -0.3))
	for x: float in [-1.0, 1.0]:
		for k in 3:
			Build.part(head, Build.ball(Vector3.ONE * (0.17 - k * 0.03)), sac, Vector3(x * (0.24 + k * 0.1), 0.16 - k * 0.07, -0.76 + k * 0.12))
		Build.part(head, Build.tube(0.01, 0.1, 0.8, 8), bone, Vector3(x * 0.24, -0.2, -0.95), Vector3(-75, x * 16, 0))
		var side := "l" if x < 0 else "r"
		var arm := add_joint(StringName("arm_" + side), &"body", Vector3(x * 1.7, 0.7, -1.0), Vector3(0, 0, x * 30))
		Build.part(arm, Build.tube(0.2, 0.3, 2.6), shell, Vector3(0, 1.2, -0.3), Vector3(-14, 0, 0))
		var blade := add_joint(StringName("blade_" + side), StringName("arm_" + side), Vector3(0, 2.4, -0.6), Vector3(-128, 0, 0))
		Build.part(blade, Build.tube(0.02, 0.26, 3.6, 8), bone, Vector3(0, 1.7, 0))
	var core := add_joint(&"core", &"body", Vector3(0, 0.1, -1.6))
	Build.part(core, Build.ball(Vector3(0.9, 1.1, 0.5)), sac)
	var spots := [Vector3(-1.5, 0.5, 0.0), Vector3(1.5, 0.5, 0.0), Vector3(-1.4, -0.5, -0.9), Vector3(1.4, -0.5, -0.9)]
	for i in 4:
		var s := add_joint(StringName("sac_%d" % (i + 1)), &"body", spots[i])
		Build.part(s, Build.ball(Vector3(0.95, 1.05, 0.95)), sac)
		box(StringName("sac_%d" % (i + 1)), Vector3.ZERO, Vector3(0.6, 0, 0), StringName("sac_%d" % (i + 1)), 1.0)
	box(&"body", Vector3(0, 0, 0.6), Vector3(1.6, 0, 0), &"body", 1.0)
	box(&"head", Vector3(0, 0, -0.4), Vector3(0.6, 0, 0), &"head", 1.8)
	box(&"core", Vector3(0, 0, -0.1), Vector3(0.6, 0, 0), &"core", 2.4)

func _pose(p: Dictionary, _s: float, _run: float, clip: StringName, t: float, c: float) -> void:
	var sway := sin(_clock * 0.9)
	p[&"body"] = Vector3(sway * 2, 0, sin(_clock * 0.6) * 2)
	p[&"neck"] = Vector3(sway * 5, sin(_clock * 0.5) * 12, 0)
	p[&"arm_l"] = Vector3(sway * 5, 0, sin(_clock * 1.1) * 4)
	p[&"arm_r"] = Vector3(-sway * 5, 0, sin(_clock * 1.2) * 4)
	var b := blow(t, c) if clip in [&"attack_a", &"attack_b", &"spit"] else 0.0
	match clip:
		&"attack_a":
			p[&"arm_r"] = Vector3(-60 * maxf(b, 0), 70 * b, -30 * maxf(b, 0) + 30 * maxf(-b, 0))
			p[&"blade_r"] = Vector3(50 * maxf(b, 0), 0, 0)
		&"attack_b":
			for side: String in ["l", "r"]:
				p[StringName("arm_" + side)] = Vector3(-74 * maxf(b, 0) + 28 * maxf(-b, 0), 0, 0)
				p[StringName("blade_" + side)] = Vector3(64 * maxf(b, 0), 0, 0)
			p[&"body"] = Vector3(14 * maxf(-b, 0) - 12 * maxf(b, 0), 0, 0)
		&"spit":
			p[&"neck"] = Vector3(34 * maxf(-b, 0) - 34 * maxf(b, 0), 0, 0)
		&"stagger", &"roar", &"alert":
			var r := bell(t, 0.0, 1.0, 0.15)
			p[&"neck"] = Vector3(36 * r, sin(_clock * 20) * 8 * r, 0)
			p[&"arm_l"] = Vector3(0, 0, -30 * r)
			p[&"arm_r"] = Vector3(0, 0, 30 * r)

func _fall_degrees() -> float:
	return 24.0

func _lying_height() -> float:
	return -0.4
