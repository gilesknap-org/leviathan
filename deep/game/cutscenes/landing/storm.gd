class_name LandingStorm extends Node3D
# Stand-in until open/sea is merged.

var environment: Environment

func build(_scene: Staging, _boat: Node3D, _beats: Dictionary) -> void:
	environment = get_world_3d().environment.duplicate()
	environment.sdfgi_enabled = false
	environment.fog_density = 0.0016

func at(_t: float, _boat: Transform3D) -> void:
	pass

func indoors(_on: bool) -> void:
	pass

func flash(_t: float) -> float:
	return 0.0
