extends "res://tests/balance.gd"
# Hold the original skins in the loader cache for this one headless process.
var donors: Array[PackedScene] = []

func _run() -> void:
	for id in ["host", "skitter"]:
		var original := load("res://tide_donors/%s.glb" % id) as PackedScene
		assert(original != null)
		donors.append(original)
		var path := "res://models/creatures/%s.glb" % id
		original.take_over_path(path)
		assert(load(path) == original)
	print("Mounted original host and skitter")
	await super._run()
