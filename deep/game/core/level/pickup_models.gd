class_name PickupModels
# Models for things to take: real ones when they exist, small built ones otherwise.

const GLOW := {&"rivets": "ffc070", &"shells": "ff8a5a", &"injector": "ffb84a", &"flare": "ff6a3c", &"amber": "ff5a28", &"weapon": "ffd9a0", &"key": "bfe0ff"}

## Our names for things, and the artist's.
const FILES := {&"rivets": "ammo_rivet", &"shells": "ammo_breacher", &"rivet_gun": "rivet", &"arc_lance": "arc", &"tuning_fork": "fork"}

static func make(kind: StringName, item: StringName) -> Node3D:
	var root := Node3D.new()
	var called := String(item if item else kind)
	var names: Array[String] = ["pickup_" + String(FILES.get(StringName(called), called)), called, "pickup_" + called.get_slice("_", 0)]
	if kind != &"key":
		names.append_array(["pickup_" + String(FILES.get(kind, kind)), String(kind)])
	var real := find(names)
	if real:
		root.add_child(real)
		# Larger than life: they are small, and the caves are dark.
		real.scale = Vector3.ONE * 1.4
	else:
		_build(root, kind, item)
	# A small glint, enough to catch the eye across a dark room.
	var light := OmniLight3D.new()
	light.light_color = Color(GLOW.get(kind, "ffffff"))
	light.light_energy = 0.55 if kind != &"amber" else 0.9
	light.omni_range = 1.6
	light.position.y = 0.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.0
	root.add_child(light)
	return root

static func find(names: Array[String]) -> Node3D:
	for n in names:
		var path := "res://models/gear/%s.glb" % n
		if ResourceLoader.exists(path):
			return (load(path) as PackedScene).instantiate()
		# Props come from the kit. Their raw models keep wear and grime as vertex colours, and would show them as paint.
		path = "res://world/kit/%s.res" % n
		if ResourceLoader.exists(path):
			var piece := MeshInstance3D.new()
			piece.mesh = load(path)
			return piece
	return null

static func _build(root: Node3D, kind: StringName, item: StringName) -> void:
	var tin := Build.paint("4c5358", 0.8, 0.45)
	match kind:
		&"rivets":
			Build.part(root, Build.block(Vector3(0.26, 0.13, 0.17), 0.02), Build.paint("a8641c", 0.3, 0.6), Vector3(0, 0.065, 0))
			for i in 6:
				Build.part(root, Build.tube(0.014, 0.014, 0.05, 8), Build.paint("b08a45", 1.0, 0.3), Vector3(-0.09 + i * 0.035, 0.145, sin(i * 2.0) * 0.03))
		&"shells":
			for i in 4:
				Build.part(root, Build.tube(0.024, 0.024, 0.09), Build.paint("a03a22", 0.0, 0.6), Vector3(-0.09 + i * 0.06, 0.055, 0))
				Build.part(root, Build.tube(0.026, 0.026, 0.02), Build.paint("b08a45", 1.0, 0.3), Vector3(-0.09 + i * 0.06, 0.01, 0))
		&"injector":
			Build.part(root, Build.block(Vector3(0.22, 0.07, 0.13), 0.02), Build.paint("d5d8d0", 0.0, 0.5), Vector3(0, 0.035, 0))
			Build.part(root, Build.tube(0.018, 0.018, 0.15), Build.paint("e39a3b", 0.0, 0.3, 2.2), Vector3(0, 0.085, 0), Vector3(0, 0, 90))
		&"flare":
			for i in 2:
				Build.part(root, Build.tube(0.02, 0.02, 0.24), Build.paint("a03224", 0.0, 0.6), Vector3(0, 0.02, i * 0.05), Vector3(0, i * 14, 90))
		&"amber":
			for i in 4:
				Build.part(root, Build.ball(Vector3(0.09, 0.15, 0.08) * (1.0 - i * 0.16), 6), Build.paint("c22a10", 0.0, 0.12, 0.9),
					Vector3(cos(i * 2.2) * 0.05, 0.06, sin(i * 2.2) * 0.05), Vector3(i * 23, i * 50, i * 31))
		&"weapon":
			var gun := FpModel.new()
			gun.setup(item, true)
			gun.scale = Vector3.ONE * 1.5
			gun.position.y = 0.3
			root.add_child(gun)
		_:
			Build.part(root, Build.block(Vector3(0.12, 0.2, 0.07), 0.015), tin, Vector3(0, 0.1, 0))
			Build.part(root, Build.tube(0.03, 0.03, 0.05), Build.paint("bfe0ff", 0.0, 0.3, 1.8), Vector3(0, 0.22, 0))
