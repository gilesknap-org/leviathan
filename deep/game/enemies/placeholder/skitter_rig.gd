extends PlaceholderRig
# A dog-sized tick: slung abdomen, six hooked legs, split jaw, amber eye cluster.

func _build() -> void:
	gait = 0.75
	clips[&"leap"] = [0.95, 0.5]
	clips[&"attack_a"] = [0.7, 0.32]
	var shell := Build.paint("3a2a26", 0.1, 0.42)
	var under := Build.paint("7a4438", 0.0, 0.35)
	var claw := Build.paint("17110f", 0.2, 0.35)
	var eye := own_glow("ff9a2e", 2.5)
	_root.position.y = 0.36
	var torso := add_joint(&"torso", &"root", Vector3.ZERO)
	Build.part(torso, Build.ball(Vector3(0.34, 0.24, 0.42)), shell, Vector3(0, 0.02, -0.08))
	var tail := add_joint(&"tail", &"torso", Vector3(0, 0.04, 0.1), Vector3(14, 0, 0))
	Build.part(tail, Build.ball(Vector3(0.44, 0.36, 0.56)), under, Vector3(0, 0.05, 0.22))
	for i in 4:
		Build.part(tail, Build.ball(Vector3(0.4 - i * 0.05, 0.1, 0.17)), shell, Vector3(0, 0.2 - i * i * 0.012, 0.07 + i * 0.12), Vector3(-10 + i * 16, 0, 0))
	var head := add_joint(&"head", &"torso", Vector3(0, 0.02, -0.28))
	Build.part(head, Build.ball(Vector3(0.2, 0.15, 0.2)), shell, Vector3(0, 0, -0.03))
	for x: float in [-1.0, 1.0]:
		for k in 2:
			Build.part(head, Build.ball(Vector3.ONE * (0.045 - k * 0.012), 8), eye, Vector3(x * (0.05 + k * 0.035), 0.045 - k * 0.012, -0.1 + k * 0.025))
		var jaw := add_joint(&"jaw_l" if x < 0 else &"jaw_r", &"head", Vector3(x * 0.05, -0.03, -0.1), Vector3(0, x * -12, 0))
		Build.part(jaw, Build.tube(0.006, 0.026, 0.17, 7), claw, Vector3(x * -0.01, 0, -0.08), Vector3(-90, 0, x * 14))
	var k := 0
	for z: float in [-0.17, 0.0, 0.15]:
		for x: float in [-1.0, 1.0]:
			var hip := add_joint(StringName("hip%d" % k), &"torso", Vector3(x * 0.13, 0.0, z), Vector3(0, x * (z * -170.0), x * 28))
			Build.part(hip, Build.tube(0.022, 0.036, 0.3, 8), shell, Vector3(x * 0.15, 0.0, 0), Vector3(0, 0, x * -90))
			var knee := add_joint(StringName("knee%d" % k), StringName("hip%d" % k), Vector3(x * 0.3, 0.0, 0), Vector3(0, 0, x * -112))
			Build.part(knee, Build.tube(0.005, 0.026, 0.5, 8), claw, Vector3(x * 0.24, 0, 0), Vector3(0, 0, x * -90))
			k += 1
	box(&"torso", Vector3(0, 0.02, 0.05), Vector3(0.27, 0, 0), &"body", 1.0)
	box(&"head", Vector3(0, 0, -0.04), Vector3(0.14, 0, 0), &"head", 1.9)

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	var stir := sin(_clock * 2.1)
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		var tripod := s + (PI if k in [0, 3, 4] else 0.0)
		var swing := cos(tripod) * 30.0 * minf(run * 2.0, 1.0)
		var lift := maxf(sin(tripod), 0.0) * 26.0 * minf(run * 2.0, 1.0)
		p[StringName("hip%d" % k)] = Vector3(0, swing * side, lift * side + stir * 1.5 * side)
		p[StringName("knee%d" % k)] = Vector3(0, 0, lift * -0.6 * side)
	p[&"tail"] = Vector3(sin(s * 2.0) * 4.0 * run + stir * 2.0, sin(s) * 7.0 * run, 0)
	p[&"head"] = Vector3(stir * 3.0, sin(_clock * 0.9) * 10.0 * (1.0 - run), 0)
	p[&"root_at"] = Vector3(0, absf(sin(s)) * 0.03 * run, 0)
	var open := 0.0
	match clip:
		&"leap":
			# Sinks and shivers, then throws itself.
			var crouch := bell(t, 0.0, c, 0.12)
			p[&"root_at"] = Vector3(sin(_clock * 70.0) * 0.012 * crouch, -0.17 * crouch, 0.1 * crouch)
			p[&"torso"] = Vector3(20.0 * crouch - 18.0 * bell(t, c, 1.0, 0.1), 0, 0)
			open = 45.0 * crouch + 40.0 * bell(t, c, 1.0, 0.1)
			for k in 6:
				var side := -1.0 if k % 2 == 0 else 1.0
				p[StringName("hip%d" % k)] = Vector3(0, 0, (26.0 * crouch - 26.0 * bell(t, c, 1.0)) * side)
		&"attack_a":
			var b := blow(t, c)
			p[&"torso"] = Vector3(-14.0 * b, 0, 0)
			p[&"head"] = Vector3(-18.0 * b, 0, 0)
			open = 44.0 * maxf(-b, 0.0)
		&"alert", &"spawn":
			p[&"torso"] = Vector3(26.0 * bell(t, 0.0, 1.0, 0.2), 0, 0)
			open = 38.0 * bell(t, 0.0, 1.0, 0.2)
		&"stagger", &"hit":
			var b := bell(t, 0.0, 1.0, 0.12)
			p[&"torso"] = Vector3(18 * b, 0, sin(_clock * 26.0) * 16.0 * b)
			p[&"root_at"] = Vector3(0, -0.1 * b, 0)
	p[&"jaw_l"] = Vector3(0, open + 6.0 + stir * 4.0, 0)
	p[&"jaw_r"] = Vector3(0, -open - 6.0 - stir * 4.0, 0)

func _fall_degrees() -> float:
	return 170.0

func _lying_height() -> float:
	return 0.2
