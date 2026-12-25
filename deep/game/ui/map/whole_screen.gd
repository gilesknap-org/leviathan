class_name WholeScreen extends SheetScreen
# All the places there have been so far, on one sheet.

var _all := WholeView.new()

func _build() -> void:
	var level := Game.level as Level
	level.walked.refresh()
	_all.known = MapWalk.places()
	for chapter in Game.LEVELS:
		_all.titles[chapter.id] = chapter.title
	_all.here = level.level_id
	_all.at = level.player.global_position
	_all.revealed = Game.flag(&"revealed")
	_lay(_all)
	_find.call_deferred()

func _on_device() -> void:
	footer = _zoom_keys() + "{ui_cancel} Back"
	super()

func _find() -> void:
	_all.show_all()
