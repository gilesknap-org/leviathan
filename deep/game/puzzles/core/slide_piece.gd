class_name SlidePiece extends PuzzlePiece
# Something that runs along a rail or groove, or a lever thrown through an arc. It goes the way the hand goes.

## From place 0 to the last, in this node's space.
@export var travel := Vector3.RIGHT
## A lever leans instead of sliding: total degrees about `hinge`.
@export var lean := 0.0
@export var hinge := Vector3.RIGHT

func _init() -> void:
	super()
	verb = "Slide"

func _pose(at: float) -> void:
	var t := at / maxf(count - 1, 1)
	if lean:
		body.basis = Basis(hinge.normalized(), deg_to_rad(lean * (t - 0.5)))
	else:
		body.position = travel * t
		if _follows_box:
			box.position = _home + travel * t

var _home := Vector3.ZERO
var _follows_box := false

## The eye must find the moving part, not where it began.
func box_follows(at_start: AABB) -> void:
	box = at_start
	_home = at_start.position
	_follows_box = not lean

func reading(look: Vector2, view: Basis, distance: float) -> float:
	var way := global_basis * travel
	var length := way.length()
	way /= maxf(length, 0.001)
	# On screen; and for what runs away from you, up is away.
	var flat := Vector2(way.dot(view.x), -way.dot(view.y) + way.dot(view.z))
	if flat.length() < 0.2:
		flat = Vector2.RIGHT
	var metres := look.dot(flat.normalized()) * maxf(distance, 0.7) * 1.35
	return metres / length * maxf(count - 1, 1)
