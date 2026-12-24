class_name ForkBox extends CoopPiece
# Who has which fork. One per level that uses them; CoopTools adds it.

signal traded

static var current: ForkBox

var high := 0
var _offers := [false, false]

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

static func note_of(slot: int) -> String:
	return "high" if not is_instance_valid(current) or current.high == slot else "low"

static func offer(slot: int, on: bool) -> void:
	if is_instance_valid(current) and current._offers[slot] != on:
		current._offers[slot] = on
		current.ask(&"offer", slot, on)

func state() -> Variant:
	return high

func take(value: Variant, now: bool) -> void:
	if value != high:
		high = value
		if not now:
			_heard()

func act(action: StringName, slot: int, arg: Variant) -> void:
	if action == &"offer" and arg is bool:
		_offers[slot] = arg
		if _offers[0] and _offers[1]:
			_offers = [false, false]
			high = 1 - high
			_heard()

func _heard() -> void:
	ForkTool.ring("high", null, -10.0)
	ForkTool.ring("low", null, -10.0)
	Settings.rumble(0.3, 0.3, 0.15)
	traded.emit()
