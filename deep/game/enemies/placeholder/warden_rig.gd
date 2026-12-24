extends PlaceholderRig
# Ram-shouldered and pale: a fan of plates before, blue glands behind.

func _build() -> void:
	gait = 2.4
	clips[&"charge"] = [2.0, 1.15]
	clips[&"attack_a"] = [1.4, 0.65]
	clips[&"attack_b"] = [1.6, 0.8]
	var plate := Build.paint("d9d2bd", 0.05, 0.38)
	var hide_ := Build.paint("8f8a7c", 0.0, 0.6)
	var gland := own_glow("6fc4ff", 1.8)
	_root.position.y = 1.15
	var torso := add_joint(&"torso", &"root", Vector3.ZERO)
	Build.part(torso, Build.ball(Vector3(1.0, 0.95, 1.5)), hide_, Vector3(0, 0.1, 0.1))
	for i in 4:
		for x: float in [-1.0, 1.0]:
			Build.part(torso, Build.block(Vector3(0.52, 0.5, 0.09), 0.03), plate, Vector3(x * (0.26 + i * 0.05), 0.42 - i * 0.22, -0.52 + i * 0.05), Vector3(-26 + i * 14, x * -30, x * 10))
	for i in 5:
		Build.part(torso, Build.block(Vector3(0.7 - i * 0.07, 0.07, 0.34), 0.03), plate, Vector3(0, 0.58 - i * i * 0.018, -0.3 + i * 0.24), Vector3(10 - i * 11, 0, 0))
	var glands := add_joint(&"glands", &"torso", Vector3(0, 0.1, 0.78))
	for x: float in [-1.0, 1.0]:
		Build.part(glands, Build.ball(Vector3(0.3, 0.42, 0.24)), gland, Vector3(x * 0.2, 0, 0))
	var head := add_joint(&"head", &"torso", Vector3(0, 0.3, -0.62))
	Build.part(head, Build.block(Vector3(0.56, 0.34, 0.5), 0.09), plate, Vector3(0, 0, -0.14))
	for x: float in [-1.0, 1.0]:
		Build.part(head, Build.tube(0.01, 0.07, 0.6, 8), plate, Vector3(x * 0.3, 0.12, -0.4), Vector3(-70, x * 12, 0))
		Build.part(head, Build.ball(Vector3.ONE * 0.05, 8), gland, Vector3(x * 0.17, -0.04, -0.38))
	var k := 0
	for z: float in [-0.42, 0.55]:
		for x: float in [-1.0, 1.0]:
			var leg := add_joint(StringName("leg%d" % k), &"torso", Vector3(x * 0.42, -0.05, z), Vector3(0, 0, x * 8))
			Build.part(leg, Build.tube(0.17, 0.12, 0.62), hide_, Vector3(0, -0.28, 0))
			var shin := add_joint(StringName("shin%d" % k), StringName("leg%d" % k), Vector3(0, -0.56, 0))
			Build.part(shin, Build.tube(0.11, 0.15, 0.56), plate, Vector3(0, -0.26, 0))
			k += 1
	box(&"torso", Vector3(0, 0.05, 0.05), Vector3(0.62, 0, 0), &"body", 1.0)
	box(&"torso", Vector3(0, -0.6, 0), Vector3(0.45, 1.0, 0), &"legs", 0.8)
	box(&"glands", Vector3.ZERO, Vector3(0.36, 0, 0), &"gland", 2.4)
	box(&"head", Vector3(0, 0, -0.15), Vector3(0.32, 0, 0), &"plate", 1.0)

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	var move := minf(run * 1.6, 1.0)
	for k in 4:
		var phase := s + (0.0 if k in [0, 3] else PI)
		p[StringName("leg%d" % k)] = Vector3(sin(phase) * 32 * move, 0, 0)
		p[StringName("shin%d" % k)] = Vector3(-maxf(cos(phase), 0) * 34 * move, 0, 0)
	p[&"torso"] = Vector3(sin(s * 2) * 4 * move, 0, sin(s) * 4 * move)
	p[&"head"] = Vector3(sin(_clock * 0.9) * 4 - 12 * run, sin(_clock * 0.5) * 10 * (1 - move), 0)
	p[&"root_at"] = Vector3(0, absf(sin(s)) * 0.06 * move, 0)
	match clip:
		&"charge":
			var b := bell(t, 0.0, 1.0, 0.12)
			p[&"torso"] = Vector3(16 * b, 0, sin(_clock * 30) * 2 * b)
			p[&"head"] = Vector3(-34 * b, 0, 0)
			p[&"leg1"] = Vector3(maxf(sin(_clock * 9), 0) * 46 * b, 0, 0)
			p[&"root_at"] = Vector3(0, -0.14 * b, 0.22 * b)
		&"attack_a", &"attack_b":
			var b := blow(t, c)
			var turn := 1.0 if clip == &"attack_a" else 0.2
			p[&"head"] = Vector3(-26 * b if turn < 0.5 else 0.0, 46 * b * turn, 22 * b * turn)
			p[&"torso"] = Vector3(12 * maxf(-b, 0), 26 * b * turn, 0)
			p[&"root_at"] = Vector3(0, 0, -0.35 * b)
		&"stagger", &"hit", &"alert":
			var b := bell(t, 0.0, 1.0, 0.1)
			p[&"torso"] = Vector3(-10 * b, 0, sin(_clock * 5) * 9 * b)
			p[&"head"] = Vector3(-22 * b, sin(_clock * 7) * 24 * b, 12 * b)
			p[&"root_at"] = Vector3(0, -0.28 * b, 0)
