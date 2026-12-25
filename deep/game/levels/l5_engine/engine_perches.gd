class_name EnginePerches extends Node3D
# Where the Brood Mother may stand. On the ring she works her way round the heart, never through it; then the trunk; then the drill deck.
# She picks from the children of the node she is given: two places, one each way round, kept beside her as she goes.

const STRIDE := 0.85
const RADIUS := 18.0

var brood: Brood
var _round := Node3D.new()

func follow(who: Brood) -> void:
	brood = who
	add_child(_round)
	for i in 2:
		_round.add_child(Marker3D.new())
	brood.perches = _round

## Called as a phase starts, before she looks for her next place: she takes the child numbered by the phase.
func phase(n: int) -> void:
	var place := Node3D.new()
	add_child(place)
	var spot := get_node("Perch8" if n == 2 else "Perch17") as Node3D
	for i in 2:
		var m := Marker3D.new()
		place.add_child(m)
		m.global_transform = spot.global_transform
	brood.perches = place

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(brood) or brood.phase > 1 or brood._moving or not brood.can_process():
		return
	var here := atan2(brood.global_position.x, brood.global_position.z)
	for i in 2:
		var a := here + STRIDE * (i * 2 - 1)
		var m := _round.get_child(i) as Marker3D
		var at := Vector3(sin(a) * RADIUS, 0.0, cos(a) * RADIUS)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN * 2.0, Layers.WORLD))
		# No floor there, or something in the way: this place is where she already is
		m.global_position = hit.position if hit and absf(hit.position.y) < 0.8 else brood.global_position
