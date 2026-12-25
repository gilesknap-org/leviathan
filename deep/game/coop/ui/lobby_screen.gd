class_name CoopLobbyScreen extends Screen
# The host waits here for the other player, then starts or carries on a game.

## Ways in that need the partner first.
var _for_two: Array[Button] = []
var _status := Look.label("", 26, Look.AMBER, &"SemiBold")

func _build() -> void:
	var menu := CoopScreen.make_menu(self, "Your game", "Two players")
	menu.add_child(_status)
	if Coop.link.lan.failing and CoopLan.mine():
		menu.add_child(CoopScreen._note("Your game may not appear in the list. Give Moss the address below."))
	menu.add_child(CoopScreen._note("On the other PC, choose Two players, then Join a game. If this game is missing, check below for the host address.\n%s"
		% ("   or   ".join(CoopLan.mine()) if CoopLan.mine() else "No address found. Connect this PC to your home network and try again.")))
	menu.add_child(space(24))
	var save := SaveFile.read()
	# A save from a chapter that two are not offered is left where it is.
	var index := Game.level_index(StringName(save.level))
	if index >= 0:
		_start(menu, "Continue: %s" % Game.chapters()[index].title, Game.continue_game, StringName(save.level) == Game.COURSE.id)
	_start(menu, "New game", func() -> void: push(DifficultyScreen.new()), true)
	if index >= 0 and save.reached.size() > 0:
		_start(menu, "Chapters", func() -> void: push(ChapterScreen.new()), Game.chapters() == [Game.COURSE])
	menu.add_child(CoopScreen._note("%s takes two. You can start when Moss arrives." % Game.chapters()[0].title))
	menu.add_child(space(12))
	menu.add_child(CoopScreen._wide(button("Stop hosting", back, true, 26)))
	Coop.partner_joined.connect(_say)
	Coop.partner_left.connect(_say)
	_say()

func _start(menu: Control, text: String, action: Callable, takes_two: bool) -> void:
	var b := CoopScreen._wide(button(text, action, true, 30))
	menu.add_child(b)
	if takes_two:
		_for_two.append(b)

func _say() -> void:
	for b in _for_two:
		b.disabled = Coop.link.other == 0
		b.focus_mode = FOCUS_NONE if b.disabled else FOCUS_ALL
	if Coop.link.other and not _child:
		_focus_first()
	_status.text = "Moss is here. Ready when you are." if Coop.link.other else "Waiting for the other player..."

func back() -> void:
	Coop.leave()
	close()
