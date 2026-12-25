class_name RingPiece extends PuzzlePiece
# Something that runs along a curved rail. The node sits at the middle of the ring; the thing itself is `radius` out,
# at an angle measured from +X towards +Y, in the plane that faces the player (+Z).

@export var radius := 1.0
@export var from_degrees := -30.0
@export var step_degrees := 10.0
var reach_box := Vector3(0.3, 0.3, 0.3)

func _init() -> void:
	super()
	verb = "Slide"

func angle_at(at: float) -> float:
	return deg_to_rad(from_degrees + at * step_degrees)

func _pose(at: float) -> void:
	var a := angle_at(at)
	body.transform = Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * radius)
	box = AABB(body.position - reach_box * 0.5, reach_box)

func reading(look: Vector2, view: Basis, distance: float) -> float:
	var a := angle_at(shown)
	var way := global_basis * Vector3(-sin(a), cos(a), 0)
	var flat := Vector2(way.dot(view.x), -way.dot(view.y))
	if flat.length() < 0.2:
		flat = Vector2.UP
	return look.dot(flat.normalized()) * maxf(distance, 0.7) * 1.35 / (radius * deg_to_rad(step_degrees))
