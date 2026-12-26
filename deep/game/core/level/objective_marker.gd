class_name ObjectiveMarker extends Marker3D
# Where the current objective is. Nothing is drawn; the player asks with the "sense" button and
# gets a short pulse in its direction. Several may exist; the nearest active one answers.

@export var active := true
## Active only while this flag is set / not set.
@export var when_flag := &""
@export var until_flag := &""
## Silent while this one is set: something else is asked for first.
@export var hush_flag := &""

func _ready() -> void:
	add_to_group(&"objective")
	Game.flag_changed.connect(func(_f: StringName, _v: Variant) -> void: refresh())
	refresh()

func refresh() -> void:
	if when_flag or until_flag:
		active = (not when_flag or bool(Game.flag(when_flag))) and not (until_flag and bool(Game.flag(until_flag))) and not (hush_flag and bool(Game.flag(hush_flag)))
