class_name FpParts
# Stand-in first-person models, built and posed in code until the real ones arrive.

static func build(m: FpModel, id: StringName) -> void:
	match id:
		&"rivet_gun": _rivet_gun(m)
		&"breacher": _breacher(m)
		&"arc_lance": _arc_lance(m)
		&"spanner": _spanner(m)
		_: _glove(m, m, Vector3(0, 0, 0), Vector3.ZERO)

static func _glove(m: FpModel, parent: Node3D, at: Vector3, turn: Vector3, key := "") -> Node3D:
	var hand := Build.joint(parent, "hand", at, turn)
	var cloth := Build.paint("3b4238", 0.0, 0.95)
	var leather := Build.paint("4a3423", 0.0, 0.8)
	Build.part(hand, Build.tube(0.043, 0.058, 0.34), cloth, Vector3(0, 0, 0.23), Vector3(90, 0, 0))
	Build.part(hand, Build.tube(0.05, 0.052, 0.07), leather, Vector3(0, 0, 0.06), Vector3(90, 0, 0))
	Build.part(hand, Build.block(Vector3(0.085, 0.05, 0.1), 0.02), leather, Vector3(0, 0, -0.01))
	for i in 4:
		Build.part(hand, Build.block(Vector3(0.019, 0.035, 0.06), 0.008), leather, Vector3(-0.031 + i * 0.021, -0.022, -0.068), Vector3(38, 0, 0))
	Build.part(hand, Build.block(Vector3(0.022, 0.026, 0.065), 0.008), leather, Vector3(-0.05, 0.008, -0.04), Vector3(10, -30, 0))
	if key:
		m.parts[key] = hand
	return hand

static func _rivet_gun(m: FpModel) -> void:
	var amber := Build.paint("b5761f", 0.25, 0.55)
	var steel := Build.paint("5d6468", 0.9, 0.38)
	var dark := Build.paint("1c1f22", 0.6, 0.5)
	var brass := Build.paint("b08a45", 1.0, 0.3)
	Build.part(m, Build.block(Vector3(0.075, 0.095, 0.3), 0.012), amber, Vector3(0, 0, -0.1))
	Build.part(m, Build.block(Vector3(0.06, 0.03, 0.2), 0.008), dark, Vector3(0, 0.055, -0.1))
	var slide := Build.joint(m, "slide", Vector3(0, 0.02, -0.28))
	m.parts["slide"] = slide
	Build.part(slide, Build.tube(0.026, 0.03, 0.2), steel, Vector3(0, 0, -0.06), Vector3(-90, 0, 0))
	Build.part(slide, Build.tube(0.036, 0.036, 0.05), dark, Vector3(0, 0, -0.15), Vector3(-90, 0, 0))
	Build.part(m, Build.tube(0.03, 0.03, 0.22), brass, Vector3(0, -0.055, -0.22), Vector3(-90, 0, 0))
	Build.part(m, Build.ball(Vector3.ONE * 0.06), brass, Vector3(0, -0.055, -0.33))
	var mag := Build.joint(m, "mag", Vector3(0, -0.1, -0.03), Vector3(8, 0, 0))
	m.parts["mag"] = mag
	Build.part(mag, Build.block(Vector3(0.042, 0.16, 0.055), 0.008), steel, Vector3(0, -0.03, 0))
	for i in 4:
		Build.part(mag, Build.tube(0.008, 0.008, 0.045, 8), brass, Vector3(0.022, -0.08 + i * 0.03, 0), Vector3(90, 0, 0))
	Build.part(m, Build.block(Vector3(0.04, 0.13, 0.055), 0.012), dark, Vector3(0, -0.09, 0.055), Vector3(-14, 0, 0))
	Build.part(m, Build.tube(0.022, 0.022, 0.012), Build.paint("dfe6dc", 0.0, 0.3, 0.6), Vector3(-0.035, 0.03, 0.045), Vector3(90, 0, 0))
	Build.part(m, Build.block(Vector3(0.006, 0.02, 0.006), 0.001), Build.paint("ffb347", 0.0, 0.5, 2.0), Vector3(0, 0.082, -0.19))
	_glove(m, m, Vector3(0.0, -0.09, 0.09), Vector3(12, 0, 0))
	_glove(m, m, Vector3(-0.055, -0.075, -0.2), Vector3(18, 28, 25), "left")
	m.muzzle = Build.joint(m, "muzzle", Vector3(0, 0.02, -0.47))

static func _breacher(m: FpModel) -> void:
	var steel := Build.paint("4a4f54", 0.95, 0.32)
	var wood := Build.paint("5b3a20", 0.0, 0.6)
	var red := Build.paint("8c2f22", 0.2, 0.6)
	Build.part(m, Build.block(Vector3(0.1, 0.11, 0.2), 0.016), red, Vector3(0, -0.005, 0.0))
	var barrels := Build.joint(m, "barrels", Vector3(0, 0.0, -0.09))
	m.parts["barrels"] = barrels
	for x: float in [-0.032, 0.032]:
		Build.part(barrels, Build.tube(0.031, 0.034, 0.48), steel, Vector3(x, 0.022, -0.24), Vector3(-90, 0, 0))
		Build.part(barrels, Build.tube(0.023, 0.023, 0.01), Build.paint("050505", 0.0, 1.0), Vector3(x, 0.022, -0.481), Vector3(-90, 0, 0))
		var shell := Build.joint(barrels, "shell", Vector3(x, 0.022, 0.0))
		m.parts["shell_l" if x < 0 else "shell_r"] = shell
		Build.part(shell, Build.tube(0.021, 0.021, 0.07), Build.paint("a03a22", 0.0, 0.6), Vector3.ZERO, Vector3(90, 0, 0))
		Build.part(shell, Build.tube(0.023, 0.023, 0.015), Build.paint("b08a45", 1.0, 0.3), Vector3(0, 0, 0.04), Vector3(90, 0, 0))
	Build.part(barrels, Build.block(Vector3(0.13, 0.03, 0.05), 0.008), steel, Vector3(0, 0.022, -0.43))
	Build.part(barrels, Build.block(Vector3(0.09, 0.055, 0.18), 0.02), wood, Vector3(0, -0.03, -0.2))
	Build.part(m, Build.block(Vector3(0.055, 0.08, 0.26), 0.02), wood, Vector3(0, -0.06, 0.2), Vector3(18, 0, 0))
	_glove(m, m, Vector3(0.0, -0.085, 0.13), Vector3(16, 0, 0))
	_glove(m, barrels, Vector3(-0.045, -0.055, -0.2), Vector3(22, 30, 30), "left")
	m.muzzle = Build.joint(m, "muzzle", Vector3(0, 0.022, -0.6))

static func _arc_lance(m: FpModel) -> void:
	var white := Build.paint("9aa19c", 0.2, 0.5)
	var copper := Build.paint("b5653a", 1.0, 0.3)
	var dark := Build.paint("202428", 0.7, 0.5)
	Build.part(m, Build.block(Vector3(0.1, 0.12, 0.28), 0.02), white, Vector3(0, 0, 0.0))
	Build.part(m, Build.block(Vector3(0.07, 0.05, 0.16), 0.01), dark, Vector3(0, 0.08, 0.02))
	Build.part(m, Build.tube(0.028, 0.04, 0.42), dark, Vector3(0, 0, -0.33), Vector3(-90, 0, 0))
	for i in 7:
		Build.part(m, Build.tube(0.046, 0.046, 0.016), copper, Vector3(0, 0, -0.18 - i * 0.045), Vector3(-90, 0, 0))
	var tines := Build.joint(m, "tines", Vector3(0, 0, -0.53))
	m.parts["tines"] = tines
	for i in 3:
		var a := i * TAU / 3 + PI / 2
		Build.part(tines, Build.block(Vector3(0.012, 0.012, 0.16), 0.003), copper, Vector3(cos(a) * 0.042, sin(a) * 0.042, -0.07), Vector3(sin(a) * -9, cos(a) * -9 * -1, 0))
	var core := Build.part(tines, Build.ball(Vector3.ONE * 0.04), Build.paint("8ecbff", 0.0, 0.3, 4.0), Vector3(0, 0, -0.02))
	m.parts["core"] = core
	Build.part(m, Build.block(Vector3(0.04, 0.13, 0.05), 0.012), dark, Vector3(0, -0.11, 0.07), Vector3(-14, 0, 0))
	_glove(m, m, Vector3(0.0, -0.1, 0.11), Vector3(12, 0, 0))
	_glove(m, m, Vector3(-0.045, -0.06, -0.2), Vector3(18, 28, 25), "left")
	m.muzzle = Build.joint(m, "muzzle", Vector3(0, 0, -0.68))

static func _spanner(m: FpModel) -> void:
	var chrome := Build.paint("8f9599", 1.0, 0.26)
	var tool := Build.joint(m, "tool", Vector3(0, 0, -0.03), Vector3(58, 0, 12))
	m.parts["tool"] = tool
	Build.part(tool, Build.block(Vector3(0.024, 0.032, 0.44), 0.008), chrome, Vector3(0, 0, -0.17))
	Build.part(tool, Build.block(Vector3(0.03, 0.075, 0.07), 0.01), chrome, Vector3(0, 0, -0.41))
	for y: float in [-0.036, 0.036]:
		Build.part(tool, Build.block(Vector3(0.028, 0.028, 0.075), 0.008), chrome, Vector3(0, y, -0.47), Vector3(-10 * signf(y), 0, 0))
	Build.part(tool, Build.block(Vector3(0.034, 0.042, 0.13), 0.01), Build.paint("a03a22", 0.0, 0.8), Vector3(0, 0, -0.01))
	_glove(m, m, Vector3(0.0, -0.01, 0.03), Vector3(10, 0, 0))
	m.muzzle = Build.joint(m, "muzzle", Vector3(0, 0.3, -0.3))

## Bell-shaped 0..1..0 between two points of the clip.
static func _between(t: float, a: float, b: float, soft := 0.08) -> float:
	return smoothstep(a, a + soft, t) * (1.0 - smoothstep(b - soft, b, t))

static func pose(m: FpModel, clip: StringName, t: float) -> void:
	match [m.id, clip]:
		[&"rivet_gun", &"fire"]:
			m.shift("slide", Vector3(0, 0, 0.055 * _between(t, 0.0, 0.6, 0.15)))
		[&"rivet_gun", &"reload"]:
			var out := _between(t, 0.12, 0.62, 0.12)
			m.shift("mag", Vector3(0, -0.34 * out, 0.05 * out), Vector3(-20 * out, 0, 0))
			m.shift("left", Vector3(0.03, -0.32, 0.18) * out)
			m.shift("slide", Vector3(0, 0, 0.05 * _between(t, 0.72, 0.86, 0.05)))
		[&"breacher", &"fire"]:
			m.shift("barrels", Vector3(0, 0, 0.03 * _between(t, 0.0, 0.7, 0.2)))
		[&"breacher", &"reload"]:
			var open := _between(t, 0.06, 0.86, 0.1)
			m.shift("barrels", Vector3.ZERO, Vector3(-38 * open, 0, 0))
			for side: String in ["shell_l", "shell_r"]:
				var stage := 0.45 if side == "shell_l" else 0.66
				var away := _between(t, 0.14, stage, 0.07)
				m.shift(side, Vector3(0, -0.05, 0.32) * away)
				(m.parts[side] as Node3D).visible = t < 0.2 or t > stage - 0.12
		[&"arc_lance", &"fire"], [&"arc_lance", &"vent"]:
			m.shift("tines", Vector3(0, 0, 0.03 * sin(t * PI)), Vector3(0, 0, 220.0 * t))
