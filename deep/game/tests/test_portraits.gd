extends Node

# All copies should use the same imported materials and still have independent
# expression weights. A new face must never change the original recording.
func run() -> Array[String]:
	var bad: Array[String] = []
	for who: String in ["olwen", "kit", "lamb", "dobbs", "anselm"]:
		var source := load(SurvivorBody.model_path(who)) as PackedScene
		var model := source.instantiate()
		var other := source.instantiate()
		add_child(model)
		add_child(other)
		var face := model.find_child(who + "_head", true, false) as MeshInstance3D
		var copy := other.find_child(who + "_head", true, false) as MeshInstance3D
		var skin := face.get_active_material(0) as ShaderMaterial
		if not skin or not skin.get_shader_parameter(&"anatomy") or skin != copy.get_active_material(0):
			bad.append(who + " face map missing or duplicated")
		var lips := Lips.give(model, who)
		var blink := face.find_blend_shape_by_name(&"blink_l")
		var eye := face.find_blend_shape_by_name(&"eyes_wide")
		face.set_blend_shape_value(blink, 0.0)
		lips._over()
		if face.get_blend_shape_value(blink) < 0.01:
			bad.append(who + " eyelids did not settle")
		face.set_blend_shape_value(blink, 1.0)
		lips._over()
		if face.get_blend_shape_value(blink) < 0.99 or copy.get_blend_shape_value(blink) > 0.9:
			bad.append(who + " blink lost or coupled to second actor")
		face.set_blend_shape_value(blink, 0.0)
		face.set_blend_shape_value(eye, 1.0)
		lips._over()
		if face.get_blend_shape_value(blink) > 0.01:
			bad.append(who + " startle was overridden")
		var motion := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SurvivorBody.model_path(who).get_basename() + ".json"))
		for key in info:
			if info[key] is Dictionary and info[key].has("length"):
				if not motion.has_animation(key) or absf(motion.get_animation(key).length - float(info[key].length)) > 0.04:
					bad.append(who + " changed clip " + key)
		model.free()
		other.free()
	return bad
