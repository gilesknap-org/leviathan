class_name Scoreboard extends Node3D
# The blackboard. Shows Scores, and changes as they do. Origin at its middle, back at z = 0, facing -Z.

@export var size := Vector2(1.5, 1.05)

var _rows: Array[Label3D] = []

func _ready() -> void:
	Build.part(self, Build.block(Vector3(size.x + 0.08, size.y + 0.08, 0.03), 0.008), Build.paint("6b4a2b", 0.0, 0.6), Vector3(0, 0, -0.015))
	Build.part(self, Build.block(Vector3(size.x, size.y, 0.01), 0.002), Build.paint("1f2a28", 0.0, 0.92), Vector3(0, 0, -0.031))
	Build.part(self, Build.block(Vector3(size.x * 0.8, 0.02, 0.05), 0.005), Build.paint("6b4a2b", 0.0, 0.6), Vector3(0, -size.y * 0.5 - 0.03, -0.045))
	for i in 3:
		Build.part(self, Build.tube(0.006, 0.006, 0.05 - i * 0.012, 8), Build.paint(["e8e4d8", "d98a7a", "e8e4d8"][i], 0.0, 0.95), Vector3(0.2 + i * 0.09, -size.y * 0.5 - 0.014, -0.05), Vector3(0, i * 24, 90))
	_write("TO BEAT", Vector2(0, size.y * 0.5 - 0.1), 74, Color("f0ead8"), HORIZONTAL_ALIGNMENT_CENTER)
	Game.flag_changed.connect(func(flag: StringName, _v: Variant) -> void:
		if String(flag).begins_with("score"):
			refresh())
	refresh()

func _write(text: String, at: Vector2, points: int, color: Color, align: HorizontalAlignment) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Look.font(&"Light", 2)
	l.font_size = points
	l.pixel_size = 0.001
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.horizontal_alignment = align
	l.position = Vector3(-at.x, at.y, -0.038)
	l.rotation = Vector3(0, PI, randf_range(-0.012, 0.012))
	add_child(l)
	return l

func refresh() -> void:
	for l in _rows:
		l.queue_free()
	_rows.clear()
	var rows := Scores.rows()
	var gap := (size.y - 0.26) / rows.size()
	for i in rows.size():
		var y := size.y * 0.5 - 0.24 - i * gap
		var mine: int = rows[i][3]
		_rows.append(_write(rows[i][0], Vector2(-size.x * 0.5 + 0.08, y), 52, Color("d9d5c6"), HORIZONTAL_ALIGNMENT_LEFT))
		_rows.append(_write("%s  %d" % [rows[i][1], rows[i][2]], Vector2(size.x * 0.17, y), 46, Color("a9aca0"), HORIZONTAL_ALIGNMENT_CENTER))
		_rows.append(_write("You  %d" % mine if mine >= 0 else "You  ...", Vector2(size.x * 0.5 - 0.06, y), 52, Color("ffd07a") if Scores.beaten(Scores.GAMES.keys()[i]) else Color("d9d5c6"), HORIZONTAL_ALIGNMENT_RIGHT))
