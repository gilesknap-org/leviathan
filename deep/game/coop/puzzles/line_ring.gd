class_name LineRing extends Node3D
# Something the Line can be fired at. An anchor ring (square plate, amber) holds an end; a running ring (wheel, teal)
# lets the line pass through, so one player holds the drum and the other hangs below. Fix it to a moving body to pull on that.

@export_enum("anchor", "running") var kind := "anchor"
@export var enabled := true
## Metres from which it can be caught. 0 is the full throw.
@export var reach := 0.0
## Follow a flag: only offered once it is set.
@export var needs_flag := &""

func _ready() -> void:
	add_to_group(&"line_ring")
	if find_children("*", "MeshInstance3D", true, false).is_empty():
		_build()

func running() -> bool:
	return kind == "running"

func key() -> String:
	return Persistent.key(self)

func offered() -> bool:
	return enabled and is_visible_in_tree() and (not needs_flag or bool(Game.flag(needs_flag)))

static func find(tree: SceneTree, wanted: String) -> LineRing:
	for ring: LineRing in tree.get_nodes_in_group(&"line_ring"):
		if ring.key() == wanted:
			return ring
	return null

func _build() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.12
	torus.outer_radius = 0.17
	torus.rings = 20
	torus.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	add_child(ring)
	if running():
		ring.material_override = Build.paint("4fc4b4", 0.5, 0.4, 0.9)
		ring.rotation_degrees.z = 90
		Build.part(self, Build.tube(0.13, 0.13, 0.05), Build.paint("2f3a3c", 0.8, 0.4), Vector3.ZERO, Vector3(0, 0, 90))
		Build.part(self, Build.block(Vector3(0.05, 0.34, 0.1), 0.01), Build.paint("4a5055", 0.75, 0.5), Vector3(0, 0.24, 0))
	else:
		ring.material_override = Build.paint("e39a3b", 0.6, 0.4, 0.9)
		ring.rotation_degrees.x = 90
		Build.part(self, Build.block(Vector3(0.42, 0.42, 0.05), 0.01), Build.paint("4a5055", 0.75, 0.5), Vector3(0, 0, 0.045))
