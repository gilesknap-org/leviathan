class_name KeyPiece extends PuzzlePiece
# Something to press or strike, which comes back by itself: a tongue of the instrument, a stone, a flower.

signal pressed(piece: KeyPiece)

## Where the moving part goes when struck, and how it leans.
@export var give := Vector3(0, 0, -0.02)
@export var tilt := Vector3.ZERO

var _ring := 0.0

func _init() -> void:
	super()
	verb = "Play"
	count = 1

func take(player: Player, _action: StringName) -> void:
	used.emit(player)
	press()

func use(player: Player) -> void:
	take(player, &"interact")

## By a hand here, or by Tully: in a room for two both machines strike it.
func press() -> void:
	if puzzle is QuietPuzzle:
		(puzzle as QuietPuzzle).press(self)
	else:
		strike()

func strike() -> void:
	_ring = 1.0
	set_process(true)
	Settings.rumble(0.0, 0.3, 0.05)
	pressed.emit(self)

func _process(delta: float) -> void:
	_ring = maxf(_ring - delta * 1.1, 0.0)
	var sway := sin((1.0 - _ring) * 34.0) * _ring * _ring
	var dip := maxf(1.0 - (1.0 - _ring) * 7.0, 0.0)
	body.position = give * dip
	body.rotation = tilt * sway
	if _ring <= 0.0:
		body.position = Vector3.ZERO
		body.rotation = Vector3.ZERO
		set_process(false)
