class_name CisternPuzzle extends Node3D
# Where one of the quiet puzzles stands (docs/PUZZLES.md). Brings in its scene if it has been built; origin at its door, facing -Z.

@export var id := ""

static func built(which: String) -> bool:
	return ResourceLoader.exists("res://puzzles/%s/%s.tscn" % [which, which])

func _ready() -> void:
	if built(id):
		add_child((load("res://puzzles/%s/%s.tscn" % [id, id]) as PackedScene).instantiate())
