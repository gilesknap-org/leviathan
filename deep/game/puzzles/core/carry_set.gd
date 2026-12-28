class_name CarrySet extends Node3D
# The places a few CarryPieces can be in, one each, and the hand that holds one of them.
# With two, what the one has in the hand is gone for the other, and the host says who has it if both reach at once.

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
## What the other player has in the hand.
var theirs: CarryPiece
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

func _ready() -> void:
	Coop.tale.readied.connect(func() -> void:
		if held and Coop.host:
			_puzzle.say_hand(&"pick", held))

func pick(item: CarryPiece, player: Player) -> void:
	if item == theirs:
		return
	held = item
	_puzzle.say_hand(&"pick", item)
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
	_puzzle.say_hand(&"drop", item)
	if place == item.value:
		PuzzleSound.play(item.tick_sound, item.global_position, -7.0)
		item.set_down.emit(item)
	else:
		item.try_value(place)

## The other player has taken it. Host: false when it is in the hand here, so that they have to give it back.
func they_pick(item: CarryPiece) -> bool:
	if held == item:
		if Coop.host:
			return false
		give_back()
		# The host may hear only now, or later still, that it was taken here. This comes after it, or it would be gone there for good
		_puzzle.say_hand(&"drop", item)
	theirs = item
	_show_theirs()
	return true

func they_drop() -> void:
	theirs = null
	_show_theirs()

## Taken from the hand again: the other one was quicker.
func give_back() -> void:
	if held:
		var item := held
		held = null
		_holder = null
		item.hold_in(null)
		_offer()

func _show_theirs() -> void:
	for i in items:
		i.visible = i != theirs

func _offer() -> void:
	for s in slots:
		s.enabled = held != null
	for i in items:
		i.enabled = held == null and not _puzzle.is_solved

func _physics_process(_delta: float) -> void:
	# Leave the room, or have to fight in it, and it goes back where it was.
	if theirs and not Coop.together():
		they_drop()
	if held and (not is_instance_valid(_holder) or _holder not in _puzzle._inside or _puzzle.is_solved or _puzzle._danger > 0.0):
		put(held.value)
