extends StaticBody3D
# The rest of the settling tank's grating: over the mound of rock beside it one could get in. It is the same grating once more,
# from the end of the first into the rock. Whoever is behind it all the same, from before, is put out by their own machine.

## The first one, steel.py: from here to there.
const START := Vector3(-3.4, 0, 79.6)
const FROM := Vector3(-3.4, 0, 85.6)
## Here the rock closes above the mound.
const TO := Vector3(-4.1, 0, 88.8)
## In the tunnel, in front of the bars.
const OUT := Vector3(-1.4, -10.5, 84.0)

var _wait := 0.0

func _init() -> void:
	name = "TankGrate"
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta(&"surface", &"metal")

func _ready() -> void:
	var first := get_parent().find_child("TankBars", true, false) as MeshInstance3D
	var along := TO - FROM
	transform = Transform3D(Basis(Vector3.UP, atan2(along.x, along.z)), FROM) * Transform3D(Basis.IDENTITY, -START)
	var bars := MeshInstance3D.new()
	bars.mesh = first.mesh
	bars.transform = first.global_transform
	add_child(bars)
	# A pane, not bars: the climb looks for its ledge with rays, which find the top of the mound between two bars
	var box := first.global_transform * first.get_aabb()
	var pane := BoxShape3D.new()
	pane.size = box.size + Vector3(0.04, 1.0, 0)
	var shape := CollisionShape3D.new()
	shape.shape = pane
	shape.position = box.get_center() + Vector3.UP * 0.5
	add_child(shape)

func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var player := (Game.level as Level).player
	if player and not Story.in_cutscene and _is_behind(player.global_position):
		player.place(Transform3D(Basis(Vector3.UP, player.view.yaw), OUT + Vector3.FORWARD * 0.9 * int(Coop.guest)))
		if player is CoopPlayer:
			(player as CoopPlayer).safe = player.global_position

func _is_behind(at: Vector3) -> bool:
	var line := lerpf(FROM.x, TO.x, clampf((at.z - FROM.z) / (TO.z - FROM.z), 0.0, 1.0))
	return at.x < line - 0.15 and at.x > -27.0 and at.y > -11.5 and at.y < -5.0 and at.z > 77.0 and at.z < 92.0
