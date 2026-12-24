extends PlaceholderRig
# A dead miner in Halden overalls, worn by the thing on its back and skull.

func _build() -> void:
	gait = 1.5
	clips[&"attack_a"] = [1.0, 0.45]
	clips[&"attack_b"] = [1.2, 0.55]
	miner(Build.paint("8a4f1d", 0.0, 0.85), Build.paint("9c8f82", 0.0, 0.55), 1.0)
	# The parasite.
	var flesh := Build.paint("5c2420", 0.0, 0.3)
	var sac := own_glow("ffa033", 1.6)
	var head: Node3D = joints[&"head"]
	Build.part(head, Build.ball(Vector3(0.27, 0.24, 0.3)), flesh, Vector3(0, 0.15, 0.03))
	for i in 5:
		var a := i * 1.3
		Build.part(head, Build.tube(0.004, 0.02, 0.22, 6), flesh, Vector3(cos(a) * 0.1, 0.05, -0.05 + sin(a) * 0.07), Vector3(20 * sin(a), 0, -24 * cos(a)))
	Build.part(head, Build.ball(Vector3(0.1, 0.09, 0.06)), sac, Vector3(0.03, 0.16, -0.12))
	Build.part(head, Build.ball(Vector3(0.05, 0.05, 0.04)), sac, Vector3(-0.06, 0.12, -0.12))
	var chest: Node3D = joints[&"chest"]
	var lump := add_joint(&"lump", &"chest", Vector3(0, 0.22, 0.17))
	Build.part(lump, Build.ball(Vector3(0.32, 0.46, 0.26)), flesh)
	for i in 4:
		Build.part(lump, Build.ball(Vector3.ONE * (0.13 - i * 0.018)), sac, Vector3(-0.05 + (i % 2) * 0.1, 0.14 - i * 0.09, 0.09))
	for x: float in [-1.0, 1.0]:
		for i in 3:
			Build.part(chest, Build.tube(0.008, 0.024, 0.3, 6), flesh, Vector3(x * 0.16, 0.12 + i * 0.1, 0.03), Vector3(70, x * 40, 0))
	box(&"hips", Vector3(0, 0.12, 0), Vector3(0.24, 0.72, 0), &"body", 1.0)
	box(&"hips", Vector3(0, -0.45, 0), Vector3(0.2, 0.8, 0), &"legs", 0.75)
	box(&"head", Vector3(0, 0.14, 0.0), Vector3(0.17, 0, 0), &"head", 2.5)
	box(&"lump", Vector3(0, 0, 0.05), Vector3(0.2, 0, 0), &"parasite", 2.5)
	box(&"arm_l", Vector3(0, -0.26, 0), Vector3(0.1, 0.56, 0), &"arm_l", 0.75)
	box(&"arm_r", Vector3(0, -0.26, 0), Vector3(0.1, 0.56, 0), &"arm_r", 0.75)

func miner(cloth: Material, skin: Material, bulk: float) -> void:
	var boot := Build.paint("1d1a17", 0.0, 0.7)
	var strap := Build.paint("b9bfae", 0.0, 0.5)
	_root.position.y = 0.94
	var hips := add_joint(&"hips", &"root", Vector3.ZERO)
	Build.part(hips, Build.block(Vector3(0.32 * bulk, 0.2, 0.2 * bulk), 0.05), cloth)
	var chest := add_joint(&"chest", &"hips", Vector3(0, 0.12, 0))
	Build.part(chest, Build.block(Vector3(0.38 * bulk, 0.44, 0.23 * bulk), 0.07), cloth, Vector3(0, 0.2, 0))
	Build.part(chest, Build.block(Vector3(0.392 * bulk, 0.035, 0.242 * bulk), 0.01), strap, Vector3(0, 0.12, 0))
	var head := add_joint(&"head", &"chest", Vector3(0, 0.44, -0.03))
	Build.part(head, Build.tube(0.05, 0.06, 0.1), skin, Vector3(0, 0.02, 0))
	Build.part(head, Build.ball(Vector3(0.19, 0.24, 0.22)), skin, Vector3(0, 0.13, -0.02))
	for x: float in [-1.0, 1.0]:
		var side := "l" if x < 0 else "r"
		var arm := add_joint(StringName("arm_" + side), &"chest", Vector3(x * 0.23 * bulk, 0.36, 0), Vector3(0, 0, x * 7))
		Build.part(arm, Build.tube(0.055 * bulk, 0.045 * bulk, 0.32), cloth, Vector3(0, -0.15, 0))
		var fore := add_joint(StringName("fore_" + side), StringName("arm_" + side), Vector3(0, -0.3, 0), Vector3(18, 0, 0))
		Build.part(fore, Build.tube(0.044, 0.034, 0.28), cloth if x < 0 else skin, Vector3(0, -0.13, 0))
		Build.part(fore, Build.block(Vector3(0.07, 0.12, 0.05), 0.02), skin, Vector3(0, -0.32, 0))
		for f in 3:
			Build.part(fore, Build.tube(0.012, 0.004, 0.12, 6), skin, Vector3(-0.024 + f * 0.024, -0.42, -0.01), Vector3(14, 0, 0))
		var leg := add_joint(StringName("leg_" + side), &"hips", Vector3(x * 0.1 * bulk, -0.08, 0))
		Build.part(leg, Build.tube(0.085 * bulk, 0.065 * bulk, 0.42), cloth, Vector3(0, -0.2, 0))
		var shin := add_joint(StringName("shin_" + side), StringName("leg_" + side), Vector3(0, -0.41, 0))
		Build.part(shin, Build.tube(0.062, 0.052, 0.38), cloth, Vector3(0, -0.18, 0))
		Build.part(shin, Build.block(Vector3(0.1, 0.1, 0.25), 0.03), boot, Vector3(0, -0.4, -0.04))

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	var move := minf(run * 2.2, 1.0)
	var fast := smoothstep(0.45, 0.9, run)
	var sway := sin(_clock * 1.3)
	# One foot drags at a walk; at a run it all comes loose.
	p[&"leg_l"] = Vector3(sin(s) * lerpf(24, 50, fast) * move, 0, 0)
	p[&"leg_r"] = Vector3(-sin(s) * lerpf(15, 50, fast) * move, 0, 0)
	p[&"shin_l"] = Vector3(-maxf(cos(s), 0.0) * lerpf(28, 78, fast) * move - 6, 0, 0)
	p[&"shin_r"] = Vector3(-maxf(-cos(s), 0.0) * lerpf(10, 78, fast) * move - 12, 0, 0)
	p[&"hips"] = Vector3(-6 - 16 * fast, sin(s) * 8 * move, sin(s) * 5 * move)
	p[&"chest"] = Vector3(-12 - 14 * fast + sway * 2, -sin(s) * 10 * move, 6 + sway * 3)
	p[&"head"] = Vector3(14 + 14 * fast, sin(_clock * 0.7) * 14 * (1.0 - fast), -14 + sway * 5)
	p[&"arm_l"] = Vector3(lerpf(8, 62, fast) + sin(s + PI) * 16 * move, 0, -4)
	p[&"arm_r"] = Vector3(lerpf(20, 74, fast) + sin(s) * 16 * move, 0, 8)
	p[&"fore_l"] = Vector3(18 + 20 * fast, 0, 0)
	p[&"fore_r"] = Vector3(30 + 14 * fast, 0, 0)
	p[&"root_at"] = Vector3(0, -0.03 - absf(cos(s)) * 0.05 * move, 0)
	match clip:
		&"attack_a":
			var b := blow(t, c)
			var up := maxf(-b, 0.0)
			var hit := maxf(b, 0.0)
			p[&"arm_r"] = Vector3(20 + 135 * up + 55 * hit, -30 * hit, 40 * up - 34 * hit)
			p[&"fore_r"] = Vector3(20 + 55 * up, 0, 0)
			p[&"chest"] = Vector3(-6 + 16 * up - 30 * hit, -36 * up + 40 * hit, 0)
			p[&"hips"] = Vector3(-8 * hit, -10 * up + 14 * hit, 0)
		&"attack_b":
			var b := blow(t, c)
			var up := maxf(-b, 0.0)
			var hit := maxf(b, 0.0)
			for side: String in ["l", "r"]:
				p[StringName("arm_" + side)] = Vector3(30 + 125 * up + 62 * hit, 0, 0)
				p[StringName("fore_" + side)] = Vector3(34 * up + 10, 0, 0)
			p[&"chest"] = Vector3(24 * up - 42 * hit, 0, 0)
			p[&"head"] = Vector3(-24 * up + 34 * hit, 0, 0)
		&"alert":
			var b := bell(t, 0.0, 1.0, 0.18)
			p[&"head"] = Vector3(40 * b, sin(_clock * 40) * 10 * b, 0)
			p[&"chest"] = Vector3(18 * b, 0, 0)
			p[&"arm_l"] = Vector3(-20 * b, 0, -30 * b)
			p[&"arm_r"] = Vector3(-20 * b, 0, 30 * b)
		&"stagger", &"hit":
			var b := bell(t, 0.0, 1.0, 0.14)
			p[&"chest"] = Vector3(38 * b, sin(_clock * 12) * 14 * b, 12 * b)
			p[&"head"] = Vector3(36 * b, 0, 24 * b)
			p[&"arm_l"] = Vector3(-34 * b, 0, -46 * b)
			p[&"arm_r"] = Vector3(-22 * b, 0, 52 * b)
			p[&"hips"] = Vector3(12 * b, 0, 0)
			p[&"root_at"] = Vector3(0, -0.12 * b, 0)
		&"spawn":
			var b := 1.0 - smoothstep(0.1, 0.95, t)
			p[&"root_at"] = Vector3(0, -0.62 * b, 0)
			p[&"chest"] = Vector3(-70 * b, 0, 10 * b)
			p[&"leg_l"] = Vector3(80 * b, 0, 0)
			p[&"leg_r"] = Vector3(60 * b, 0, 0)
			p[&"shin_l"] = Vector3(-120 * b, 0, 0)
			p[&"shin_r"] = Vector3(-120 * b, 0, 0)
