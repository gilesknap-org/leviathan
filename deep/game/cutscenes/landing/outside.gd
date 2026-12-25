class_name LandingOutside extends Node3D
# The cameras outside the Nellie. The stage's table OUTSIDE says which one is up and when; here is where it stands. A
# stand-in: one plain view from her quarter for each.

var _helm: LandingHelm
var _eye := Transform3D.IDENTITY
var _fov := 45.0

func build(_scene: Staging, helm: LandingHelm, _sea: LandingSea, _storm: LandingStorm, _island: LandingIsland, _beats: Dictionary) -> void:
	_helm = helm

## At every cut, before the first picture on the other side of it: true going out, false coming in.
func cut(_out: bool) -> void:
	pass

## Everything has its place for this moment. `since` counts from the start of this camera, `t` from the start of the scene.
func at(_shot: StringName, since: float, _t: float) -> void:
	var boat := _helm.course.transform.origin
	_eye = Transform3D(Basis.IDENTITY, boat + Vector3(9.0 - since * 0.3, 5.5, 13.0)).looking_at(boat + Vector3(0, 3.0, -3.0))

## In the stage's own space.
func eye() -> Transform3D:
	return _eye

func fov() -> float:
	return _fov

## Watched or skipped, or never shown at all.
func finish() -> void:
	pass
