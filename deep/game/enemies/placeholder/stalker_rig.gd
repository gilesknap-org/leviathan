extends PlaceholderRig
# Two and a half metres of grey limb with a blank, split head.

func _build() -> void:
	gait = 2.6
	clips[&"attack_a"] = [1.0, 0.45]
	clips[&"attack_b"] = [1.5, 0.75]
	var skin := Build.paint("6f7274", 0.0, 0.35)
	var dark := Build.paint("33363a", 0.0, 0.4)
	var bone := Build.paint("b8b4a4", 0.0, 0.5)
	_root.position.y = 1.32
	var hips := add_joint(&"hips", &"root", Vector3.ZERO)
	Build.part(hips, Build.ball(Vector3(0.3, 0.26, 0.24)), skin)
	var chest := add_joint(&"chest", &"hips", Vector3(0, 0.08, 0), Vector3(-22, 0, 0))
	Build.part(chest, Build.tube(0.2, 0.1, 0.62), skin, Vector3(0, 0.32, 0))
	for i in 5:
		Build.part(chest, Build.ball(Vector3(0.4 - i * 0.03, 0.035, 0.27)), dark, Vector3(0, 0.56 - i * 0.09, -0.02))
	var head := add_joint(&"head", &"chest", Vector3(0, 0.68, -0.06), Vector3(22, 0, 0))
	Build.part(head, Build.tube(0.05, 0.07, 0.2), skin, Vector3(0, 0.02, 0))
	Build.part(head, Build.ball(Vector3(0.17, 0.22, 0.42)), bone, Vector3(0, 0.15, -0.12))
	var glow_ := own_glow("8fd0ff", 0.6)
	Build.part(head, Build.ball(Vector3(0.05, 0.12, 0.3)), glow_, Vector3(0, 0.1, -0.17))
	for x: float in [-1.0, 1.0]:
		var side := "l" if x < 0 else "r"
		var arm := add_joint(StringName("arm_" + side), &"chest", Vector3(x * 0.22, 0.58, 0), Vector3(20, 0, x * 8))
		Build.part(arm, Build.tube(0.05, 0.035, 0.62), skin, Vector3(0, -0.3, 0))
		var fore := add_joint(StringName("fore_" + side), StringName("arm_" + side), Vector3(0, -0.6, 0), Vector3(34, 0, 0))
		Build.part(fore, Build.tube(0.038, 0.026, 0.6), skin, Vector3(0, -0.28, 0))
		for f in 3:
			Build.part(fore, Build.tube(0.016, 0.002, 0.42, 6), bone, Vector3((f - 1) * 0.035, -0.74, -0.03), Vector3(12, 0, (f - 1) * 6))
		var leg := add_joint(StringName("leg_" + side), &"hips", Vector3(x * 0.12, -0.04, 0), Vector3(26, 0, 0))
		Build.part(leg, Build.tube(0.075, 0.045, 0.62), skin, Vector3(0, -0.3, 0))
		var shin := add_joint(StringName("shin_" + side), StringName("leg_" + side), Vector3(0, -0.6, 0), Vector3(-58, 0, 0))
		Build.part(shin, Build.tube(0.042, 0.03, 0.46), skin, Vector3(0, -0.22, 0))
		var foot := add_joint(StringName("foot_" + side), StringName("shin_" + side), Vector3(0, -0.45, 0), Vector3(50, 0, 0))
		Build.part(foot, Build.tube(0.03, 0.02, 0.4), skin, Vector3(0, -0.18, 0))
	box(&"hips", Vector3(0, 0.3, 0), Vector3(0.24, 1.0, 0), &"body", 1.0)
	box(&"hips", Vector3(0, -0.6, 0), Vector3(0.22, 1.1, 0), &"legs", 0.7)
	box(&"head", Vector3(0, 0.14, -0.1), Vector3(0.19, 0, 0), &"head", 2.0)

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	var move := minf(run * 2.0, 1.0)
	var twitch := pow(maxf(sin(_clock * 0.9), 0.0), 18.0)
	p[&"leg_l"] = Vector3(sin(s) * 44 * move, 0, 0)
	p[&"leg_r"] = Vector3(-sin(s) * 44 * move, 0, 0)
	p[&"shin_l"] = Vector3(-maxf(cos(s), 0) * 44 * move, 0, 0)
	p[&"shin_r"] = Vector3(-maxf(-cos(s), 0) * 44 * move, 0, 0)
	p[&"chest"] = Vector3(-12 - 26 * run, sin(s) * 9 * move, sin(_clock * 0.8) * 3)
	p[&"head"] = Vector3(24 * run, sin(_clock * 1.1) * 30 * (1.0 - run) + twitch * 40, sin(_clock * 0.7) * 16)
	p[&"arm_l"] = Vector3(sin(s + PI) * 34 * move + 4, 0, 0)
	p[&"arm_r"] = Vector3(sin(s) * 34 * move + 4, 0, 0)
	p[&"root_at"] = Vector3(0, sin(_clock * 1.4) * 0.02 - 0.12 * run, 0)
	match clip:
		&"attack_a":
			var b := blow(t, c)
			var up := maxf(-b, 0.0)
			var hit := maxf(b, 0.0)
			p[&"arm_r"] = Vector3(40 * up + 70, 60 * up - 70 * hit, 70 * up - 50 * hit)
			p[&"fore_r"] = Vector3(60 * up, 0, 0)
			p[&"chest"] = Vector3(-14, -44 * up + 50 * hit, 0)
		&"attack_b":
			var b := blow(t, c)
			var up := maxf(-b, 0.0)
			var hit := maxf(b, 0.0)
			p[&"root_at"] = Vector3(0, -0.5 * up, 0.25 * up)
			for side: String in ["l", "r"]:
				p[StringName("arm_" + side)] = Vector3(-60 * up + 120 * hit, 0, 0)
				p[StringName("leg_" + side)] = Vector3(38 * up - 20 * hit, 0, 0)
				p[StringName("shin_" + side)] = Vector3(-50 * up, 0, 0)
			p[&"chest"] = Vector3(-30 * up - 50 * hit, 0, 0)
			p[&"head"] = Vector3(40 * up + 40 * hit, 0, 0)
		&"alert", &"stagger", &"hit":
			var b := bell(t, 0.0, 1.0, 0.16)
			p[&"chest"] = Vector3(44 * b, sin(_clock * 14) * 16 * b, 0)
			p[&"head"] = Vector3(40 * b, sin(_clock * 30) * 12 * b, 0)
			p[&"arm_l"] = Vector3(-30 * b, 0, -50 * b)
			p[&"arm_r"] = Vector3(-30 * b, 0, 50 * b)
