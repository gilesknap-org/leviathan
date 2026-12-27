class_name CoopLobbyScreen extends Screen
# The host waits here for the other player, then starts or carries on a game.

## These need the partner first: a story is begun by two.
var _together: Array[Button] = []
## The chapter Continue leads to, when there is one.
var _kept := &""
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
		if save.waiting:
			menu.add_child(CoopScreen._note("You’ve finished %s. That’s the last chapter for two in this version." % Game.chapters()[index].title))
			menu.add_child(space(12))
		else:
			_kept = StringName(save.level)
			# Nothing was played after the opening: whoever begins here now has it before them.
			var untouched := Game.is_untouched(save)
			var on := _start(menu, "Continue: %s" % Game.chapters()[index].title, Game.continue_game.bind(untouched))
			if untouched:
				_together.append(on)
	_together.append(_start(menu, "New game", func() -> void: push(DifficultyScreen.new())))
	if index >= 0 and save.reached.size() > 0:
		_start(menu, "Chapters", func() -> void: push(ChapterScreen.new()))
	menu.add_child(CoopScreen._note("You can start when Moss arrives."))
	menu.add_child(space(12))
	menu.add_child(CoopScreen._wide(button("Stop hosting", back, true, 26)))
	Coop.partner_joined.connect(_say)
	Coop.partner_joined.connect(_tell)
	Coop.partner_left.connect(_say)
	_say()
	_tell()

func _tell() -> void:
	Coop.tale.tell_offer(_kept)

func _start(menu: Control, text: String, action: Callable) -> Button:
	var b := CoopScreen._wide(button(text, action, true, 30))
	menu.add_child(b)
	return b

func _say() -> void:
	for b in _together:
		b.disabled = Coop.link.other == 0
		b.focus_mode = FOCUS_NONE if b.disabled else FOCUS_ALL
	if Coop.link.other and not _child:
		_focus_first()
	_status.text = "Moss is here. Ready when you are." if Coop.link.other else "Waiting for the other player..."

func back() -> void:
	Coop.leave()
	close()
