extends "res://enemies/placeholder/host_rig.gd"
# A miner swollen round a glowing sac, throat split into a spout.

func _build() -> void:
	gait = 1.0
	clips[&"spit"] = [1.5, 0.95]
	clips[&"attack_a"] = [1.1, 0.5]
	miner(Build.paint("5f6238", 0.0, 0.8), Build.paint("a39a78", 0.0, 0.4), 1.25)
	_root.position.y = 0.84
	var flesh := Build.paint("7a6a3a", 0.0, 0.3)
	var sac := own_glow("c8f53c", 1.3)
	var chest: Node3D = joints[&"chest"]
	var belly := add_joint(&"belly", &"chest", Vector3(0, 0.08, -0.12))
	Build.part(belly, Build.ball(Vector3(0.72, 0.68, 0.6)), flesh)
	Build.part(belly, Build.ball(Vector3(0.5, 0.46, 0.3)), sac, Vector3(0, 0.0, -0.2))
	Build.part(chest, Build.ball(Vector3(0.6, 0.5, 0.42)), flesh, Vector3(0, 0.3, 0.12))
	var head: Node3D = joints[&"head"]
	for i in 5:
		var a := i * TAU / 5.0
		Build.part(head, Build.tube(0.008, 0.045, 0.26, 7), flesh, Vector3(cos(a) * 0.08, 0.12 + sin(a) * 0.08, -0.2), Vector3(-90 + sin(a) * 24, 0, cos(a) * -24))
	Build.part(head, Build.ball(Vector3(0.12, 0.12, 0.08)), sac, Vector3(0, 0.12, -0.13))
	box(&"hips", Vector3(0, 0.1, 0), Vector3(0.34, 0.8, 0), &"body", 1.0)
	box(&"hips", Vector3(0, -0.42, 0), Vector3(0.24, 0.7, 0), &"legs", 0.75)
	box(&"belly", Vector3(0, 0, -0.08), Vector3(0.36, 0, 0), &"sac", 2.0)
	box(&"head", Vector3(0, 0.12, -0.05), Vector3(0.18, 0, 0), &"head", 2.0)

func _pose(p: Dictionary, s: float, run: float, clip: StringName, t: float, c: float) -> void:
	super(p, s, run * 0.6, &"" if clip == &"spit" else clip, t, c)
	if clip == &"spit":
		var up := bell(t, 0.0, c, 0.2)
		var out := bell(t, c - 0.04, 1.0, 0.08)
		p[&"chest"] = Vector3(34 * up - 34 * out, 0, 0)
		p[&"head"] = Vector3(30 * up - 34 * out, sin(_clock * 45) * 5 * up, 0)
		p[&"arm_l"] = Vector3(-30 * up, 0, -40 * up)
		p[&"arm_r"] = Vector3(-30 * up, 0, 40 * up)
		(joints[&"belly"] as Node3D).scale = Vector3.ONE * (1.0 + 0.32 * up)
	else:
		(joints[&"belly"] as Node3D).scale = Vector3.ONE * (1.0 + sin(_clock * 1.7) * 0.03)
