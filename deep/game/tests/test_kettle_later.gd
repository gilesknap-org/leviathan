extends "res://tests/test_kettle.gd"
# The second visit, and the third by the hoist.

func visits() -> void:
	await second_visit()
	await third_visit()
