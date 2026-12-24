class_name TurnPiece extends PuzzlePiece
# A wheel, dial, pipe or prism. Pull right or down to turn it clockwise.

## In this node's space, pointing at the player: clockwise is as they see it.
@export var axis := Vector3.BACK
## Between two places.
@export var step_degrees := 90.0
## Turn at place 0.
@export var from_degrees := 0.0

func _init() -> void:
	super()
	verb = "Turn"
	wraps = true
	count = 4

func _pose(at: float) -> void:
	body.basis = Basis(axis.normalized(), -deg_to_rad(from_degrees + at * step_degrees))

func reading(look: Vector2, _view: Basis, _distance: float) -> float:
	return (look.x + look.y) * 230.0 / step_degrees
