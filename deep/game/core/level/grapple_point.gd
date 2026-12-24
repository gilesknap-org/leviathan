class_name GrapplePoint extends Node3D
# An anchor for the hook. The player is hauled here and carried a little past it.

signal hooked

@export var enabled := true

func _ready() -> void:
	add_to_group(&"grapple_point")
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.13
		torus.outer_radius = 0.19
		torus.rings = 20
		torus.ring_segments = 8
		ring.mesh = torus
		ring.material_override = Build.paint("e39a3b", 0.6, 0.4, 0.8)
		ring.rotation_degrees.x = 90
		add_child(ring)
