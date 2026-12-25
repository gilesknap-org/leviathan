extends Node
# Mouths: a track for every voice, as long as the voice; shut again after the line; no harm to a model without a face.

var bad: Array[String] = []

func check(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func run() -> Array[String]:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Lips.TABLE))
	for file in DirAccess.get_files_at("res://audio/voice"):
		if not file.ends_with(".ogg.import") or file.begins_with("ind_"):
			continue  # the Induction's loudspeaker has no face
		var id := file.trim_suffix(".ogg.import")
		check(table.lines.has(id), "%s has no mouth: run tools/voice/lips.py %s" % [id, id])
		var seconds: float = (load("res://audio/voice/%s.ogg" % id) as AudioStream).get_length()
		var frames: int = String(table.lines.get(id, {}).get("mouth", "")).length() / 2
		check(absf(frames / float(table.fps) - seconds) < 0.12, "%s was recorded again: run tools/voice/lips.py %s" % [id, id])
	var plain := MeshInstance3D.new()
	plain.mesh = BoxMesh.new()
	add_child(plain)
	check(Lips.give(plain, &"olwen") == null, "gave a mouth to a box")
	plain.queue_free()
	var who: Node3D = (load("res://models/people/olwen.glb") as PackedScene).instantiate()
	add_child(who)
	(who.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).play(&"talk_a")
	var lips := Lips.give(who, &"olwen")
	check(lips != null and lips == Lips.give(who, &"olwen"), "Olwen has no mouth, or two")
	if lips:
		var face := lips._faces[0]
		var shape := face.find_blend_shape_by_name(&"mouth_open")
		Story.line_started.emit(&"kit_01")
		check(not lips.is_processing(), "Olwen speaks Kit's line")
		Story.line_started.emit(&"olw_10")
		var widest := 0.0
		for i in 60:
			await get_tree().process_frame
			lips._process(0.1)
			lips._over()
			widest = maxf(widest, face.get_blend_shape_value(shape))
			if not lips.is_processing():
				break
		check(widest > 0.4, "the mouth hardly opens: %.2f" % widest)
		check(not lips.is_processing() and face.get_blend_shape_value(shape) == 0.0, "the mouth stays open after the line")
	who.queue_free()
	return bad
