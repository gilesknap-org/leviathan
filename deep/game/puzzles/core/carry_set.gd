class_name CarrySet extends Node3D
# The places a few CarryPieces can be in, one each, and the hand that holds one of them.

class Slot extends PuzzlePiece:
	var carry: CarrySet
	var index := 0

	func _init() -> void:
		super()
		count = 1
		verb = "Put"
		enabled = false

	func take(player: Player, _action: StringName) -> void:
		used.emit(player)
		carry.put(index)

	func use(player: Player) -> void:
		take(player, &"interact")

var places: Array[Transform3D] = []
var slots: Array[Slot] = []
var items: Array[CarryPiece] = []
var held: CarryPiece
## Where the thing is held: right, up, back from the eye.
var hand := Vector3(0.26, -0.17, -0.55)
var hand_turn := Vector3(-0.15, -0.25, 0.06)
var _holder: Player
var _puzzle: QuietPuzzle

## Before any item. `box` is what the eye may rest on at a place.
func add_place(puzzle: QuietPuzzle, title: String, at_: Transform3D, box: AABB) -> Slot:
	_puzzle = puzzle
	var s := Slot.new()
	s.carry = self
	s.index = places.size()
	s.box = box
	places.append(at_)
	puzzle.add_piece(s, title, at_.origin, self)
	s.transform = at_
	slots.append(s)
	return s

func add_item(piece: CarryPiece, title: String, start: int, box: AABB) -> CarryPiece:
	piece.carry = self
	piece.count = places.size()
	piece.box = box
	_puzzle.add_piece(piece, title, places[start].origin, self)
	items.append(piece)
	_puzzle.start_at(piece, start)
	return piece

func at(place: int) -> CarryPiece:
	for i in items:
		if i.value == place:
			return i
	return null

func pick(item: CarryPiece, player: Player) -> void:
	held = item
	_holder = player
	PuzzleSound.play(&"paper", item.global_position, -6.0)
	item.hold_in(player)
	if item.on_take.is_valid():
		item.on_take.call()
	_offer()

func put(place: int) -> void:
	if not held:
		return
	var item := held
	held = null
	_holder = null
	item.hold_in(null)
	_offer()
	if place == item.value:
		PuzzleSound.play(item.tick_sound, item.global_position, -7.0)
		item.set_down.emit(item)
	else:
		item.try_value(place)

func _offer() -> void:
	for s in slots:
		s.enabled = held != null
	for i in items:
		i.enabled = held == null and not _puzzle.is_solved

func _physics_process(_delta: float) -> void:
	# Leave the room and it goes back where it was.
	if held and (not is_instance_valid(_holder) or _holder not in _puzzle._inside or _puzzle.is_solved):
		put(held.value)
