class_name Cake extends Node3D
# A cake made of peas and determination. It leans.

func _ready() -> void:
	Build.part(self, Build.tube(0.17, 0.17, 0.012, 36), Build.paint("cfc6b0", 0.0, 0.2), Vector3(0, 0.006, 0))
	var lean := Build.joint(self, "lean", Vector3(0, 0.012, 0), Vector3(0, 0, 3))
	Build.part(lean, Build.tube(0.13, 0.14, 0.07, 36), Build.paint("8aa05a", 0.0, 0.85), Vector3(0, 0.035, 0))
	Build.part(lean, Build.tube(0.135, 0.13, 0.02, 36), Build.paint("e9e2c8", 0.0, 0.5), Vector3(0, 0.078, 0))
	Build.part(lean, Build.tube(0.105, 0.12, 0.06, 36), Build.paint("8aa05a", 0.0, 0.85), Vector3(0.008, 0.115, 0))
	Build.part(lean, Build.tube(0.11, 0.105, 0.018, 36), Build.paint("e9e2c8", 0.0, 0.5), Vector3(0.008, 0.152, 0))
	for i in 12:
		var a := TAU * i / 12.0
		Build.part(lean, Build.ball(Vector3.ONE * 0.016), Build.paint("98a83e", 0.0, 0.3), Vector3(cos(a) * 0.095 + 0.008, 0.166, sin(a) * 0.095))
	for i in 3:
		var at := Vector3((i - 1) * 0.045 + 0.008, 0.185, (i % 2) * 0.03 - 0.01)
		Build.part(lean, Build.tube(0.004, 0.004, 0.05, 8), Build.paint(["b5442f", "e8dcc0", "2f6a62"][i], 0.0, 0.5), at)
		Build.part(lean, Build.ball(Vector3(0.009, 0.02, 0.009)), Build.paint("ffb040", 0.0, 0.5, 6.0), at + Vector3(0, 0.036, 0))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffab50")
	glow.light_energy = 0.5
	glow.omni_range = 1.2
	glow.position.y = 0.3
	add_child(glow)
