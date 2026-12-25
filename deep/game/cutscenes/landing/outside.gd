class_name LandingOutside extends Node3D
# The cameras outside the Nellie, in seconds of the storyboard. A stand-in: one plain view from her quarter for each.

const SHOTS := {&"a": Vector2(0.0, 7.0), &"b": Vector2(30.5, 34.0), &"c": Vector2(41.8, 47.0), &"d": Vector2(56.5, 60.0)}

var eye := Transform3D.IDENTITY
var fov := 45.0

func build(_helm: LandingHelm, _sea: LandingSea) -> void:
	pass

static func shot_at(time: float) -> StringName:
	for shot: StringName in SHOTS:
		if time >= SHOTS[shot].x and time < SHOTS[shot].y:
			return shot
	return &""

func at(_time: float, _t: float, course: Transform3D) -> void:
	eye = Transform3D(Basis.IDENTITY, course.origin + Vector3(9.0, 5.5, 13.0)).looking_at(course.origin + Vector3(0, 3.0, -3.0))
