class_name PairFloor extends Node3D
# The lift floor for two (group coop_only): a ring at knee height on each of the six pillars. A line from one to the next trips
# whatever charges across it, and a line from an arm of his to one of these holds (coop/puzzles/foreman_arms.gd).

const FLOOR := -36.0
const KNEE := 0.62
const MET := &"l2_met_foreman"
## Where the pillars stand (layout.py, arena()): the way round, and how far out.
const PILLARS: Array[Vector2] = [Vector2(30, 11.8), Vector2(90, 10.2), Vector2(150, 11.8), Vector2(-30, 11.8), Vector2(-90, 10.2), Vector2(-150, 11.8)]

func _ready() -> void:
	for i in PILLARS.size():
		var out := Vector3(sin(deg_to_rad(PILLARS[i].x)), 0, cos(deg_to_rad(PILLARS[i].x)))
		var ring := CoopKit.ring(self, "Pillar%d" % (i + 1), "anchor", out * (PILLARS[i].y - 1.25) + Vector3.UP * (FLOOR + KNEE))
		ring.needs_flag = MET
		ring.basis = Basis.looking_at(-out, Vector3.UP)
	_settle.call_deferred()

## On to the rock, wherever it came out.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var steel := Build.paint("3f474c", 0.7, 0.5)
	for i in PILLARS.size():
		var ring := get_node("Pillar%d" % (i + 1)) as LineRing
		var out := ring.global_basis.z
		var from := out * (PILLARS[i].y - 3.6) + Vector3.UP * ring.global_position.y
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * 4.0, Layers.WORLD))
		if hit:
			ring.global_position = hit.position - out * 0.09
		# A strap round the foot, so that it is plainly meant to hold
		Build.part(ring, Build.block(Vector3(1.0, 0.1, 0.05), 0.01), steel, Vector3(0, 0, 0.07))
