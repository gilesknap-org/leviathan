extends Node
# Test every row as the first instance. A previous look must never mask a bad
# measurement, and a new head or sleeve must follow a lost piece of its owner.

const Looks := preload("res://enemies/creature_looks.gd")
const Rig := preload("res://tests/creature_rig.gd")

func run() -> Array[String]:
	var bad: Array[String] = []
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/creature_rigs.json"))
	for id: String in baseline:
		for index in range(-1, Looks.rows(id).size()):
			BodyMap._known.clear()
			var e: Enemy = load("res://enemies/%s.tscn" % id).instantiate()
			e.model.look = index
			add_child(e)
			e.set_physics_process(false)
			var model := e.model
			var key := "%s (%s)" % [id, model.look_name()]
			var actual := Rig.record(model)
			for section: String in ["hits", "doll"]:
				if actual[section] != baseline[id][section]:
					bad.append("%s changed %s" % [key, section])
			if id == "host":
				for part: StringName in [&"arm_r", &"head", &"arm_l"]:
					model.detach(part, Vector3.UP)
					var cover := model.skin_mesh(e.loose_parts.get(part, "missing"))
					if cover and model._pieces(cover).any(func(n: Node3D) -> bool: return n.visible):
						bad.append("%s left part of %s behind" % [key, part])
					model.restore(part)
					if cover and not cover.visible:
						bad.append("%s did not restore %s" % [key, part])
				var actor := Looks.actor(id, model.look_name())
				var player: AnimationPlayer = actor.find_children("*", "AnimationPlayer", true, false)[0]
				for clip: StringName in [&"lie", &"spawn", &"death_a", &"death_b"]:
					if player.get_animation(clip).length != model.length(clip):
						bad.append("%s changed %s in cutscenes" % [key, clip])
				actor.free()
			e.free()
	BodyMap._known.clear()
	return bad
